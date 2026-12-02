# /// script
# requires-python = ">=3.12"
# dependencies = ["pedalboard>=0.9.26", "numpy"]
# ///
"""用用户电脑上的 Vital（VST3）在后台渲染 Clip 的声音：不开 Vital 的窗口、不出声、不碰鼠标键盘。

用法（在项目根目录；uv 按上面的 script 头自己装 pedalboard、numpy，装在 uv 的缓存里，不进项目）：
    uv run tools/render_vital.py            # 试听：每张 Clip 一个“旧声音 → 新声音”的对比，加一段混音的对比，放在 shots/audio/
    uv run tools/render_vital.py wobble     # 只做这几张

做法：
- 音符和 tools/gen_audio.py 一样（同一套和弦 Am–F–C–G、同一个旋律、140 BPM），只是换成 Vital 的音色来出声，
  所以各张 Clip 叠在一起照样对得上（“百搭”靠的是同一个速度、调和和弦）。
- Vital 的音色（.vital）是一份 JSON。pedalboard 只能整份设插件的存档（raw_state）：JUCE 的 VST3 存档是
  "VC2!" + XML，XML 里 <IComponent> 是 JUCE 自己的 base64，解出来是 VST2 兼容的 FBCh 包，包里就是 Vital 的 JSON
  （后面跟着 JUCE 的私有数据）。这里把音色的 JSON 换进去再整份设回去，读回来核对作者和速度。
- pedalboard 不告诉插件现在的 BPM，Vital 就用存档里的 settings.beats_per_minute（存的是 BPM ÷ 60）：加载前改成 140 ÷ 60，
  跟拍子走的 LFO、延迟才对得上。
"""
import argparse
import json
import os
import re
import struct
import sys
import wave

import numpy as np
from pedalboard import Compressor, Limiter, Pedalboard, load_plugin

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import gen_audio as G  # noqa: E402  和弦、旋律、采样率、一小节多长

SR, BPM, BEAT, BAR, STEP = G.SR, G.BPM, G.BEAT, G.BAR, G.STEP
VST = r"C:\Program Files\Common Files\VST3\Vital.vst3"
OUT = os.path.join(ROOT, "shots", "audio")


def vital_data_dir() -> str:
    """Vital 的用户文件夹（音色在这里）。Vital.config 里写着的优先。"""
    config = os.path.join(os.environ.get("APPDATA", ""), "vital", "Vital.config")
    if os.path.exists(config):
        try:
            with open(config, encoding="utf-8") as f:
                found = json.load(f).get("data_directory", "")
        except (OSError, ValueError):
            found = ""
        if found and os.path.isdir(found):
            return os.path.normpath(found)
    for base in (os.path.join(os.path.expanduser("~"), "OneDrive", "Documents"), os.path.join(os.path.expanduser("~"), "Documents")):
        if os.path.isdir(os.path.join(base, "Vital")):
            return os.path.join(base, "Vital")
    raise SystemExit("找不到 Vital 的用户文件夹（Documents/Vital）")


# ---------------------------------------------------------------- JUCE 的 VST3 存档

_TABLE = ".ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+"
_INDEX = {c: i for i, c in enumerate(_TABLE)}


def _b64_decode(s: str) -> bytes:
    """JUCE 的 MemoryBlock::fromBase64Encoding："字节数.字符"，每个字符 6 位，低位在前。"""
    size_s, data = s.split(".", 1)
    size = int(size_s)
    out = bytearray()
    bits = nbits = 0
    for ch in data:
        bits |= _INDEX[ch] << nbits
        nbits += 6
        while nbits >= 8 and len(out) < size:
            out.append(bits & 0xFF)
            bits >>= 8
            nbits -= 8
    out.extend(b"\x00" * (size - len(out)))
    return bytes(out)


def _b64_encode(b: bytes) -> str:
    out = [str(len(b)), "."]
    bits = nbits = 0
    for byte in b:
        bits |= byte << nbits
        nbits += 8
        while nbits >= 6:
            out.append(_TABLE[bits & 63])
            bits >>= 6
            nbits -= 6
    if nbits:
        out.append(_TABLE[bits & 63])
    return "".join(out)


# FBCh 包：VstW 头 16 字节，CcnK、字节数、FBCh、版本、插件 ID、插件版本、程序数、128 字节保留，然后是块长度和块。
_HEAD = 16 + 4 + 4 + 4 * 5 + 128   # 块长度之前的部分（172 字节）


def _split_state(state: bytes) -> tuple[str, bytes]:
    if state[:4] != b"VC2!":
        raise ValueError("不是 JUCE 的 VST3 存档")
    n = struct.unpack("<I", state[4:8])[0]
    xml = state[8:8 + n].decode("utf-8")
    return xml, _b64_decode(re.search(r"<IComponent>([^<]*)</IComponent>", xml).group(1))


def _chunk_of(comp: bytes) -> bytes:
    if comp[:4] != b"VstW" or comp[16:20] != b"CcnK" or comp[24:28] != b"FBCh":
        raise ValueError("Vital 的存档格式和预想的不一样")
    size = struct.unpack(">I", comp[_HEAD:_HEAD + 4])[0]
    return comp[_HEAD + 4:_HEAD + 4 + size]


def _with_chunk(comp: bytes, chunk: bytes) -> bytes:
    body = comp[24:_HEAD] + struct.pack(">I", len(chunk)) + chunk
    return comp[:20] + struct.pack(">I", len(body)) + body


def _with_component(xml: str, comp: bytes) -> bytes:
    xml2 = re.sub(r"<IComponent>[^<]*</IComponent>", lambda _m: "<IComponent>" + _b64_encode(comp) + "</IComponent>", xml)
    data = xml2.encode("utf-8")
    return b"VC2!" + struct.pack("<I", len(data)) + data + b"\x00"


class Vital:
    """一个在后台跑的 Vital。load() 换音色，render() 按音符出声（双声道 float32，形状 (2, 采样数)）。"""

    def __init__(self, path: str = VST):
        self.plugin = load_plugin(path)
        self._xml, self._comp = _split_state(bytes(self.plugin.raw_state))
        chunk = _chunk_of(self._comp)
        self._trailer = chunk[chunk.index(b"\x00"):]   # JSON 后面的 \0 和 JUCE 的私有数据，原样留着

    def load(self, preset_path: str, bpm: float = BPM, overrides: dict | None = None) -> dict:
        """overrides：要改的音色参数（settings 里的名字 → 值），比如让滤波器跟着键盘走 {"filter_2_keytrack": 1.0}。"""
        with open(preset_path, encoding="utf-8") as f:
            data = json.load(f)
        data.setdefault("settings", {})["beats_per_minute"] = bpm / 60.0
        data["settings"].update(overrides or {})
        blob = json.dumps(data, separators=(",", ":")).encode("utf-8")
        self.plugin.raw_state = _with_component(self._xml, _with_chunk(self._comp, blob + self._trailer))
        chunk = _chunk_of(_split_state(bytes(self.plugin.raw_state))[1])
        back = json.loads(chunk[:chunk.index(b"\x00")].decode("utf-8"))
        if back.get("author") != data.get("author") or abs(back["settings"]["beats_per_minute"] - bpm / 60.0) > 1e-4:
            raise RuntimeError("音色没换进去：%s" % preset_path)
        return back

    def render(self, notes: list, seconds: float, step: float = STEP) -> np.ndarray:
        """notes：(开始的十六分, 长几个十六分, 音高, 力度)。step：一个十六分几个采样（默认 140 BPM 的；别的速度自己传）。"""
        events = []
        for start, length, pitch, vel in notes:
            on = start * step / SR
            events.append((on, 1, bytes([0x90, pitch, vel])))
            events.append((on + length * step / SR, 0, bytes([0x80, pitch, 0])))
        events.sort(key=lambda e: (e[0], e[1]))   # 同一时刻先松开再按下（同一个音连着弹）
        msgs = [(e[2], e[0]) for e in events]
        return self.plugin(msgs, duration=seconds, sample_rate=SR, num_channels=2, buffer_size=512, reset=True)


# ---------------------------------------------------------------- 音符（和 gen_audio.py 一样的和弦、旋律）

def notes_rolling_bass() -> list:
    """滚动贝斯：每拍后三个十六分（踩鼓那一下空出来），最后一下高八度。"""
    out = []
    for b in range(4):
        root = G.CHORDS[b]["bass"]
        for beat in range(4):
            for k in (1, 2, 3):
                out.append((b * 16 + beat * 4 + k, 0.75, root + (12 if beat == 3 and k == 3 else 0), 100))
    return out


def notes_supersaw() -> list:
    return [(b * 16 + s, n - 0.2, m, 100) for b in range(4) for s, n, m in G.TRANCE_MELODY[b]]


def notes_pad() -> list:
    return [(b * 16, 15.9, m, 90) for b in range(4) for m in G.CHORDS[b]["tones"]]


def notes_pluck() -> list:
    pattern, order = (0, 3, 6, 8, 11, 14), (2, 1, 0, 2, 1, 2)
    out = []
    for b in range(4):
        tones = [t + 12 for t in G.CHORDS[b]["tones"]]
        out += [(b * 16 + s, 1.8, tones[order[k]], 100) for k, s in enumerate(pattern)]
    return out


def notes_wobble() -> list:
    """摇摆贝斯：根音低八度，一小节一个长音，第四拍后半空出来给鼓。"""
    return [(b * 16, 14, G.CHORDS[b]["bass"] - 12, 110) for b in range(4)]


# 名字 → 旧声音（assets/audio/clips/ 里的）、Vital 音色（Vital 用户文件夹里的相对路径）、音符、响度（RMS dBFS，和 gen_audio 一样）、
# 侧链泵的深度（0 不泵）。
CLIPS = {
    "rolling_bass": dict(old="bass_trance", preset=r"Yuli Yolo\Presets\Factory Presets\Jupiter Bass.vital",
                         notes=notes_rolling_bass, level=-17.0, pump=0.0),
    "supersaw": dict(old="lead_trance", preset=r"In The Mix\Presets\Distant Majestic Lead.vital",
                     notes=notes_supersaw, level=-19.0, pump=0.0),
    "warm_pad": dict(old="pad_trance", preset=r"In The Mix\Presets\Analog Pad.vital",
                     notes=notes_pad, level=-22.0, pump=0.45),
    "pluck": dict(old="lead_house", preset=r"Mr Bill\Presets\Super Nice Pluck.vital",
                  notes=notes_pluck, level=-20.0, pump=0.0),
    "wobble": dict(old="bass_dubstep", preset=r"Halcyon Future Riddim Vol 1\Presets\Oolacile\Oolacile Evil Dubstep Bass.vital",
                   notes=notes_wobble, level=-17.0, pump=0.0),
}
MIX = ("rolling_bass", "warm_pad", "supersaw")   # 混音对比：旧的四踩鼓 + 这几张
MIX_DRUM = "drum_house"


# ---------------------------------------------------------------- 处理

def pump(x: np.ndarray, depth: float, speed: float = 8.0) -> np.ndarray:
    """侧链“泵”：每拍开头压下去再回来（和 gen_audio.pump 一样）。"""
    if depth <= 0.0:
        return x
    pos = (np.arange(x.shape[1]) % BEAT) / SR
    return x * (1.0 - depth * np.exp(-pos * speed))


def level_to(x: np.ndarray, db: float, measure: int, peak_cap: float = 0.95) -> np.ndarray:
    """按前 measure 个采样的平均响度（RMS）对齐到 db，峰值不超过 peak_cap。"""
    part = x[:, :measure]
    rms = float(np.sqrt(np.mean(part ** 2))) or 1e-9
    top = float(np.max(np.abs(x))) or 1e-9
    return x * min(10.0 ** (db / 20.0) / rms, peak_cap / top)


def read_old(name: str) -> np.ndarray:
    with wave.open(os.path.join(ROOT, "assets", "audio", "clips", name + ".wav"), "rb") as w:
        raw = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float32) / 32767.0
        if w.getnchannels() == 2:
            return raw.reshape(-1, 2).T.copy()
    return np.vstack([raw, raw])


def write(path: str, x: np.ndarray) -> None:
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).round().astype("<i2").T.copy()
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def silence(seconds: float) -> np.ndarray:
    return np.zeros((2, int(seconds * SR)), dtype=np.float32)


def movement(x: np.ndarray) -> float:
    """声音的亮度（频谱重心）每个十六分变化多少（标准差 ÷ 平均）：看摇摆贝斯是不是真的在摇。"""
    mono = x.mean(axis=0)
    cents = []
    freqs = np.fft.rfftfreq(2048, 1.0 / SR)
    for i in range(0, mono.size - 2048, STEP):
        mag = np.abs(np.fft.rfft(mono[i:i + 2048] * np.hanning(2048)))
        if mag.sum() > 1e-3:
            cents.append(float((mag * freqs).sum() / mag.sum()))
    return float(np.std(cents) / np.mean(cents)) if cents else 0.0


def render_clip(vital: Vital, spec: dict, loops: int, tail_bars: float) -> np.ndarray:
    base = spec["notes"]()
    notes = [(s + 64 * k, n, m, v) for k in range(loops) for s, n, m, v in base]
    x = vital.render(notes, (4 * loops + tail_bars) * BAR / SR)
    x = pump(x, spec["pump"])
    return level_to(x, spec["level"], 4 * BAR)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("names", nargs="*", help="只做这几张（默认全部）")
    args = ap.parse_args()
    names = args.names or list(CLIPS)
    data_dir = vital_data_dir()
    os.makedirs(OUT, exist_ok=True)
    vital = Vital()
    print("Vital：%s（%d 个参数），音色在 %s" % (VST, len(vital.plugin.parameters), data_dir))
    fresh = {}
    for name in names:
        spec = CLIPS[name]
        i = list(CLIPS).index(name) + 1
        info = vital.load(os.path.join(data_dir, spec["preset"]))
        new = render_clip(vital, spec, loops=1, tail_bars=1.0)
        old = read_old(spec["old"])
        fresh[name] = spec
        path = os.path.join(OUT, "ab_%d_%s.wav" % (i, name))
        write(path, np.concatenate([old, silence(0.7), new], axis=1))
        print("%-13s 音色「%s」（%s）  亮度变化 旧 %.2f → 新 %.2f  → %s"
              % (name, os.path.splitext(os.path.basename(spec["preset"]))[0], info.get("author", "?"),
                 movement(old), movement(new[:, :4 * BAR]), os.path.relpath(path, ROOT)))
    if all(n in fresh for n in MIX):
        master = Pedalboard([Compressor(threshold_db=-16.0, ratio=2.5, attack_ms=8.0, release_ms=150.0), Limiter(threshold_db=-1.0)])
        drum = np.tile(read_old(MIX_DRUM), 2)
        old_mix = drum + sum(np.tile(read_old(CLIPS[n]["old"]), 2) for n in MIX)
        new_parts = []
        for n in MIX:
            vital.load(os.path.join(data_dir, CLIPS[n]["preset"]))
            new_parts.append(render_clip(vital, CLIPS[n], loops=2, tail_bars=0.0))
        new_mix = drum + sum(new_parts)
        done = []
        for mix in (old_mix, new_mix):
            m = master(mix.astype(np.float32), SR)
            done.append(level_to(m, -13.0, m.shape[1], 0.98))
        path = os.path.join(OUT, "ab_0_mix.wav")
        write(path, np.concatenate([done[0], silence(1.0), done[1]], axis=1))
        print("混音（旧的四踩鼓 + %s）→ %s" % (" + ".join(MIX), os.path.relpath(path, ROOT)))


if __name__ == "__main__":
    main()
