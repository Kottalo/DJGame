# /// script
# requires-python = ">=3.12"
# dependencies = ["pedalboard>=0.9.26", "numpy"]
# ///
"""在后台用用户电脑上的 Vital（VST3）出声：不开 Vital 的窗口、不出声、不碰鼠标键盘。
tools/render_clips.py（游戏里 Clip 的声音）和 tools/demo_synthwave.py（小样）都用这里的 Vital 类。

做法：
- Vital 的音色（.vital）是一份 JSON。pedalboard 只能整份设插件的存档（raw_state）：JUCE 的 VST3 存档是
  "VC2!" + XML，XML 里 <IComponent> 是 JUCE 自己的 base64，解出来是 VST2 兼容的 FBCh 包，包里就是 Vital 的 JSON
  （后面跟着 JUCE 的私有数据）。这里把音色的 JSON 换进去再整份设回去，读回来核对作者和速度。
- pedalboard 不告诉插件现在的 BPM，Vital 就用存档里的 settings.beats_per_minute（存的是 BPM ÷ 60）：加载时按传进来的 BPM 改，
  跟拍子走的 LFO、延迟才对得上。
- 换音色前先量：有的音色按一个键会自己弹一串音，有的带着固定音高的杂音，有的整体偏一个半音，有的出声低一个八度。
"""
import json
import os
import re
import struct
import wave

import numpy as np
from pedalboard import load_plugin

SR = 44100
VST = r"C:\Program Files\Common Files\VST3\Vital.vst3"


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

    def load(self, preset_path: str, bpm: float, overrides: dict | None = None) -> dict:
        """overrides：要改的音色参数（settings 里的名字 → 值），比如起音改快 {"env_1_attack": 0.3}
        （Vital 的时间参数存的是秒数的四次方根）。"""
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

    def render(self, notes: list, seconds: float, step: float) -> np.ndarray:
        """notes：(开始的十六分, 长几个十六分, 音高, 力度)。step：一个十六分几个采样。"""
        events = []
        for start, length, pitch, vel in notes:
            on = start * step / SR
            events.append((on, 1, bytes([0x90, pitch, vel])))
            events.append((on + length * step / SR, 0, bytes([0x80, pitch, 0])))
        events.sort(key=lambda e: (e[0], e[1]))   # 同一时刻先松开再按下（同一个音连着弹）
        msgs = [(e[2], e[0]) for e in events]
        return self.plugin(msgs, duration=seconds, sample_rate=SR, num_channels=2, buffer_size=512, reset=True)


def write(path: str, x: np.ndarray) -> None:
    """双声道 16 位 WAV。"""
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).round().astype("<i2").T.copy()
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
