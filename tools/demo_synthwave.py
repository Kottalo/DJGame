# /// script
# requires-python = ">=3.12"
# dependencies = ["pedalboard>=0.9.26", "numpy"]
# ///
"""Synthwave 的试做一段：8 小节 + 1 小节收尾，120 BPM，A 小调。整个游戏的音乐定成 Synthwave（用户定的，2026-12-02），
这段先定声音的方向，7 个音部（鼓、贝斯、主音、和弦、铺底、琶音、效果）都在里面，以后照着拆成 Clip。

用法（在项目根目录）：uv run tools/demo_synthwave.py   → shots/audio/synthwave_v1.wav（不进 git），每一轨在 synthwave_v1_stems/

- 120 BPM：一拍 22050 个采样、一小节 88200 个（整数，游戏按小节拼接不会越拼越偏）；十六分是 5512.5 个，按最近的采样放。
- 鼓：FL Studio 自带的 Linn（LinnDrum）鼓机采样；军鼓 + 拍手、筒鼓过“门限混响”（大混响，几百毫秒后一刀切掉，80 年代的招牌声）。
  前 4 小节底鼓 1、3 拍（+ 第 3 拍的后半），后 4 小节四踩。
- 合成器：用户的 Vital（tools/render_vital.py）。贝斯 Moog Pluck（八分音符的脉冲，最后一个八分跳八度），铺底 Strings Section，
  和弦切音 Analog Pad（起音、释音改短），琶音 Plucked String（十六分，附点八分的回声），主音 Synthetic Quartet（起音改快，单音带滑音）。
- 和弦 Am9 – Fmaj9 – Dm9 – E7sus4→E7♭9（和 demo_v1 一样，用户说过方向对）；主音前 4 小节一句、后 4 小节换节奏型（3-3-2）回答。
- 编排：前 4 小节鼓、贝斯、铺底、主音；第 4 小节上升音效 + 筒鼓加花；后 4 小节四踩，加和弦切音、琶音、铃鼓，进来那一下镲片 + 低频冲击。
"""
import os
import sys

import numpy as np
from pedalboard import Chorus, Compressor, Delay, Distortion, HighpassFilter, HighShelfFilter, Limiter, LowpassFilter, Pedalboard, Reverb
from pedalboard.io import AudioFile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from render_vital import SR, Vital, vital_data_dir, write  # noqa: E402

BPM = 120
BEAT = SR * 60 // BPM          # 22050
BAR = BEAT * 4                 # 88200
STEP = BEAT / 4                # 5512.5
assert BEAT * BPM == SR * 60
DRUMS = r"C:\Program Files\Image-Line\FL Studio 2026\Data\Patches\Packs\Drums"
OUT = os.path.join(ROOT, "shots", "audio", "synthwave_v1.wav")
BARS = 8
TOTAL = (BARS + 1) * BAR
PASS = 4 * 16

# ---------------------------------------------------------------- 和声（一遍 4 小节；(第几个十六分, 长几个十六分, 名字, 和弦的音)）
CHORDS = [
    (0, 16, "Am9", [60, 64, 67, 71]),        # C4 E4 G4 B4
    (16, 16, "Fmaj9", [57, 60, 64, 67]),     # A3 C4 E4 G4
    (32, 16, "Dm9", [53, 57, 60, 64]),       # F3 A3 C4 E4
    (48, 8, "E7sus4", [57, 59, 62, 64]),     # A3 B3 D4 E4
    (56, 8, "E7b9", [56, 59, 62, 65]),       # G#3 B3 D4 F4
]
ROOTS = [33, 29, 38, 40]                     # A1 F1 D2 E2（实际的音高；Moog Pluck 出声低一个八度，弹的时候 +12）
ARP = [                                      # 和 CHORDS 一一对应：琶音用的五个音，按 0 1 2 3 4 3 2 1 走
    [69, 72, 76, 79, 83], [65, 69, 72, 76, 79], [62, 65, 69, 72, 76], [64, 69, 71, 74, 76], [64, 68, 71, 74, 77]]
ARP_ORDER = [0, 1, 2, 3, 4, 3, 2, 1]
LEAD_A = [   # 前 4 小节：(第几个十六分, 长几个十六分, 音高)
    (0, 6, 76), (6, 2, 74), (8, 4, 72), (12, 4, 71),            # Am9：E D C B
    (16, 6, 72), (22, 2, 71), (24, 4, 69), (28, 4, 67),         # Fmaj9：C B A G
    (32, 6, 69), (38, 2, 72), (40, 4, 74), (44, 4, 77),         # Dm9：A C D F
    (48, 6, 76), (54, 2, 74), (56, 4, 71), (60, 4, 68),         # E7sus4 → E7b9：E D B G#
]
LEAD_B = [   # 后 4 小节：3-3-2 的节奏型回答
    (0, 3, 76), (3, 3, 79), (6, 2, 81), (8, 6, 79), (14, 2, 76),            # Am9：E G A G E
    (16, 3, 77), (19, 3, 76), (22, 2, 72), (24, 6, 76), (30, 2, 74),        # Fmaj9：F E C E D
    (32, 3, 77), (35, 3, 76), (38, 2, 74), (40, 6, 81), (46, 2, 79),        # Dm9：F E D A G
    (48, 4, 76), (52, 4, 81), (56, 4, 80), (60, 4, 83),                     # E：E A G# B → 回 A
]


def bass_line(octave_jump: bool) -> list:
    """八分音符的脉冲；octave_jump：每拍的后半跳八度（后 4 小节更有推进感）。"""
    out = []
    for b in range(4):
        r = ROOTS[b]
        for s in range(0, 16, 2):
            up = (s == 14) or (octave_jump and s % 4 == 2)
            out.append((b * 16 + s, 1.7, r + (12 if up else 0), 112 if s % 4 == 0 else 96))
    return out


def stabs() -> list:
    """和弦切音：3-3-2 切分，高一个八度。"""
    out = []
    for start, length, _n, tones in CHORDS:
        for s in range(start, start + length):
            if s % 16 in (0, 3, 6, 8, 11, 14) or (length == 8 and s == start):
                out += [(s, 1.6, m + 12, 100) for m in tones]
    return sorted(set(out))


def pad() -> list:
    return [(start, length - 0.1, m, 80) for start, length, _n, tones in CHORDS for m in tones]


def arp() -> list:
    out = []
    for (start, length, _n, _t), tones in zip(CHORDS, ARP):
        for s in range(start, start + length):
            out.append((s, 0.9, tones[ARP_ORDER[s % 8]], 108 if s % 2 == 0 else 84))
    return out


# ---------------------------------------------------------------- 鼓

def sample(rel: str) -> np.ndarray:
    with AudioFile(os.path.join(DRUMS, rel)) as af:
        rate = int(af.samplerate)
        x = af.read(af.frames)
    x = np.vstack([x[0], x[0]]) if x.shape[0] == 1 else x[:2]
    if rate != SR:   # 换成 44.1 kHz（线性插值，鼓够用）
        n = int(round(x.shape[1] * SR / rate))
        t = np.arange(n) * rate / SR
        x = np.vstack([np.interp(t, np.arange(x.shape[1]), c) for c in x]).astype(np.float32)
    return x.astype(np.float32)


def repitch(x: np.ndarray, rate: float) -> np.ndarray:
    """变调（快放 / 慢放）：rate > 1 更高更短。"""
    n = int(x.shape[1] / rate)
    t = np.arange(n) * rate
    return np.vstack([np.interp(t, np.arange(x.shape[1]), c) for c in x]).astype(np.float32)


def gated(x: np.ndarray, hold: float, room: float = 0.92, mix: float = 0.8, fade: float = 0.025) -> np.ndarray:
    """门限混响：干声 + 大混响，混响在 hold 秒后 fade 秒内切掉。"""
    n = x.shape[1] + int((hold + fade + 0.05) * SR)
    dry = np.zeros((2, n), np.float32)
    dry[:, :x.shape[1]] = x
    wet = Pedalboard([Reverb(room_size=room, damping=0.35, wet_level=1.0, dry_level=0.0, width=1.0)])(dry, SR)
    t = np.arange(n) / SR
    env = np.clip((hold + fade - t) / fade, 0.0, 1.0).astype(np.float32)
    return dry + mix * wet * env


def place(buf: np.ndarray, snd: np.ndarray, step: float, gain: float, pan: float = 0.0) -> None:
    i = int(round(step * STEP))
    n = min(snd.shape[1], buf.shape[1] - i)
    if n > 0:
        buf[0, i:i + n] += snd[0, :n] * gain * (1.0 - max(0.0, pan))
        buf[1, i:i + n] += snd[1, :n] * gain * (1.0 + min(0.0, pan))


def make_kick() -> np.ndarray:
    """Linn 的底鼓当“咔”，909 的底鼓低通后补低频。"""
    linn, body = sample(r"Kicks\Linn Kick.wav"), sample(r"Kicks\909 Kick.wav")
    body = Pedalboard([LowpassFilter(180.0)])(body, SR)
    n = max(linn.shape[1], body.shape[1])
    k = np.zeros((2, n), np.float32)
    k[:, :linn.shape[1]] += linn / np.abs(linn).max()
    k[:, :body.shape[1]] += 0.5 * body / np.abs(body).max()
    k = Pedalboard([HighpassFilter(40.0), Distortion(drive_db=2.0)])(k, SR)
    return k / np.abs(k).max()


def drums():
    """返回 (各条鼓的字典, 底鼓落在第几个十六分)。"""
    kick = make_kick()
    snare = sample(r"Snares\Linn Snare.wav")
    clap = sample(r"Percussion\909 Clap.wav")
    big = np.zeros((2, max(snare.shape[1], clap.shape[1])), np.float32)
    big[:, :snare.shape[1]] += snare / np.abs(snare).max()
    big[:, :clap.shape[1]] += 0.5 * clap / np.abs(clap).max()
    big = gated(big, 0.26)
    tom = sample(r"Toms\Linn Tom.wav")
    toms = [gated(repitch(tom, r), 0.2, mix=0.6) for r in (1.35, 1.12, 0.94, 0.78)]
    ch, oh = sample(r"Hats\Linn CH.wav"), sample(r"Hats\Linn OH.wav")
    crash, tamb = sample(r"Cymbals\Linn Crash.wav"), sample(r"Percussion\Linn Tamb.wav")
    parts = {k: np.zeros((2, TOTAL), np.float32) for k in ("kick", "snare", "toms", "hats", "cymbal")}
    kicks = []
    for bar in range(BARS):
        second = bar >= 4
        base = bar * 16
        fill = bar % 4 == 3
        for s in ((0, 4, 8, 12) if second else ((0, 8, 10) if bar % 2 == 0 else (0, 8, 11))):
            if fill and s > 11:
                continue
            place(parts["kick"], kick, base + s, 1.0)
            kicks.append(base + s)
        for s in (4, 12):
            place(parts["snare"], big, base + s, 1.0)
        if fill:
            for k, s in enumerate((12, 13, 14, 15)):
                place(parts["toms"], toms[k], base + s, 0.8 + 0.07 * k, (0.5, 0.2, -0.2, -0.5)[k])
        for s in range(16):
            if fill and s >= 12:
                continue
            if s == 14 and bar % 2 == 1:
                place(parts["hats"], oh, base + s, 0.55, 0.3)
            else:
                place(parts["hats"], ch, base + s, 0.7 if s % 2 == 0 else 0.38, 0.35 if s % 2 == 0 else -0.35)
            if second and s % 4 == 2:
                place(parts["hats"], tamb, base + s, 0.4, -0.5)
        if bar in (0, 4):
            place(parts["cymbal"], crash, base, 0.9)
    end = BARS * 16
    place(parts["kick"], kick, end, 1.0)
    place(parts["snare"], big, end, 0.7)
    place(parts["cymbal"], crash, end, 1.0)
    kicks.append(end)
    return parts, kicks


def duck_shape(t: np.ndarray, tau: float, attack: float = 0.004) -> np.ndarray:
    """侧链压下去的深浅（0–1）：attack 秒内滑到最深（一下子掉下去会“咔”一声），再按 tau 秒回来。"""
    return np.minimum(1.0, t / attack) * np.exp(-np.maximum(0.0, t - attack) / tau)


def duck(kicks, depth: float, tau: float = 0.08) -> np.ndarray:
    """侧链：每下底鼓把音量压到 1 - depth，再按 tau 秒回来。"""
    g = np.ones(TOTAL, np.float32)
    t = np.arange(int(0.6 * SR)) / SR
    shape = (1.0 - depth * duck_shape(t, tau)).astype(np.float32)
    for s in kicks:
        i = int(round(s * STEP))
        n = min(shape.size, TOTAL - i)
        g[i:i + n] = np.minimum(g[i:i + n], shape[:n])
    return g


# ---------------------------------------------------------------- 效果

def riser(bar: int) -> np.ndarray:
    """上升音效：噪音的带通从低扫到高，越来越响，铺满 bar 这一小节。"""
    rng = np.random.default_rng(7)
    out = np.zeros((2, TOTAL), np.float32)
    p = np.arange(BAR) / BAR
    f = 2.0 * np.sin(np.pi * np.minimum(300.0 * (9000.0 / 300.0) ** p, 9000.0) / SR)
    gain = 0.05 + 0.95 * p ** 2.5
    q = 1.0 / 3.0
    for ch in range(2):
        noise = rng.uniform(-1, 1, BAR)
        low = band = 0.0
        y = np.empty(BAR)
        for i in range(BAR):
            low += f[i] * band
            band += f[i] * (noise[i] - low - q * band)
            y[i] = band
        out[ch, bar * BAR: (bar + 1) * BAR] = (y * gain).astype(np.float32)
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


# ---------------------------------------------------------------- 混音

def haas(x: np.ndarray, delay: float, amount: float) -> np.ndarray:
    """把右声道混进一点晚 delay 秒的自己：声音往两边散开（单声道下也不会抵消太多）。"""
    d = int(delay * SR)
    y = x.copy()
    y[1, d:] = (1.0 - amount) * x[1, d:] + amount * x[1, :-d]
    return y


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


def rms_db(x: np.ndarray, start_bar: int = 0, end_bar: int = BARS) -> float:
    part = x[:, start_bar * BAR: end_bar * BAR]
    return 20 * np.log10(np.sqrt(np.mean(part ** 2)) + 1e-12)


def at_level(x: np.ndarray, db: float, start_bar: int = 0, end_bar: int = BARS) -> np.ndarray:
    return x * 10 ** ((db - rms_db(x, start_bar, end_bar)) / 20)


DOTTED_8TH = 3 * STEP / SR
# 声部 → (Vital 音色, 改的参数, 效果, 响度 dBFS, 侧链深度, 从第几小节开始)
VITAL_PARTS = {
    "bass": (r"In The Mix\Presets\Moog Pluck.vital", {}, lambda: Pedalboard([
        HighpassFilter(30.0), Distortion(drive_db=4.0), LowpassFilter(3000.0), Compressor(-18.0, 3.0, 5.0, 80.0)]), -17.0, 0.6, 0),
    "pad": (r"In The Mix\Presets\Strings Section.vital", {}, lambda: Pedalboard([
        HighpassFilter(150.0), LowpassFilter(6000.0), Chorus(rate_hz=0.25, depth=0.35, centre_delay_ms=12.0, feedback=0.0, mix=0.5),
        Reverb(room_size=0.7, wet_level=0.3, dry_level=1.0, width=1.0)]), -22.5, 0.45, 0),
    "chords": (r"In The Mix\Presets\Analog Pad.vital", {"env_1_attack": 0.22, "env_1_release": 0.5}, lambda: Pedalboard([
        HighpassFilter(200.0), Chorus(rate_hz=0.5, depth=0.25, centre_delay_ms=8.0, feedback=0.0, mix=0.5),
        Reverb(room_size=0.45, wet_level=0.2, dry_level=1.0, width=1.0)]), -23.5, 0.4, 4),
    "arp": (r"Factory\Presets\Plucked String.vital", {}, lambda: Pedalboard([
        HighpassFilter(300.0), LowpassFilter(8000.0), Delay(DOTTED_8TH, 0.35, 0.28),
        Reverb(room_size=0.55, wet_level=0.22, dry_level=1.0, width=1.0)]), -24.5, 0.0, 4),
    "lead": (r"Yuli Yolo\Presets\Factory Presets\Synthetic Quartet.vital", {"env_1_attack": 0.3}, lambda: Pedalboard([
        HighpassFilter(180.0), HighShelfFilter(2500.0, 3.0), Chorus(rate_hz=0.6, depth=0.2, centre_delay_ms=8.0, feedback=0.0, mix=0.4),
        Delay(DOTTED_8TH, 0.3, 0.22), Reverb(room_size=0.6, wet_level=0.25, dry_level=1.0, width=1.0)]), -20.0, 0.0, 0),
}
DRUM_LEVELS = {"kick": -15.0, "snare": -17.0, "toms": -24.0, "hats": -29.0, "cymbal": -33.0}


def main() -> None:
    data = vital_data_dir()
    end = PASS * 2
    lead = [(s, n - 0.1, m, 100) for s, n, m in LEAD_A] + [(s + PASS, n - 0.1, m, 100) for s, n, m in LEAD_B]
    notes = {
        "bass": [(s, n, m + 12, v) for s, n, m, v in bass_line(False)]
                + [(s + PASS, n, m + 12, v) for s, n, m, v in bass_line(True)] + [(end, 6, ROOTS[0] + 12, 112)],
        "pad": [(s + PASS * k, n, m, v) for k in range(2) for s, n, m, v in pad()] + [(end, 14, m, 80) for m in CHORDS[0][3]],
        "chords": [(s + PASS, n, m, v) for s, n, m, v in stabs()] + [(end, 3, m + 12, 110) for m in CHORDS[0][3]],
        "arp": [(s + PASS, n, m, v) for s, n, m, v in arp()],
        "lead": lead + [(end, 8, 81, 100)],
    }
    drum_parts, kicks = drums()
    drum_parts["snare"] = Pedalboard([HighpassFilter(110.0)])(drum_parts["snare"], SR)
    stems = {k: at_level(v, DRUM_LEVELS[k], *((3, 4) if k == "toms" else (0, BARS))) for k, v in drum_parts.items()}
    vital = Vital()
    for name, (preset, overrides, chain, level, depth, from_bar) in VITAL_PARTS.items():
        vital.load(os.path.join(data, preset), bpm=BPM, overrides=overrides)
        x = vital.render(notes[name], TOTAL / SR, STEP)
        x = chain()(x, SR)
        if name in ("lead", "chords"):
            x = haas(x, 0.011, 0.5)
        if depth:
            x = x * duck(kicks, depth)
        stems[name] = at_level(x, level, from_bar, BARS)
        print("%-7s %-24s %3d 个音" % (name, os.path.splitext(os.path.basename(preset))[0], len(notes[name])))
    stems["fx"] = at_level(riser(3), -24.0, 3, 4) + at_level(impact(4), -20.0, 4, 5)
    mix = at_level(sum(stems.values()).astype(np.float32), -17.0)
    out = Pedalboard([HighpassFilter(25.0), Limiter(-1.0, 60.0)])(mix, SR)
    out = at_level(out, -14.0)
    out *= min(1.0, 0.97 / np.abs(out).max())
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    write(OUT, out)
    stem_dir = os.path.splitext(OUT)[0] + "_stems"
    os.makedirs(stem_dir, exist_ok=True)
    for k, v in stems.items():
        write(os.path.join(stem_dir, k + ".wav"), v * min(1.0, 0.97 / (np.abs(v).max() + 1e-9)))
    band_table(stems)
    print("→ %s（%.1f 秒，峰值 %.2f）" % (os.path.relpath(OUT, ROOT), out.shape[1] / SR, float(np.abs(out).max())))


if __name__ == "__main__":
    main()
