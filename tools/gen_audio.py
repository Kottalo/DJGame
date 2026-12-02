#!/usr/bin/env python3
"""占位音频生成器：140 BPM、A 小调的合成 Loop（Clip 的声音）和界面音效。只用 Python 标准库（没有 numpy）。

用法（在项目根目录）：python -I tools/gen_audio.py
输出：assets/audio/clips/*.wav（Clip 的声音）、assets/audio/sfx/*.wav（界面音效）；16 位、单声道、44.1 kHz。

两种 Clip 声音：
- 跟着小节走的 Loop（GRID）：4 小节，和弦进行 Am–F–C–G 一小节一个。游戏里第 b 小节放的是 Loop 的第 b % 4 小节，
  所以 Clip 放在哪里都跟和弦对得上。每一小节自成一段：声音不跨过小节线（小节末尾淡到 0），任意拼接都不会爆音。
- 一次性的（ONESHOT，效果类）：长度就是 Clip 的长度（4 小节），从 Clip 开头放起（升调、冲击）。

140 BPM 时一拍 18900 个采样、一小节 75600 个，都是整数，拼接不会越拼越偏。
以后换成真的音频素材时，只要保持同样的 BPM、调和每小节的长度。
"""
import math
import os
import random
import sys
import wave
from array import array

SR = 44100
BPM = 140
BEAT = SR * 60 // BPM      # 18900
BAR = BEAT * 4             # 75600
STEP = BEAT // 4           # 4725：一个 16 分音符
assert BEAT * BPM == SR * 60 and STEP * 4 == BEAT

TAU = 2.0 * math.pi
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def mtof(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


# 和弦进行，一小节一个。tones 是铺底 / 和弦用的三个音（排好了声部，换和弦时挪得少）。
CHORDS = [
    {"name": "Am", "bass": 45, "tones": [57, 60, 64]},   # A2 | A3 C4 E4
    {"name": "F", "bass": 41, "tones": [57, 60, 65]},    # F2 | A3 C4 F4
    {"name": "C", "bass": 48, "tones": [55, 60, 64]},    # C3 | G3 C4 E4
    {"name": "G", "bass": 43, "tones": [55, 59, 62]},    # G2 | G3 B3 D4
]


# ---------------------------------------------------------------- 小工具

def new_bar(n: int = BAR) -> list:
    return [0.0] * n


def finish(buf: list, fade: int = 120) -> list:
    """末尾 fade 个采样淡到 0：声音不跨过小节线。"""
    n = len(buf)
    for i in range(fade):
        buf[n - fade + i] *= (fade - 1 - i) / fade
    return buf


def pump(buf: list, depth: float, speed: float = 9.0) -> None:
    """侧链“泵”：每一拍开头音量压下去再回来（四踩鼓底下的铺底、贝斯）。"""
    exp = math.exp
    for i in range(len(buf)):
        pos = (i % BEAT) / SR
        buf[i] *= 1.0 - depth * exp(-pos * speed)


def blep(t: float, dt: float) -> float:
    if t < dt:
        t /= dt
        return t + t - t * t - 1.0
    if t > 1.0 - dt:
        t = (t - 1.0) / dt
        return t * t + t + t + 1.0
    return 0.0


def saw_note(buf, start, length, freq, amp, detunes=(0.0,), attack=0.005, release=0.05,
             cutoff=4000.0, cutoff_env=0.0, env_speed=8.0, res=0.7, decay=0.0, vib=0.0):
    """锯齿波（polyBLEP，几根互相走调的叠在一起）→ 低通（Chamberlin SVF）。
    cutoff_env：开头高出去多少 Hz，按 env_speed 落回 cutoff。decay > 0 时音量按它衰减（拨弦）。"""
    n = min(length, len(buf) - start)
    if n <= 0:
        return
    sin, exp = math.sin, math.exp
    phases = [random.random() for _ in detunes]
    incs = [freq * 2.0 ** (d / 1200.0) / SR for d in detunes]
    norm = 1.0 / math.sqrt(len(detunes))
    low = band = 0.0
    q = 1.0 / max(res, 0.5)
    a_n = max(1, int(attack * SR))
    r_n = max(1, int(release * SR))
    for i in range(n):
        t = i / SR
        v = 0.0
        vm = 1.0 + vib * sin(TAU * 5.5 * t) if vib else 1.0
        for k in range(len(phases)):
            dt = incs[k] * vm
            p = phases[k] + dt
            if p >= 1.0:
                p -= 1.0
            phases[k] = p
            v += 2.0 * p - 1.0 - blep(p, dt)
        v *= norm
        fc = cutoff + cutoff_env * exp(-t * env_speed)
        if fc > 9000.0:
            fc = 9000.0
        f = 2.0 * sin(math.pi * fc / SR)
        low += f * band
        high = v - low - q * band
        band += f * high
        e = 1.0
        if i < a_n:
            e = i / a_n
        if i > n - r_n:
            e *= (n - i) / r_n
        if decay:
            e *= exp(-t * decay)
        buf[start + i] += amp * e * low


def noise_hit(buf, start, amp, rng, decay, hp=0.0, lp=1.0, length=None):
    """噪音打击：一阶高通（hp 越大越尖）+ 一阶低通（lp 越小越闷），按 decay 衰减。"""
    n = int(length * SR) if length else int(min(1.0, 7.0 / decay) * SR)
    n = min(n, len(buf) - start)
    exp = math.exp
    prev_x = prev_hp = low = 0.0
    for i in range(n):
        x = rng.uniform(-1.0, 1.0)
        h = hp * (prev_hp + x - prev_x) if hp else x
        prev_x, prev_hp = x, h
        low += lp * (h - low)
        buf[start + i] += amp * low * exp(-(i / SR) * decay)


def kick(buf, start, amp=1.0, f0=160.0, f1=46.0, sweep=28.0, decay=8.0, length=0.36):
    n = min(int(length * SR), len(buf) - start)
    sin, exp = math.sin, math.exp
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = f1 + (f0 - f1) * exp(-t * sweep)
        ph += TAU * f / SR
        v = sin(ph) * exp(-t * decay)
        v += 0.25 * exp(-t * 320.0) * sin(TAU * 1800.0 * t)   # 踩下去那一下的“咔”
        buf[start + i] += amp * math.tanh(1.6 * v)


def snare(buf, start, amp, rng, tone=190.0, decay=16.0, bright=0.85):
    n = min(int(0.28 * SR), len(buf) - start)
    sin, exp = math.sin, math.exp
    for i in range(n):
        t = i / SR
        buf[start + i] += amp * 0.55 * sin(TAU * tone * t) * exp(-t * 30.0)
    noise_hit(buf, start, amp * 0.8, rng, decay, hp=bright, lp=0.55, length=0.28)


def clap(buf, start, amp, rng):
    for k, d in enumerate((0, 0.011, 0.022)):
        noise_hit(buf, start + int(d * SR), amp * (0.6 if k < 2 else 1.0), rng, 60.0 if k < 2 else 14.0,
                  hp=0.9, lp=0.4, length=0.02 if k < 2 else 0.25)


def hat(buf, start, amp, rng, open_=False):
    noise_hit(buf, start, amp, rng, 7.0 if open_ else 45.0, hp=0.97, lp=0.9, length=0.22 if open_ else 0.06)


def sine_note(buf, start, length, freq, amp, partials=((1, 1.0),), attack=0.004, decay=0.0, release=0.03, drive=0.0):
    n = min(length, len(buf) - start)
    if n <= 0:
        return
    sin, exp = math.sin, math.exp
    a_n = max(1, int(attack * SR))
    r_n = max(1, int(release * SR))
    for i in range(n):
        t = i / SR
        v = 0.0
        for mult, a in partials:
            v += a * sin(TAU * freq * mult * t)
        if drive:
            v = math.tanh(drive * v) / math.tanh(drive)
        e = 1.0
        if i < a_n:
            e = i / a_n
        if i > n - r_n:
            e *= (n - i) / r_n
        if decay:
            e *= exp(-t * decay)
        buf[start + i] += amp * e * v


def formant_note(buf, start, length, freq, amp, vowel, rng):
    """人声切片：锯齿当声门，三个带通当共振峰（元音）。"""
    formants = {
        "a": ((800, 1.0), (1150, 0.6), (2900, 0.25)),
        "o": ((450, 1.0), (800, 0.5), (2830, 0.15)),
        "e": ((400, 1.0), (2000, 0.5), (2600, 0.2)),
        "u": ((325, 1.0), (700, 0.35), (2530, 0.1)),
    }[vowel]
    n = min(length, len(buf) - start)
    if n <= 0:
        return
    sin = math.sin
    ph = rng.random()
    states = [[0.0, 0.0] for _ in formants]
    fs = [2.0 * sin(math.pi * fc / SR) for fc, _ in formants]
    q = 1.0 / 8.0
    a_n = int(0.008 * SR)
    r_n = int(0.03 * SR)
    for i in range(n):
        t = i / SR
        dt = freq * (1.0 + 0.006 * sin(TAU * 5.0 * t)) / SR
        ph += dt
        if ph >= 1.0:
            ph -= 1.0
        x = 2.0 * ph - 1.0 - blep(ph, dt) + 0.05 * (rng.random() - 0.5)
        v = 0.0
        for k in range(len(fs)):
            st = states[k]
            st[0] += fs[k] * st[1]
            high = x - st[0] - q * st[1]
            st[1] += fs[k] * high
            v += formants[k][1] * st[1]
        e = 1.0
        if i < a_n:
            e = i / a_n
        if i > n - r_n:
            e *= (n - i) / r_n
        buf[start + i] += amp * 0.18 * e * v


def delay(buf, time_samples, feedback, mix):
    """小节内的回声（不跨小节线：拼接后也干净）。"""
    out = buf[:]
    for i in range(time_samples, len(buf)):
        out[i] += out[i - time_samples] * feedback
    for i in range(len(buf)):
        buf[i] = buf[i] * (1.0 - mix) + out[i] * mix


# ---------------------------------------------------------------- 跟着小节走的 Loop（4 小节）

def drum_house(rng):
    bars = []
    for b in range(4):
        x = new_bar()
        for s in (0, 4, 8, 12):
            kick(x, s * STEP, 1.0)
        for s in (4, 12):
            clap(x, s * STEP, 0.6, rng)
        for s in range(16):
            if s % 4 == 2:
                hat(x, s * STEP, 0.32, rng, open_=True)
            elif s % 2 == 1:
                hat(x, s * STEP, 0.13, rng)
        if b == 3:
            for s in (13, 14, 15):
                snare(x, s * STEP, 0.22 + 0.08 * (s - 13), rng)
        bars.append(finish(x))
    return bars


def drum_dnb(rng):
    bars = []
    for b in range(4):
        x = new_bar()
        for s in (0, 10):
            kick(x, s * STEP, 0.95, f0=180.0, f1=52.0, decay=11.0, length=0.25)
        for s in (4, 12):
            snare(x, s * STEP, 0.75, rng, tone=210.0, decay=13.0)
        for s in (7, 15):
            snare(x, s * STEP, 0.16, rng, tone=210.0, decay=30.0)   # 鬼音
        for s in range(16):
            hat(x, s * STEP, 0.16 if s % 2 else 0.24, rng)
        if b == 3:
            kick(x, 14 * STEP, 0.7, f0=180.0, f1=52.0, decay=11.0, length=0.2)
            snare(x, 13 * STEP, 0.45, rng, tone=210.0)
        bars.append(finish(x))
    return bars


def drum_dubstep(rng):
    bars = []
    for b in range(4):
        x = new_bar()
        kick(x, 0, 1.0, f0=150.0, f1=42.0, decay=6.0, length=0.45)
        kick(x, 3 * STEP, 0.6, f0=150.0, f1=42.0, decay=9.0, length=0.25)
        snare(x, 8 * STEP, 0.9, rng, tone=170.0, decay=9.0, bright=0.8)
        clap(x, 8 * STEP, 0.5, rng)
        for s in range(0, 16, 2):
            hat(x, s * STEP + (STEP // 3 if s % 4 == 2 else 0), 0.18, rng)   # 有点晃的八分
        if b % 2 == 1:
            kick(x, 11 * STEP, 0.75, f0=150.0, f1=42.0, decay=9.0, length=0.25)
        if b == 3:
            for s in (13, 14, 15):
                snare(x, s * STEP, 0.3 + 0.1 * (s - 13), rng, tone=170.0, decay=18.0)
        bars.append(finish(x))
    return bars


def drum_techno(rng):
    """工业鼓：四踩底鼓 + 跟在后面的低频轰鸣、反拍上金属味的开镲和敲击、十六分闭镲，第 2、4 拍一下闷的拍手。"""
    bars = []
    for b in range(4):
        x = new_bar()
        for s in (0, 4, 8, 12):
            kick(x, s * STEP, 1.0, f0=140.0, f1=44.0, sweep=22.0, decay=6.5, length=0.4)
            sine_note(x, s * STEP + STEP, STEP * 3 - 200, 44.0, 0.2, partials=((1, 1.0), (2, 0.25)),
                      attack=0.03, decay=3.0, release=0.04, drive=1.5)
        for s in range(16):
            if s % 4 == 2:
                hat(x, s * STEP, 0.26, rng, open_=True)
                sine_note(x, s * STEP, STEP * 2, 540.0, 0.1, partials=((1, 1.0), (1.47, 0.7), (2.09, 0.5), (2.76, 0.3)),
                          decay=26.0, release=0.01)
            else:
                hat(x, s * STEP, 0.15 if s % 2 else 0.07, rng)
        for s in (4, 12):
            clap(x, s * STEP, 0.32, rng)
        if b == 3:
            for s in (14, 15):
                clap(x, s * STEP, 0.18 + 0.08 * (s - 14), rng)
        bars.append(finish(x))
    return bars


def bass_trance(rng):
    """滚动贝斯：每拍后三个十六分（踩鼓那一下空出来）。"""
    bars = []
    for b in range(4):
        x = new_bar()
        root = CHORDS[b]["bass"]
        for beat in range(4):
            for k in (1, 2, 3):
                m = root + (12 if (beat == 3 and k == 3) else 0)
                saw_note(x, (beat * 4 + k) * STEP, STEP - 300, mtof(m), 0.55, detunes=(-6.0, 6.0),
                         cutoff=500.0, cutoff_env=2200.0, env_speed=30.0, res=1.2, release=0.01)
        bars.append(finish(x))
    return bars


def bass_dubstep(rng):
    """摇摆贝斯：低通的开合跟着 LFO 走，LFO 的快慢一拍一换。"""
    bars = []
    rates = (2.0, 4.0, 3.0, 1.0)   # 每拍几次
    for b in range(4):
        x = new_bar()
        root = CHORDS[b]["bass"] - 12
        f = mtof(root)
        sin = math.sin
        ph = ph2 = 0.0
        low = band = 0.0
        q = 1.0 / 5.0
        for i in range(BAR):
            beat = i // BEAT
            pos = (i % BEAT) / BEAT
            rate = rates[(beat + b) % 4]
            lfo = 0.5 - 0.5 * math.cos(TAU * rate * pos)
            dt = f / SR
            ph += dt
            if ph >= 1.0:
                ph -= 1.0
            ph2 += dt * 1.007
            if ph2 >= 1.0:
                ph2 -= 1.0
            v = (2.0 * ph - 1.0 - blep(ph, dt)) + (2.0 * ph2 - 1.0 - blep(ph2, dt * 1.007)) + 0.6 * sin(TAU * ph * 0.5)
            fc = 120.0 + 2600.0 * lfo * lfo
            ff = 2.0 * sin(math.pi * fc / SR)
            low += ff * band
            high = v - low - q * band
            band += ff * high
            x[i] = 0.5 * math.tanh(1.8 * low)
        # 第四拍后半空出来，给鼓留口气
        for i in range(int(3.5 * BEAT), BAR):
            x[i] *= max(0.0, 1.0 - (i - 3.5 * BEAT) / 600.0)
        bars.append(finish(x))
    return bars


def bass_techno(rng):
    """次低音：根音长音 + 一点泛音（小喇叭也听得到），每拍被侧链压一下。"""
    bars = []
    for b in range(4):
        x = new_bar()
        f = mtof(CHORDS[b]["bass"] - 12)
        sine_note(x, 0, BAR, f, 0.7, partials=((1, 1.0), (2, 0.35), (3, 0.12)), attack=0.01, release=0.05, drive=1.5)
        pump(x, 0.75, 7.0)
        bars.append(finish(x))
    return bars


TRANCE_MELODY = [   # (第几个十六分, 几个十六分, 音高)
    [(0, 2, 69), (2, 2, 72), (4, 2, 76), (6, 4, 81), (10, 2, 79), (12, 4, 76)],
    [(0, 2, 77), (2, 2, 76), (4, 2, 72), (6, 4, 77), (10, 2, 76), (12, 4, 72)],
    [(0, 2, 76), (2, 2, 79), (4, 2, 84), (6, 4, 79), (10, 2, 76), (12, 4, 72)],
    [(0, 2, 74), (2, 2, 79), (4, 2, 83), (6, 4, 81), (10, 2, 79), (12, 4, 74)],
]


def lead_trance(rng):
    """超锯齿主音：七根走调的锯齿 + 附点八分的回声。"""
    bars = []
    for b in range(4):
        x = new_bar()
        for s, length, m in TRANCE_MELODY[b]:
            saw_note(x, s * STEP, length * STEP - 200, mtof(m), 0.42, detunes=(-22.0, -14.0, -6.0, 0.0, 7.0, 15.0, 23.0),
                     cutoff=3200.0, cutoff_env=3000.0, env_speed=10.0, res=0.8, release=0.02, attack=0.004)
        delay(x, 3 * STEP, 0.35, 0.35)
        bars.append(finish(x))
    return bars


def lead_house(rng):
    """拨弦主音：切分的八分，只弹和弦里的音。"""
    pattern = (0, 3, 6, 8, 11, 14)
    bars = []
    for b in range(4):
        x = new_bar()
        tones = [t + 12 for t in CHORDS[b]["tones"]]
        order = (2, 1, 0, 2, 1, 2)
        for k, s in enumerate(pattern):
            saw_note(x, s * STEP, 2 * STEP, mtof(tones[order[k]]), 0.5, detunes=(-4.0, 4.0),
                     cutoff=900.0, cutoff_env=4500.0, env_speed=22.0, res=1.0, decay=7.0, release=0.02)
        delay(x, 3 * STEP, 0.3, 0.3)
        bars.append(finish(x))
    return bars


def chord_house(rng):
    """和弦切音（风琴味）：3-3-4-3-3 的切分。"""
    hits = (0, 3, 6, 10, 13)
    bars = []
    for b in range(4):
        x = new_bar()
        for s in hits:
            for m in CHORDS[b]["tones"] + [CHORDS[b]["tones"][0] + 12]:
                sine_note(x, s * STEP, int(1.6 * STEP), mtof(m), 0.16,
                          partials=((1, 1.0), (2, 0.5), (3, 0.3), (4, 0.18), (6, 0.08)), decay=6.0, release=0.02)
        bars.append(finish(x))
    return bars


def pad_trance(rng):
    """暖铺底：每个音三根锯齿，慢起、低通，跟着拍子泵一下。"""
    bars = []
    for b in range(4):
        x = new_bar()
        for m in CHORDS[b]["tones"]:
            saw_note(x, 0, BAR, mtof(m), 0.32, detunes=(-12.0, 0.0, 11.0), attack=0.25, release=0.06,
                     cutoff=1300.0, cutoff_env=0.0, res=0.8)
        pump(x, 0.45, 8.0)
        bars.append(finish(x, 300))
    return bars


def arp_trance(rng):
    """十六分琶音：和弦音往上走两个八度再下来。"""
    bars = []
    for b in range(4):
        x = new_bar()
        t = CHORDS[b]["tones"]
        seq = [t[0], t[1], t[2], t[0] + 12, t[1] + 12, t[2] + 12, t[0] + 24, t[2] + 12]
        seq = seq + seq[::-1]
        for s in range(16):
            saw_note(x, s * STEP, STEP, mtof(seq[s] + 12), 0.28, detunes=(0.0,), cutoff=1500.0, cutoff_env=3500.0,
                     env_speed=35.0, res=1.4, decay=14.0, release=0.01)
        delay(x, 3 * STEP, 0.25, 0.25)
        bars.append(finish(x))
    return bars


def vocal_futurebass(rng):
    """人声切片：切分的短音，元音换来换去。"""
    chops = ((0, 2, 2, "a"), (3, 1, 1, "o"), (6, 2, 0, "a"), (8, 1, 2, "e"), (10, 2, 1, "a"), (13, 3, 2, "o"))
    bars = []
    for b in range(4):
        x = new_bar()
        tones = [t + 12 for t in CHORDS[b]["tones"]]
        for s, length, which, vowel in chops:
            formant_note(x, s * STEP, length * STEP - 250, mtof(tones[which]), 1.0, vowel, rng)
        delay(x, 2 * STEP, 0.3, 0.2)
        bars.append(finish(x))
    return bars


# ---------------------------------------------------------------- 一次性的效果

def fx_riser(rng, bars=4):
    """升调：噪音的带通从低扫到高、越来越响，底下一个往上滑的正弦，铺满整段（4 小节）。"""
    n = bars * BAR
    x = new_bar(n)
    sin, exp = math.sin, math.exp
    low = band = 0.0
    q = 1.0 / 3.0
    ph = 0.0
    for i in range(n):
        p = i / n
        fc = 300.0 * (8000.0 / 300.0) ** p
        f = 2.0 * sin(math.pi * min(fc, 8500.0) / SR)
        v = rng.uniform(-1.0, 1.0)
        low += f * band
        high = v - low - q * band
        band += f * high
        ph += TAU * (220.0 * 8.0 ** p) / SR
        e = 0.08 + 0.92 * p ** 2.2
        x[i] = e * (0.55 * band + 0.18 * sin(ph))
    return [finish(x, 200)]


def fx_impact(rng, bars=4):
    """冲击：段落第一拍一下重的（下滑的次低音 + 噪音），尾巴拖两三秒，后面是静音。整段 4 小节长。"""
    n = bars * BAR
    x = new_bar(n)
    sin, exp = math.sin, math.exp
    ph = 0.0
    tail = min(n, int(3.2 * SR))
    for i in range(tail):
        t = i / SR
        ph += TAU * (34.0 + 40.0 * exp(-t * 8.0)) / SR
        x[i] += 0.9 * sin(ph) * exp(-t * 1.6)
    noise_hit(x, 0, 0.6, rng, 2.6, hp=0.6, lp=0.25, length=2.4)
    noise_hit(x, 0, 0.25, rng, 1.0, hp=0.9, lp=0.08, length=3.0)
    for i in range(tail):
        x[i] = math.tanh(1.3 * x[i])
    return [finish(x, 2000)]


# ---------------------------------------------------------------- 界面音效

def sfx_place(rng):
    x = new_bar(int(0.12 * SR))
    sine_note(x, 0, len(x), 520.0, 0.6, partials=((1, 1.0), (2.7, 0.3)), decay=40.0, release=0.01)
    noise_hit(x, 0, 0.25, rng, 120.0, hp=0.8, lp=0.6, length=0.03)
    return [finish(x, 60)]


def sfx_remove(rng):
    n = int(0.16 * SR)
    x = new_bar(n)
    ph = 0.0
    for i in range(n):
        p = i / n
        ph += TAU * (600.0 - 380.0 * p) / SR
        x[i] = 0.45 * math.sin(ph) * (1.0 - p) ** 1.5
    return [finish(x, 60)]


def sfx_deny(rng):
    n = int(0.2 * SR)
    x = new_bar(n)
    for k in (0, int(0.1 * SR)):
        saw_note(x, k, int(0.08 * SR), 110.0, 0.5, detunes=(-10.0, 10.0), cutoff=900.0, release=0.01)
    return [finish(x, 60)]


def sfx_tick(rng):
    x = new_bar(int(0.09 * SR))
    sine_note(x, 0, len(x), 1760.0, 0.35, partials=((1, 1.0), (1.5, 0.4)), decay=45.0, release=0.01)
    return [finish(x, 40)]


def sfx_combo(rng):
    x = new_bar(int(0.5 * SR))
    for k, m in enumerate((84, 88, 91)):
        sine_note(x, int(k * 0.045 * SR), len(x) - int(k * 0.045 * SR), mtof(m), 0.25,
                  partials=((1, 1.0), (2, 0.25)), decay=7.0, release=0.02)
    return [finish(x, 80)]


def sfx_section_ok(rng):
    x = new_bar(int(0.7 * SR))
    for k, m in enumerate((72, 76, 79, 84)):
        sine_note(x, int(k * 0.07 * SR), len(x) - int(k * 0.07 * SR), mtof(m), 0.22,
                  partials=((1, 1.0), (2, 0.3), (3, 0.1)), decay=5.0, release=0.03)
    return [finish(x, 100)]


def sfx_section_fail(rng):
    x = new_bar(int(0.55 * SR))
    saw_note(x, 0, len(x), mtof(40), 0.35, detunes=(-30.0, 30.0), cutoff=500.0, decay=5.0, release=0.05)
    saw_note(x, int(0.12 * SR), len(x) - int(0.12 * SR), mtof(39), 0.3, detunes=(-30.0, 30.0), cutoff=450.0, decay=5.0, release=0.05)
    return [finish(x, 100)]


def sfx_win(rng):
    x = new_bar(int(1.2 * SR))
    for k, m in enumerate((72, 76, 79, 84, 88)):
        start = int(k * 0.09 * SR)
        saw_note(x, start, len(x) - start, mtof(m), 0.2, detunes=(-8.0, 8.0), cutoff=2500.0, cutoff_env=2000.0,
                 env_speed=6.0, decay=3.0, release=0.05)
    return [finish(x, 200)]


def sfx_lose(rng):
    x = new_bar(int(1.0 * SR))
    for k, m in enumerate((67, 63, 60)):
        start = int(k * 0.16 * SR)
        saw_note(x, start, len(x) - start, mtof(m), 0.2, detunes=(-12.0, 12.0), cutoff=1200.0, decay=3.5, release=0.05)
    return [finish(x, 200)]


def sfx_coin(rng):
    """一小节结算时 Clip 往分数条送分：短促、亮的两个音。"""
    x = new_bar(int(0.13 * SR))
    sine_note(x, 0, int(0.05 * SR), mtof(95), 0.3, partials=((1, 1.0), (3, 0.2)), decay=20.0, release=0.005)
    sine_note(x, int(0.045 * SR), len(x) - int(0.045 * SR), mtof(100), 0.3, partials=((1, 1.0), (3, 0.2)), decay=26.0, release=0.01)
    return [finish(x, 40)]


def sfx_bonus(rng):
    """规则加分：往上跳的两个音，带一点泛音。"""
    x = new_bar(int(0.38 * SR))
    for k, m in enumerate((84, 91)):
        start = int(k * 0.06 * SR)
        sine_note(x, start, len(x) - start, mtof(m), 0.28, partials=((1, 1.0), (2, 0.35), (4, 0.1)), decay=9.0, release=0.02)
    return [finish(x, 80)]


def sfx_clash(rng):
    """规则扣分（打架）：低音区挨着的两个音一起响，加一下闷的撞击。"""
    x = new_bar(int(0.42 * SR))
    for m in (40, 41):
        saw_note(x, 0, len(x), mtof(m), 0.3, detunes=(-25.0, 25.0), cutoff=900.0, decay=6.0, release=0.05)
    noise_hit(x, 0, 0.45, rng, 18.0, hp=0.5, lp=0.3, length=0.2)
    kick(x, 0, 0.55, f0=120.0, f1=50.0, decay=10.0, length=0.3)
    return [finish(x, 100)]


def sfx_scratch(rng):
    """搓碟（硬切、冷场）：噪音过带通，中心频率前后来回扫。"""
    n = int(0.34 * SR)
    x = new_bar(n)
    sin = math.sin
    low = band = 0.0
    q = 0.25
    for i in range(n):
        p = i / n
        c = 0.5 - 0.5 * math.cos(TAU * 1.5 * p)
        f = 2.0 * sin(math.pi * (400.0 + 2600.0 * c) / SR)
        v = rng.uniform(-1.0, 1.0)
        low += f * band
        high = v - low - q * band
        band += f * high
        env = min(1.0, i / (0.01 * SR)) * (1.0 - p) ** 0.6
        x[i] = 0.8 * band * env
    return [finish(x, 80)]


def sfx_goal(rng):
    """分数过了通关线：大三和弦往上跑，最后一个音拖长，上面一层亮的泛音。"""
    x = new_bar(int(1.3 * SR))
    for k, m in enumerate((72, 76, 79, 84, 88, 91)):
        start = int(k * 0.06 * SR)
        saw_note(x, start, len(x) - start, mtof(m), 0.16, detunes=(-9.0, 9.0), cutoff=3200.0, cutoff_env=2500.0,
                 env_speed=5.0, decay=2.4, release=0.06)
    sine_note(x, int(0.3 * SR), len(x) - int(0.3 * SR), mtof(96), 0.12, partials=((1, 1.0), (2, 0.3)), attack=0.05, decay=2.5, release=0.1)
    return [finish(x, 200)]


# ---------------------------------------------------------------- 输出

# 名字 → (怎么做, 响度)。Clip 按平均响度（RMS，dBFS）对齐：鼓最响，铺底、琶音最轻，几轨叠起来大致平衡；
# 峰值不超过 PEAK_CAP。界面音效按峰值（0–1）。
PEAK_CAP = 0.95
CLIPS = {
    "drum_house": (drum_house, -14.0),
    "drum_dnb": (drum_dnb, -15.0),
    "drum_dubstep": (drum_dubstep, -15.0),
    "drum_techno": (drum_techno, -14.5),
    "bass_trance": (bass_trance, -17.0),
    "bass_dubstep": (bass_dubstep, -17.0),
    "bass_techno": (bass_techno, -17.0),
    "lead_trance": (lead_trance, -19.0),
    "lead_house": (lead_house, -20.0),
    "chord_house": (chord_house, -21.0),
    "pad_trance": (pad_trance, -22.0),
    "arp_trance": (arp_trance, -22.0),
    "vocal_futurebass": (vocal_futurebass, -20.0),
    "fx_riser": (fx_riser, -21.0),
    "fx_impact": (fx_impact, -15.0),
}

SFX = {
    "place": (sfx_place, 0.5),
    "remove": (sfx_remove, 0.45),
    "deny": (sfx_deny, 0.45),
    "tick": (sfx_tick, 0.35),
    "combo": (sfx_combo, 0.45),
    "section_ok": (sfx_section_ok, 0.5),
    "section_fail": (sfx_section_fail, 0.5),
    "win": (sfx_win, 0.5),
    "lose": (sfx_lose, 0.5),
    "coin": (sfx_coin, 0.3),
    "bonus": (sfx_bonus, 0.45),
    "clash": (sfx_clash, 0.5),
    "scratch": (sfx_scratch, 0.45),
    "goal": (sfx_goal, 0.5),
}


def write(path: str, bars: list, level: float) -> None:
    """level < 0：按平均响度（dBFS）对齐，峰值不超过 PEAK_CAP；level > 0：按峰值。"""
    data = [s for bar in bars for s in bar]
    top = max(1e-9, max(abs(s) for s in data))
    if level < 0.0:
        rms = max(1e-9, math.sqrt(sum(s * s for s in data) / len(data)))
        gain = min(10.0 ** (level / 20.0) / rms, PEAK_CAP / top)
    else:
        gain = level / top
    pcm = array("h", (max(-32767, min(32767, int(round(s * gain * 32767.0)))) for s in data))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main() -> None:
    only = set(sys.argv[1:])
    for folder, table in (("clips", CLIPS), ("sfx", SFX)):
        out_dir = os.path.join(ROOT, "assets", "audio", folder)
        os.makedirs(out_dir, exist_ok=True)
        for name, (make, peak) in table.items():
            if only and name not in only:
                continue
            seed = sum(ord(c) for c in name)
            random.seed(seed)
            bars = make(random.Random(seed))
            path = os.path.join(out_dir, name + ".wav")
            write(path, bars, peak)
            frames = sum(len(b) for b in bars)
            print("%-18s %5.2f 秒  %s" % (name, frames / SR, os.path.relpath(path, ROOT)))


if __name__ == "__main__":
    main()
