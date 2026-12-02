# /// script
# requires-python = ">=3.12"
# dependencies = ["pedalboard>=0.9.26", "numpy"]
# ///
"""试做的一段：8 小节 + 1 小节收尾，140 BPM，A 小调。用来定“酷”的方向（用户的参考：One Step From Eden 的原声，只学方向，不抄）。

用法（在项目根目录）：uv run tools/demo_track.py      → shots/audio/demo_v1.wav（不进 git）

- 鼓：FL Studio 自带的鼓采样（Packs/Drums），底鼓叠一层原声底鼓的高频当“咔”，再轻轻过饱和。
- 合成器：用户的 Vital（tools/render_vital.py 的 Vital 类），音色在用户的 Documents/Vital；超低频是自己算的正弦（低频干净）。
- 和弦 Am9 – Fmaj9 – Dm9 – E7sus4→E7♭9（一小节一个，最后一小节前后两半）；贝斯 3-3-2 切分带八度跳和经过音；
  主音一个短动机重复再变化；琶音三个音一循环压在十六分上（A、E 两个音不动，第三个音跟着和弦走）。
- 编排：前 4 小节是律动（鼓、贝斯、切音、铺底、主音），第 4 小节末尾上升音效 + 军鼓加花；
  后 4 小节加琶音、铃鼓、开镲，进来那一下有镲片和低频冲击；最后一小节收在 Am9 上。
- 混音：贝斯、铺底、切音跟着底鼓压（侧链）；各声部先过各自的效果再按响度摆好；总线压缩 + 限制。
"""
import os
import sys

import numpy as np
from pedalboard import Chorus, Compressor, Delay, Distortion, HighpassFilter, HighShelfFilter, Limiter, LowpassFilter, Pedalboard, Reverb
from pedalboard.io import AudioFile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from render_vital import BAR, SR, STEP, Vital, vital_data_dir, write  # noqa: E402

DRUMS = r"C:\Program Files\Image-Line\FL Studio 2026\Data\Patches\Packs\Drums"
OUT = os.path.join(ROOT, "shots", "audio", "demo_v1.wav")
BARS = 8
TOTAL = (BARS + 1) * BAR
PASS = 4 * 16   # 一遍 4 小节，64 个十六分

# ---------------------------------------------------------------- 和声（一遍 4 小节；(第几个十六分, 长几个十六分, 名字, 和弦的音)）
CHORDS = [
    (0, 16, "Am9", [60, 64, 67, 71]),        # C4 E4 G4 B4（3、5、7、9）
    (16, 16, "Fmaj9", [57, 60, 64, 67]),     # A3 C4 E4 G4
    (32, 16, "Dm9", [53, 57, 60, 64]),       # F3 A3 C4 E4
    (48, 8, "E7sus4", [57, 59, 62, 64]),     # A3 B3 D4 E4
    (56, 8, "E7b9", [56, 59, 62, 65]),       # G#3 B3 D4 F4
]
ROOTS = [33, 29, 38, 40]          # A1 F1 D2 E2
APPROACH = [31, 40, 39, 32]       # 每小节最后一个十六分前的经过音：G1→F、E2→D、D#2→E、G#1→A
ARP = [[69, 76, 71], [69, 76, 67], [69, 76, 65], [69, 76, 71], [68, 76, 74]]   # 和 CHORDS 一一对应
LEAD = [  # (第几个十六分, 长几个十六分, 音高)
    (0, 2, 81), (3, 2, 84), (6, 2, 83), (8, 2, 81), (11, 3, 76), (14, 2, 79),        # Am9：A C B A E G
    (16, 2, 81), (19, 2, 84), (22, 2, 88), (24, 2, 86), (27, 5, 84),                 # Fmaj9：A C E D C（留白）
    (32, 2, 77), (35, 2, 81), (38, 2, 79), (40, 2, 77), (43, 3, 72), (46, 2, 76),    # Dm9：同一个动机往下移
    (48, 4, 81), (52, 3, 83), (56, 2, 86), (58, 2, 83), (60, 1, 83), (61, 1, 86), (62, 1, 83), (63, 1, 80),  # E：挂四 → 七 → 回 A
]


def repeat(notes, passes=2):
    return [(s + PASS * k, n, m, v) for k in range(passes) for s, n, m, v in notes]


def bass_line():
    """(第几个十六分, 长, 音高, 力度, 低不低)。低的那几下超低频也弹。"""
    out = []
    for b in range(4):
        r, a = ROOTS[b], APPROACH[b]
        for s, n, m, low in ((0, 2.6, r, True), (3, 2.6, r + 12, False), (6, 1.7, r, True), (8, 2.6, r, True),
                             (11, 2.6, r + 12, False), (14, 1.7, a, True)):
            out.append((b * 16 + s, n, m, 110 if s in (0, 8) else 96, low))
    return out


def stabs():
    """切音：八分的反拍（2、6、10、14），短促。"""
    out = []
    for start, length, _name, tones in CHORDS:
        for s in range(start, start + length):
            if s % 4 == 2:
                out += [(s, 1.2, m, 100) for m in tones]
    return out


def pad():
    return [(start, length - 0.1, m, 80) for start, length, _n, tones in CHORDS for m in tones]


def arp():
    out = []
    for (start, length, _n, _t), cycle in zip(CHORDS, ARP):
        for s in range(start, start + length):
            out.append((s, 0.9, cycle[s % 3], 105 if s % 2 == 0 else 80))
    return out


# ---------------------------------------------------------------- 鼓

def sample(rel: str) -> np.ndarray:
    with AudioFile(os.path.join(DRUMS, rel)) as af:
        assert int(af.samplerate) == SR, rel
        x = af.read(af.frames)
    return np.vstack([x[0], x[0]]) if x.shape[0] == 1 else x[:2]


def place(buf: np.ndarray, snd: np.ndarray, step: float, gain: float, pan: float = 0.0) -> None:
    i = int(round(step * STEP))
    n = min(snd.shape[1], buf.shape[1] - i)
    if n > 0:
        buf[0, i:i + n] += snd[0, :n] * gain * (1.0 - max(0.0, pan))
        buf[1, i:i + n] += snd[1, :n] * gain * (1.0 + min(0.0, pan))


def make_kick() -> np.ndarray:
    body = sample(r"Kicks\Pow Kick.wav")
    click = sample(r"Kicks\Grv Kick Acoustic 02.wav")
    click = Pedalboard([HighpassFilter(1200.0)])(click, SR) * 10 ** (-9 / 20)
    n = max(body.shape[1], click.shape[1])
    k = np.zeros((2, n), np.float32)
    k[:, :body.shape[1]] += body
    k[:, :click.shape[1]] += click
    k = Pedalboard([Distortion(drive_db=3.0)])(k, SR)
    return k / np.abs(k).max()


def drums():
    """返回 (各条鼓的字典, 底鼓落在第几个十六分)。"""
    kick, snare, clap = make_kick(), sample(r"Snares\Grv Snareclap 15.wav"), sample(r"Percussion\Grv Clap 07.wav")
    ch, oh, crash, tamb = sample(r"Hats\Grv CH 09.wav"), sample(r"Hats\Grv OH 05.wav"), sample(r"Cymbals\Ekit Cymbal 3.wav"), sample(r"Percussion\Linn Tamb.wav")
    parts = {k: np.zeros((2, TOTAL), np.float32) for k in ("kick", "snare", "hats", "cymbal")}
    kicks = []
    for bar in range(BARS):
        second = bar >= 4
        base = bar * 16
        fill = bar % 4 == 3
        for s in (0, 7, 10):
            place(parts["kick"], kick, base + s, 1.0)
            kicks.append(base + s)
        for s in (4, 12):
            place(parts["snare"], snare, base + s, 1.0)
            place(parts["snare"], clap, base + s, 0.55)
        if bar % 2 == 0:
            place(parts["snare"], snare, base + 14, 0.22)   # 鬼音
        if fill:
            for k, s in enumerate((13, 14, 15)):
                place(parts["snare"], snare, base + s, 0.45 + 0.18 * k)
        for s in range(16):
            open_hat = (s == 14 and bar % 2 == 1) or (second and s in (2, 10))
            if open_hat:
                place(parts["hats"], oh, base + s, 0.6, 0.35)
            elif not (fill and s >= 13):
                place(parts["hats"], ch, base + s, 0.75 if s % 2 == 0 else 0.42, -0.45 if s % 2 else 0.4)
            if second and s % 4 == 2:
                place(parts["hats"], tamb, base + s, 0.35, -0.55)
        if bar in (0, 4):
            place(parts["cymbal"], crash, base, 0.9)
    end = BARS * 16
    place(parts["kick"], kick, end, 1.0)
    place(parts["cymbal"], crash, end, 1.0)
    kicks.append(end)
    return parts, kicks


def duck(kicks, depth: float, tau: float = 0.07) -> np.ndarray:
    """侧链：每下底鼓把音量压到 1 - depth，再按 tau 秒回来。"""
    g = np.ones(TOTAL, np.float32)
    t = np.arange(int(0.5 * SR)) / SR
    shape = (1.0 - depth * np.exp(-t / tau)).astype(np.float32)
    for s in kicks:
        i = int(round(s * STEP))
        n = min(shape.size, TOTAL - i)
        g[i:i + n] = np.minimum(g[i:i + n], shape[:n])
    return g


# ---------------------------------------------------------------- 合成的部分

def sub_bass(line) -> np.ndarray:
    """超低频：正弦 + 一点饱和（小喇叭上也听得到），只弹“低”的那几下。"""
    x = np.zeros(TOTAL, np.float32)
    for s, n, m, _v, low in line:
        if not low:
            continue
        i, length = int(round(s * STEP)), int(n * STEP)
        t = np.arange(length) / SR
        f = 440.0 * 2 ** ((m - 69) / 12)
        env = np.minimum(1.0, t / 0.003) * np.minimum(1.0, (length - np.arange(length)) / (0.015 * SR))
        x[i:i + length] += (np.tanh(1.6 * np.sin(2 * np.pi * f * t)) * env).astype(np.float32)
    return np.vstack([x, x])


def riser(bar: int) -> np.ndarray:
    """上升音效：噪音的带通从低扫到高，越来越响，铺满 bar 这一小节。"""
    rng = np.random.default_rng(7)
    out = np.zeros((2, TOTAL), np.float32)
    n = BAR
    p = np.arange(n) / n
    f = 2.0 * np.sin(np.pi * np.minimum(300.0 * (9000.0 / 300.0) ** p, 9000.0) / SR)
    gain = 0.05 + 0.95 * p ** 2.5
    q = 1.0 / 3.0
    for ch in range(2):
        noise = rng.uniform(-1, 1, n)
        low = band = 0.0
        y = np.empty(n)
        for i in range(n):   # Chamberlin 状态变量滤波器，带通的中心频率逐个采样往上扫
            low += f[i] * band
            band += f[i] * (noise[i] - low - q * band)
            y[i] = band
        out[ch, bar * BAR: bar * BAR + n] = (y * gain).astype(np.float32)
    return out


def impact(bar: int) -> np.ndarray:
    """低频冲击：一下往下滑的正弦（60 → 32 Hz），一秒多的尾巴。"""
    n = int(1.4 * SR)
    t = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(32.0 + 28.0 * np.exp(-t * 6.0)) / SR
    x = (np.tanh(1.4 * np.sin(ph)) * np.exp(-t * 2.2)).astype(np.float32)
    out = np.zeros((2, TOTAL), np.float32)
    out[:, bar * BAR: bar * BAR + n] = x
    return out


def haas(x: np.ndarray, delay: float, amount: float) -> np.ndarray:
    """把右声道混进一点晚 delay 秒的自己：声音往两边散开（单声道下也不会抵消太多）。"""
    d = int(delay * SR)
    y = x.copy()
    y[1, d:] = (1.0 - amount) * x[1, d:] + amount * x[1, :-d]
    return y


def rms_db(x: np.ndarray, start_bar: int = 0, end_bar: int = BARS) -> float:
    part = x[:, start_bar * BAR: end_bar * BAR]
    return 20 * np.log10(np.sqrt(np.mean(part ** 2)) + 1e-12)


def at_level(x: np.ndarray, db: float, start_bar: int = 0, end_bar: int = BARS) -> np.ndarray:
    return x * 10 ** ((db - rms_db(x, start_bar, end_bar)) / 20)


def only_bars(x: np.ndarray, start_bar: int, end_bar: int) -> np.ndarray:
    y = np.zeros_like(x)
    y[:, start_bar * BAR: end_bar * BAR] = x[:, start_bar * BAR: end_bar * BAR]
    return y


# 声部 → (Vital 音色, 移调, 效果, 响度 dBFS, 侧链深度, 从第几小节开始)
VITAL_PARTS = {
    "mid_bass": (r"Glorkglunk\Presets\Digestive Trauma.vital", 12, lambda: Pedalboard([HighpassFilter(60.0), Distortion(drive_db=5.0), LowpassFilter(2500.0), Compressor(-18.0, 3.0, 5.0, 80.0)]), -18.0, 0.55, 0),
    "stabs": (r"Factory\Presets\Plucked String.vital", 0, lambda: Pedalboard([HighpassFilter(120.0), LowpassFilter(5000.0), Chorus(rate_hz=0.4, depth=0.25, centre_delay_ms=9.0, feedback=0.0, mix=0.5), Reverb(room_size=0.35, wet_level=0.18, dry_level=1.0, width=1.0)]), -24.0, 0.3, 0),
    "pad": (r"In The Mix\Presets\Analog Pad.vital", 0, lambda: Pedalboard([HighpassFilter(120.0), LowpassFilter(4000.0), Chorus(rate_hz=0.3, depth=0.3, centre_delay_ms=11.0, feedback=0.0, mix=0.5), Reverb(room_size=0.6, wet_level=0.25, dry_level=1.0, width=1.0)]), -25.0, 0.5, 0),
    "arp": (r"Databroth\Presets\Factory Presets\Feeder.vital", 0, lambda: Pedalboard([HighpassFilter(300.0), LowpassFilter(7000.0), Delay(3 * STEP / SR, 0.3, 0.22), Reverb(room_size=0.5, wet_level=0.2, dry_level=1.0, width=1.0)]), -26.0, 0.0, 4),
    "lead": (r"Halcyon Future Riddim Vol 1\Presets\Aweminus\Swiss Army Knife.vital", -1, lambda: Pedalboard([HighpassFilter(200.0), LowpassFilter(4000.0), Chorus(rate_hz=0.6, depth=0.2, centre_delay_ms=8.0, feedback=0.0, mix=0.45), Delay(3 * STEP / SR, 0.28, 0.18), Reverb(room_size=0.5, wet_level=0.18, dry_level=1.0, width=1.0)]), -20.0, 0.0, 0),
}
DRUM_LEVELS = {"kick": -14.5, "snare": -18.0, "hats": -29.0, "cymbal": -33.0}


def main() -> None:
    data = vital_data_dir()
    line = bass_line()
    notes = {
        "mid_bass": repeat([(s, n, m + 12, v) for s, n, m, v, _low in line]) + [(PASS * 2, 8, ROOTS[0] + 12, 110)],
        "stabs": repeat(stabs()) + [(PASS * 2, 3, m, 110) for m in CHORDS[0][3]],
        "pad": repeat(pad()) + [(PASS * 2, 12, m, 80) for m in CHORDS[0][3]],
        "arp": repeat(arp()),
        "lead": repeat([(s, n - 0.15, m, 100) for s, n, m in LEAD]) + [(PASS * 2, 6, 81, 100)],
    }
    drum_parts, kicks = drums()
    drum_parts["snare"] = Pedalboard([HighShelfFilter(4000.0, -6.0)])(drum_parts["snare"], SR)
    stems = {k: at_level(v, DRUM_LEVELS[k]) for k, v in drum_parts.items()}
    stems["sub"] = at_level(sub_bass([(s + PASS * k, n, m, v, low) for k in range(2) for s, n, m, v, low in line] + [(PASS * 2, 6, ROOTS[0], 110, True)]) * duck(kicks, 0.8, 0.06), -19.0)
    vital = Vital()
    for name, (preset, transpose, chain, level, depth, from_bar) in VITAL_PARTS.items():
        vital.load(os.path.join(data, preset))
        played = [(s, n, m + transpose, v) for s, n, m, v in notes[name] if s >= from_bar * 16]
        x = vital.render(played, TOTAL / SR)
        x = chain()(x, SR)
        if name in ("lead", "stabs"):
            x = haas(x, 0.009, 0.5)
        if depth:
            x = x * duck(kicks, depth)
        stems[name] = at_level(x, level, from_bar, BARS)
        print("%-9s %-44s %3d 个音" % (name, os.path.splitext(os.path.basename(preset))[0], len(played)))
    stems["fx"] = at_level(riser(3), -24.0, 3, 4) + at_level(impact(4), -20.0, 4, 5)
    mix = at_level(sum(stems.values()).astype(np.float32), -17.0)   # 留出余量：限制器只碰最顶上的峰值，鼓的冲击留着
    master = Pedalboard([HighpassFilter(25.0), Limiter(-1.0, 60.0)])
    out = master(mix, SR)
    out = at_level(out, -14.0)
    out *= min(1.0, 0.97 / np.abs(out).max())
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    write(OUT, out)
    stem_dir = os.path.splitext(OUT)[0] + "_stems"
    os.makedirs(stem_dir, exist_ok=True)
    for k, v in stems.items():   # 每一轨单独存一份（自测查音高、以后拆成 Clip 用）
        write(os.path.join(stem_dir, k + ".wav"), v * min(1.0, 0.97 / (np.abs(v).max() + 1e-9)))
    band_table(stems)
    print("→ %s（%.1f 秒，峰值 %.2f）" % (os.path.relpath(OUT, ROOT), out.shape[1] / SR, float(np.abs(out).max())))


def band_table(stems: dict) -> None:
    """每一轨在各频段里的能量，占整个混音的百分之几（调混音时看是哪一轨把频段拉偏了）。"""
    edges = [(20, 60), (60, 250), (250, 2000), (2000, 8000), (8000, 20000)]
    nfft = 4096
    freqs = np.fft.rfftfreq(nfft, 1 / SR)
    win = np.hanning(nfft)
    per = {}
    for k, v in stems.items():
        mono = v.mean(0)
        p = sum(np.abs(np.fft.rfft(mono[i:i + nfft] * win)) ** 2 for i in range(0, mono.size - nfft, 2048))
        per[k] = [float(p[(freqs >= a) & (freqs < b)].sum()) for a, b in edges]
    total = sum(sum(b) for b in per.values())
    print("  每一轨占整个混音的能量（%%）：%9s %6s %6s %6s %6s %6s" % ("超低", "低", "中", "高", "空气", "合计"))
    for k, b in per.items():
        print("  %-26s %8.1f %6.1f %6.1f %6.1f %6.1f %6.1f" % (k, *(x / total * 100 for x in b), sum(b) / total * 100))


if __name__ == "__main__":
    main()
