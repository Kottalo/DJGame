# /// script
# requires-python = ">=3.12"
# dependencies = ["pedalboard>=0.9.26", "numpy"]
# ///
"""游戏里 14 张 Clip 的声音（Synthwave，120 BPM，A 小调）：鼓用 FL 自带的 Linn 鼓机采样，其余用用户的 Vital 渲染。
音色、和弦、旋律、效果链都和 tools/demo_synthwave.py 的小样一样（用户听过说“方向对了”），这里拆成一张张 Clip。

用法（在项目根目录）：uv run tools/render_clips.py [名字…]     → assets/audio/clips/*.wav（不写名字就全部重做）
然后让 Godot 重新导入：GODOT --headless --path . --import

每个文件：44.1 kHz、16 位、立体声，5 小节 = 4 小节的本体 + 1 小节的“尾巴”（混响、回声、释音）。
- 本体：从静音开始渲染（前面没有别的声音），第 1 小节第 1 个采样就是开头。
- 尾巴：同一次渲染里本体后面接着的声音（前 0.25 秒原样，到 1 秒淡到 0，后面是静音）。
  游戏拼声音时（scripts/core/mixdown.gd）尾巴放在另一条流里、叠在下一段上：同一张 Clip 连着放和一口气渲染的一样，
  换成别的 Clip 或者空着，尾巴自己淡掉，不会一刀切断，也不会爆音。
- 响度按本体的平均响度（RMS）对齐，峰值不超过 0.95；几轨叠起来由 Music 总线的限制器兜底。
- 贝斯、铺底、和弦切音每拍被压一下（侧链“泵”），不管配的是哪张鼓都对得上。
"""
import os
import sys

import numpy as np
from pedalboard import Chorus, Compressor, Delay, Distortion, HighpassFilter, Limiter, LowpassFilter, Pedalboard, Reverb

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import demo_synthwave as S  # noqa: E402  Synthwave 的速度、和弦、旋律、鼓、效果链
from render_vital import Vital, vital_data_dir, write  # noqa: E402

SR, BEAT, BAR, STEP = S.SR, S.BEAT, S.BAR, S.STEP
BODY = 4 * BAR
LEN = 5 * BAR
OUT = os.path.join(ROOT, "assets", "audio", "clips")
PEAK = 0.95


# ---------------------------------------------------------------- 小工具

def blank() -> np.ndarray:
    return np.zeros((2, LEN), np.float32)


def pump(depth: float, tau: float = 0.08) -> np.ndarray:
    """每拍开头压到 1 - depth（4 毫秒滑下去，不是一下子掉下去，不然每拍都“咔”一下），按 tau 秒回来。"""
    pos = (np.arange(LEN) % BEAT) / SR
    return (1.0 - depth * S.duck_shape(pos, tau)).astype(np.float32)


def rms_db(x: np.ndarray) -> float:
    return 20 * np.log10(np.sqrt(np.mean(x[:, :BODY] ** 2)) + 1e-12)


def finish(x: np.ndarray, level: float, limit: bool = False) -> np.ndarray:
    """尾巴淡掉，按本体的响度对齐。limit：鼓和效果类的瞬间很尖，只按峰值卡会太轻，先过限幅器再对齐。"""
    t = np.arange(BAR) / SR
    fade = np.clip((1.0 - t) / 0.75, 0.0, 1.0)
    fade = np.where(t < 0.25, 1.0, 0.5 - 0.5 * np.cos(np.pi * fade)).astype(np.float32)
    x = x.copy()
    x[:, BODY:] *= fade
    if limit:
        for _ in range(3):   # 限幅会把响度压低一点，来回几次逼近目标
            x = Pedalboard([Limiter(-1.5, 40.0)])((x * 10 ** ((level - rms_db(x)) / 20)).astype(np.float32), SR)
    gain = min(10 ** ((level - rms_db(x)) / 20), PEAK / (np.abs(x).max() + 1e-9))
    return (x * gain).astype(np.float32)


def layer(x: np.ndarray, db: float) -> np.ndarray:
    """鼓的一条（底鼓、军鼓……）按本体的响度摆好。"""
    return x * 10 ** ((db - rms_db(x)) / 20) if np.abs(x).max() > 0 else x


# ---------------------------------------------------------------- 鼓（Linn 鼓机）

class Kit:
    def __init__(self):
        self.kick = S.make_kick()
        self.kick909 = S.sample(r"Kicks\909 Kick.wav")
        snare, clap = S.sample(r"Snares\Linn Snare.wav"), S.sample(r"Percussion\909 Clap.wav")
        big = np.zeros((2, max(snare.shape[1], clap.shape[1])), np.float32)
        big[:, :snare.shape[1]] += snare / np.abs(snare).max()
        big[:, :clap.shape[1]] += 0.5 * clap / np.abs(clap).max()
        self.big = S.gated(big, 0.26)                 # 门限混响的军鼓 + 拍手
        self.snare = snare / np.abs(snare).max()      # 干的军鼓（鬼音、加花）
        self.clap = S.gated(clap / np.abs(clap).max(), 0.14, mix=0.5)
        tom = S.sample(r"Toms\Linn Tom.wav")
        self.toms = [S.gated(S.repitch(tom, r), 0.2, mix=0.6) for r in (1.35, 1.12, 0.94, 0.78)]
        self.ch, self.oh = S.sample(r"Hats\Linn CH.wav"), S.sample(r"Hats\Linn OH.wav")
        self.tamb, self.rim = S.sample(r"Percussion\Linn Tamb.wav"), S.sample(r"Snares\Linn Rim.wav")
        self.crash = S.sample(r"Cymbals\Linn Crash.wav")

    def tom_fill(self, buf, base):
        for k, s in enumerate((12, 13, 14, 15)):
            S.place(buf, self.toms[k], base + s, 0.8 + 0.07 * k, (0.5, 0.2, -0.2, -0.5)[k])


def mix_kit(kick, snare, hats, toms=None) -> np.ndarray:
    x = layer(kick, -15.0) + layer(snare, -17.0) + layer(hats, -29.0)
    if toms is not None and np.abs(toms).max() > 0:
        x += toms * 10 ** ((-24.0 - 20 * np.log10(np.sqrt(np.mean(toms[:, 3 * BAR:BODY] ** 2)) + 1e-12)) / 20)
    return x


def drum_four(kit: Kit) -> np.ndarray:
    """四踩鼓：每拍一下底鼓，2、4 拍门限混响的军鼓，十六分闭镲、反拍铃鼓；第 4 小节末尾筒鼓加花。"""
    kick, snare, hats, toms = blank(), blank(), blank(), blank()
    for bar in range(4):
        base, fill = bar * 16, bar == 3
        for s in (0, 4, 8, 12):
            if not (fill and s == 12):
                S.place(kick, kit.kick, base + s, 1.0)
        S.place(snare, kit.big, base + 4, 1.0)
        if not fill:
            S.place(snare, kit.big, base + 12, 1.0)
        else:
            kit.tom_fill(toms, base)
        for s in range(16):
            if fill and s >= 12:
                continue
            if s == 14 and bar % 2 == 1:
                S.place(hats, kit.oh, base + s, 0.55, 0.3)
            else:
                S.place(hats, kit.ch, base + s, 0.7 if s % 2 == 0 else 0.38, 0.35 if s % 2 == 0 else -0.35)
            if s % 4 == 2:
                S.place(hats, kit.tamb, base + s, 0.4, -0.5)
    return mix_kit(kick, snare, hats, toms)


def drum_techno(kit: Kit) -> np.ndarray:
    """工业鼓：更硬的 909 底鼓四踩，2、4 拍拍手（不要大混响），反拍开镲、十六分闭镲、切分的边击；第 4 小节末尾拍手连击。"""
    kick, snare, hats = blank(), blank(), blank()
    hard = Pedalboard([Distortion(drive_db=6.0), HighpassFilter(35.0)])(kit.kick909, SR)
    hard = hard / np.abs(hard).max()
    n = max(kit.kick.shape[1], hard.shape[1])
    thump = np.zeros((2, n), np.float32)
    thump[:, :kit.kick.shape[1]] += 0.75 * kit.kick
    thump[:, :hard.shape[1]] += 0.6 * hard
    for bar in range(4):
        base, fill = bar * 16, bar == 3
        for s in (0, 4, 8, 12):
            S.place(kick, thump, base + s, 1.0)
        for s in (4, 12):
            S.place(snare, kit.clap, base + s, 1.0)
        if fill:
            for k, s in enumerate((13, 14, 15)):
                S.place(snare, kit.clap, base + s, 0.35 + 0.15 * k)
        for s in (3, 11) if bar % 2 == 0 else (3, 6, 11):
            S.place(snare, kit.rim, base + s, 0.35, 0.4)
        for s in range(16):
            if s % 4 == 2:
                S.place(hats, kit.oh, base + s, 0.5, 0.25)
            else:
                S.place(hats, kit.ch, base + s, 0.6 if s % 4 == 0 else 0.32, -0.3 if s % 2 else 0.3)
    return mix_kit(kick, snare, hats)


def drum_half(kit: Kit) -> np.ndarray:
    """半拍鼓：第 1 拍底鼓，第 3 拍一下大的门限混响军鼓（一小节一下），八分闭镲；第 4 小节末尾筒鼓加花。"""
    kick, snare, hats, toms = blank(), blank(), blank(), blank()
    for bar in range(4):
        base, fill = bar * 16, bar == 3
        for s in ((0,) if bar % 2 == 0 else (0, 10)):
            S.place(kick, kit.kick, base + s, 1.0)
        S.place(snare, kit.big, base + 8, 1.0)
        if fill:
            kit.tom_fill(toms, base)
        for s in range(0, 16, 2):
            if fill and s >= 12:
                continue
            if s == 14 and bar % 2 == 1:
                S.place(hats, kit.oh, base + s, 0.55, 0.3)
            else:
                S.place(hats, kit.ch, base + s, 0.7 if s % 4 == 0 else 0.45, 0.3 if s % 4 == 0 else -0.3)
    return mix_kit(kick, snare, hats, toms)


def drum_break(kit: Kit) -> np.ndarray:
    """碎拍：底鼓 1、“1 的后半”、3 拍的后半，2、4 拍门限混响的军鼓，中间几下干的鬼音；第 4 小节末尾军鼓连击。"""
    kick, snare, hats = blank(), blank(), blank()
    for bar in range(4):
        base, fill = bar * 16, bar == 3
        for s in ((0, 2, 10, 11) if bar % 2 == 0 else (0, 2, 10)):
            S.place(kick, kit.kick, base + s, 1.0 if s in (0, 10) else 0.75)
        S.place(snare, kit.big, base + 4, 1.0)
        S.place(snare, kit.big, base + 12, 1.0)
        for s in (7, 9) if not fill else ():
            S.place(snare, kit.snare, base + s, 0.28, -0.2)
        if not fill:
            S.place(snare, kit.snare, base + 15, 0.3, -0.2)
        else:
            for k, s in enumerate((13, 14, 15)):
                S.place(snare, kit.snare, base + s, 0.4 + 0.2 * k)
        for s in range(0, 16, 2):
            if s == 14 and bar == 1:
                S.place(hats, kit.oh, base + s, 0.55, 0.3)
            else:
                S.place(hats, kit.ch, base + s, 0.7 if s % 4 == 0 else 0.5, 0.3 if s % 4 == 0 else -0.3)
            S.place(hats, kit.ch, base + s + 1, 0.22, -0.4)
    return mix_kit(kick, snare, hats)


# ---------------------------------------------------------------- 合成器的部分（Vital）

def chord_at(step: int) -> int:
    """第几个十六分在哪个和弦里（S.CHORDS 的下标）。"""
    for i, (start, length, _n, _t) in enumerate(S.CHORDS):
        if start <= step % 64 < start + length:
            return i
    return 0


def notes_rolling() -> list:
    """滚动贝斯：每拍后三个十六分（底鼓那一下空出来），中音区（出声 A2 上下），最后一下高八度。Moog Pluck 出声低一个八度，所以 +24。"""
    out = []
    for b, root in enumerate(S.ROOTS):
        for beat in range(4):
            for k in (1, 2, 3):
                out.append((b * 16 + beat * 4 + k, 0.8, root + 24 + (12 if beat == 3 and k == 3 else 0), 100 if k == 1 else 88))
    return out


def notes_sub() -> list:
    """次低音：一小节一个根音的长音（Jupiter Bass 出声低一个八度，+12 后出声 A1、F1、D2、E2）。"""
    return [(b * 16, 15.8, root + 12, 105) for b, root in enumerate(S.ROOTS)]


def notes_wobble() -> list:
    """摇摆贝斯：一小节一个根音（出声 A2、F2、D3、E3），第 4 拍后半空出来给鼓。"""
    return [(b * 16, 14.0, root + 12, 110) for b, root in enumerate(S.ROOTS)]


def notes_lead() -> list:
    return [(s, n - 0.1, m, 100) for s, n, m in S.LEAD_A]


def notes_pluck() -> list:
    """拨弦：3-3-2 切分，只弹和弦里的音（高一个八度，从上往下），Moog Pluck 出声低一个八度所以再 +12。"""
    order = (3, 2, 1, 3, 2, 3)
    out = []
    for bar in range(4):
        for k, s in enumerate((0, 3, 6, 8, 11, 14)):
            step = bar * 16 + s
            tones = S.CHORDS[chord_at(step)][3]
            out.append((step, 1.6, tones[order[k]] + 24, 104 if k in (0, 3) else 92))
    return out


def wobble_filter(x: np.ndarray) -> np.ndarray:
    """低通的开合跟着 LFO 走，LFO 一拍一换快慢（每拍 2、4、3、1 次，每小节错开一拍），和旧的摇摆贝斯一样。"""
    rates = (2.0, 4.0, 3.0, 1.0)
    i = np.arange(x.shape[1])
    beat = i // BEAT
    pos = (i % BEAT) / BEAT
    rate = np.array(rates)[(beat % 4 + beat // 4) % 4]
    lfo = 0.5 - 0.5 * np.cos(2 * np.pi * rate * pos)
    fc = 120.0 + 2600.0 * lfo ** 2
    f = 2.0 * np.sin(np.pi * fc / SR)
    q = 1.0 / 5.0
    out = np.empty_like(x)
    for ch in range(2):
        low = band = 0.0
        src, ff, y = x[ch].tolist(), f.tolist(), [0.0] * x.shape[1]
        for k in range(len(src)):   # Chamberlin 状态变量滤波器（低通），截止频率逐个采样变
            low += ff[k] * band
            band += ff[k] * (src[k] - low - q * band)
            y[k] = low
        out[ch] = np.tanh(1.8 * np.array(y, np.float32))
    return out


def vital_clip(vital: Vital, part: str, notes: list, preset: str | None = None, overrides: dict | None = None, chain=None) -> np.ndarray:
    """用 demo_synthwave 里这个声部的音色和效果链渲染（preset / overrides / chain 给了就换掉）。"""
    p, o, c, *_rest = S.VITAL_PARTS[part] if part in S.VITAL_PARTS else (None, {}, None)
    vital.load(os.path.join(vital_data_dir(), preset or p), bpm=S.BPM, overrides=overrides if overrides is not None else o)
    x = vital.render(notes, LEN / SR, STEP)
    return (chain or c)()(x, SR)


def rolling_bass(vital: Vital) -> np.ndarray:
    x = vital_clip(vital, "bass", notes_rolling(), chain=lambda: Pedalboard([
        HighpassFilter(90.0), Distortion(drive_db=4.0), LowpassFilter(2800.0), Compressor(-18.0, 3.0, 5.0, 80.0)]))
    return x


def sub_bass(vital: Vital) -> np.ndarray:
    x = vital_clip(vital, "sub", notes_sub(), preset=r"Yuli Yolo\Presets\Factory Presets\Jupiter Bass.vital", overrides={},
                   chain=lambda: Pedalboard([HighpassFilter(28.0), LowpassFilter(500.0), Distortion(drive_db=2.0)]))
    return x * pump(0.65)


def wobble(vital: Vital) -> np.ndarray:
    x = vital_clip(vital, "wobble", notes_wobble(), preset=r"Glorkglunk\Presets\Digestive Trauma.vital", overrides={},
                   chain=lambda: Pedalboard([HighpassFilter(35.0)]))
    return wobble_filter(x)


def supersaw(vital: Vital) -> np.ndarray:
    return S.haas(vital_clip(vital, "lead", notes_lead()), 0.011, 0.5)


def pluck(vital: Vital) -> np.ndarray:
    return vital_clip(vital, "pluck", notes_pluck(), preset=r"In The Mix\Presets\Moog Pluck.vital", overrides={"filter_1_cutoff": 80.0},
                      chain=lambda: Pedalboard([
                          HighpassFilter(200.0), Chorus(rate_hz=0.5, depth=0.25, centre_delay_ms=8.0, feedback=0.0, mix=0.4),
                          Delay(S.DOTTED_8TH, 0.3, 0.25), Reverb(room_size=0.5, wet_level=0.2, dry_level=1.0, width=1.0)]))


def stabs(vital: Vital) -> np.ndarray:
    return S.haas(vital_clip(vital, "chords", S.stabs()), 0.011, 0.5) * pump(0.3)


def warm_pad(vital: Vital) -> np.ndarray:
    return vital_clip(vital, "pad", S.pad()) * pump(0.45)


def arp16(vital: Vital) -> np.ndarray:
    return vital_clip(vital, "arp", S.arp())


# ---------------------------------------------------------------- 效果（从 Clip 开头放起，4 小节）

def riser(kit: Kit) -> np.ndarray:
    """升调：噪音的带通 4 小节从低扫到高、越来越响；后两小节军鼓连击（八分 → 十六分，越来越响），到段落交界正好收住。"""
    rng = np.random.default_rng(11)
    p = np.arange(BODY) / BODY
    f = 2.0 * np.sin(np.pi * np.minimum(300.0 * (9000.0 / 300.0) ** p, 9000.0) / SR)
    gain = 0.04 + 0.96 * p ** 2.5
    q = 1.0 / 3.0
    sweep = blank()
    for ch in range(2):
        noise, ff = rng.uniform(-1, 1, BODY).tolist(), f.tolist()
        low = band = 0.0
        y = [0.0] * BODY
        for i in range(BODY):
            low += ff[i] * band
            band += ff[i] * (noise[i] - low - q * band)
            y[i] = band
        sweep[ch, :BODY] = np.array(y, np.float32) * gain
    sweep[:, BODY - 220:BODY] *= np.linspace(1.0, 0.0, 220, dtype=np.float32)
    roll = blank()
    steps = [32 + 2 * k for k in range(8)] + [48 + k for k in range(16)]
    for k, s in enumerate(steps):
        S.place(roll, kit.snare, s, 0.15 + 0.85 * (k / (len(steps) - 1)) ** 1.5, 0.25 * (-1) ** k)
    roll = Pedalboard([HighpassFilter(150.0), Reverb(room_size=0.5, wet_level=0.25, dry_level=1.0, width=1.0)])(roll, SR)
    return layer(sweep, -23.0) + layer(roll, -24.0)


def impact(kit: Kit) -> np.ndarray:
    """冲击：段落第一拍一下重的——往下滑的低频（60 → 32 Hz）+ 底鼓 + 门限混响的军鼓 + 大混响的镲片，三秒多的尾巴，后面静音。"""
    x = blank()
    n = int(2.6 * SR)
    t = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(32.0 + 28.0 * np.exp(-t * 6.0)) / SR
    boom = (np.tanh(1.4 * np.sin(ph)) * np.exp(-t * 1.6)).astype(np.float32)
    x[:, :n] += 0.8 * boom
    S.place(x, kit.kick, 0, 0.9)
    S.place(x, kit.big, 0, 0.7)
    wash = blank()
    S.place(wash, kit.crash, 0, 1.0)
    wash = Pedalboard([HighpassFilter(300.0), Reverb(room_size=0.95, damping=0.3, wet_level=0.6, dry_level=1.0, width=1.0)])(wash, SR)
    return x + 0.6 * wash


# 文件名（assets/audio/clips/，data/clips/*.tres 指着它）→ (Clip, 怎么做, 用到什么, 响度 RMS dBFS)
CLIPS = {
    "drum_house": ("four_floor", drum_four, "kit", -14.5),
    "drum_techno": ("techno_drum", drum_techno, "kit", -15.0),
    "drum_dubstep": ("halftime", drum_half, "kit", -16.0),
    "drum_dnb": ("amen_break", drum_break, "kit", -15.0),
    "bass_trance": ("rolling_bass", rolling_bass, "vital", -18.0),
    "bass_techno": ("sub_bass", sub_bass, "vital", -18.0),
    "bass_dubstep": ("wobble", wobble, "vital", -17.0),
    "lead_trance": ("supersaw", supersaw, "vital", -19.5),
    "lead_house": ("pluck", pluck, "vital", -20.5),
    "chord_house": ("stabs", stabs, "vital", -21.5),
    "pad_trance": ("warm_pad", warm_pad, "vital", -22.0),
    "arp_trance": ("arp16", arp16, "vital", -22.5),
    "fx_riser": ("riser", riser, "kit", -21.0),
    "fx_impact": ("impact", impact, "kit", -19.0),
}


def main() -> None:
    only = set(sys.argv[1:])
    unknown = only - set(CLIPS) - {v[0] for v in CLIPS.values()}
    if unknown:
        raise SystemExit("不认识：%s（可以写文件名或 Clip 的 id：%s）" % (", ".join(sorted(unknown)), ", ".join(CLIPS)))
    kit = vital = None
    os.makedirs(OUT, exist_ok=True)
    for name, (clip_id, make, needs, level) in CLIPS.items():
        if only and name not in only and clip_id not in only:
            continue
        if needs == "kit":
            kit = kit or Kit()
            x = make(kit)
        else:
            vital = vital or Vital()
            x = make(vital)
        x = finish(x, level, limit=needs == "kit")
        path = os.path.join(OUT, name + ".wav")
        write(path, x)
        tail = float(np.sqrt(np.mean(x[:, BODY:BODY + SR // 4] ** 2)) + 1e-12)
        print("%-13s %-13s 响度 %6.1f dB  峰值 %.2f  尾巴前 0.25 秒 %6.1f dB  → %s"
              % (name, clip_id, rms_db(x), float(np.abs(x).max()), 20 * np.log10(tail), os.path.relpath(path, ROOT)))


if __name__ == "__main__":
    main()
