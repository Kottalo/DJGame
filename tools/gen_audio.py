#!/usr/bin/env python3
"""界面音效（放下、拿掉、结算、通关……）的占位生成器。只用 Python 标准库（没有 numpy）。

用法（在项目根目录）：python -I tools/gen_audio.py [名字…]
输出：assets/audio/sfx/*.wav；16 位、单声道、44.1 kHz。

Clip 的声音不在这里做了：音乐定成 Synthwave 以后由 tools/render_clips.py 用 Vital 和鼓采样渲染（120 BPM、立体声）。
"""
import math
import os
import random
import sys
import wave
from array import array

SR = 44100
TAU = 2.0 * math.pi
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def mtof(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


# ---------------------------------------------------------------- 小工具

def new_bar(n: int) -> list:
    return [0.0] * n


def finish(buf: list, fade: int = 120) -> list:
    """末尾 fade 个采样淡到 0。"""
    n = len(buf)
    for i in range(fade):
        buf[n - fade + i] *= (fade - 1 - i) / fade
    return buf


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

# 名字 → (怎么做, 峰值 0–1)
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


def write(path: str, bars: list, peak: float) -> None:
    data = [s for bar in bars for s in bar]
    gain = peak / max(1e-9, max(abs(s) for s in data))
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
    out_dir = os.path.join(ROOT, "assets", "audio", "sfx")
    os.makedirs(out_dir, exist_ok=True)
    for name, (make, peak) in SFX.items():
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
