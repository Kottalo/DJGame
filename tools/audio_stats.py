# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pedalboard>=0.9.26"]
# ///
"""量一段音乐的“听感指标”，拿来和参考曲比（用户的参考：One Step From Eden 的原声，只量不抄）。

用法（在项目根目录）：
    uv run tools/audio_stats.py shots/audio/demo_v1.wav [更多文件…] [--ref 参考曲的文件夹] [--start 秒 --seconds 秒]
不给 --ref 时用 One Step From Eden 的原声文件夹（Steam 的 music 目录）里的 8 首，量出范围当标尺。

量的东西：
- 响度（RMS dBFS）、冲击力（峰值比平均响度高几 dB；鼓越冲越大）
- 频段占比：超低 20–60 Hz / 低 60–250 / 中 250–2k / 高 2k–8k / 空气 8k 以上（参考曲高频 7–10%，太少就闷）
- 立体声宽度（侧 ÷ 中）、鼓占的比例（中值滤波把频谱分成打击和持续的两部分）
- 速度（120–200 BPM 里自相关最强的）、调（Krumhansl 音级分布）
"""
import argparse
import os

import numpy as np
from pedalboard.io import AudioFile

REF = r"C:\Program Files (x86)\Steam\steamapps\music\One Step From Eden Soundtrack"
REF_TRACKS = ["01_Main_Theme", "03_Battle_of_Ice_I", "05_Battle_of_Nature_I", "07_Battle_of_Ruins_I", "09_Battle_of_Fire_I",
              "14_Perpetual Motion - Hazel's Theme", "16_Hot Blooded - Gunner's Theme", "27_One Step From Eden - Terrable's Theme"]
NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
MAJ = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
MIN = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
BANDS = [(20, 60), (60, 250), (250, 2000), (2000, 8000), (8000, 20000)]


def read(path: str, start: float = 0.0, seconds: float | None = None):
    with AudioFile(path) as af:
        sr = int(af.samplerate)
        af.seek(min(int(start * sr), max(0, af.frames - 1)))
        n = af.frames - af.tell() if seconds is None else min(af.frames - af.tell(), int(seconds * sr))
        x = af.read(n)
    return sr, (np.vstack([x[0], x[0]]) if x.shape[0] == 1 else x[:2])


def _medfilt(a: np.ndarray, k: int, axis: int) -> np.ndarray:
    a = np.moveaxis(a, axis, -1)
    p = np.pad(a, [(0, 0)] * (a.ndim - 1) + [(k // 2, k // 2)], mode="edge")
    return np.moveaxis(np.median(np.lib.stride_tricks.sliding_window_view(p, k, axis=-1), axis=-1), -1, axis)


def stats(sr: int, x: np.ndarray) -> dict:
    mono = x.mean(0)
    nfft, hop = 4096, 1024
    win = np.hanning(nfft)
    spec = np.array([np.abs(np.fft.rfft(mono[i:i + nfft] * win)) for i in range(0, mono.size - nfft, hop)])
    freqs = np.fft.rfftfreq(nfft, 1 / sr)
    power = (spec ** 2).sum(0)
    tot = power[freqs >= 20].sum()
    band = [power[(freqs >= a) & (freqs < b)].sum() / tot * 100 for a, b in BANDS]
    # 速度：频谱通量的自相关，120–200 BPM 里最强的
    flux = np.maximum(np.diff(np.log1p(spec), axis=0), 0).sum(1)
    flux = np.maximum(flux - np.convolve(flux, np.ones(16) / 16, mode="same"), 0)
    fps = sr / hop
    ac = np.correlate(flux, flux, mode="full")[flux.size - 1:]
    best = max(np.arange(120.0, 200.0, 0.5), key=lambda bpm: np.interp(60 * fps / bpm, np.arange(ac.size), ac))
    # 调
    chroma = np.zeros(12)
    sel = (freqs > 55) & (freqs < 2000)
    pc = (np.round(12 * np.log2(freqs[sel] / 440.0)) + 9) % 12
    for k in range(12):
        chroma[k] = power[sel][pc == k].sum()
    keys = sorted([(np.corrcoef(np.roll(MAJ, k), chroma)[0, 1], NAMES[k] + " 大调") for k in range(12)]
                  + [(np.corrcoef(np.roll(MIN, k), chroma)[0, 1], NAMES[k] + " 小调") for k in range(12)], reverse=True)
    # 鼓占的比例
    small = spec[::2, ::4]
    h, p = _medfilt(small, 17, 0), _medfilt(small, 17, 1)
    perc = float((p ** 2).sum() / ((p ** 2).sum() + (h ** 2).sum()) * 100)
    rms = float(np.sqrt(np.mean(x ** 2)))
    side = (x[0] - x[1]) / 2
    return dict(rms=20 * np.log10(rms + 1e-12), crest=20 * np.log10(float(np.abs(x).max()) / (rms + 1e-12)), band=band,
                width=float(np.sqrt(np.mean(side ** 2)) / (np.sqrt(np.mean(mono ** 2)) + 1e-12)), perc=perc, bpm=float(best), key=keys[0][1])


def line(name: str, r: dict) -> str:
    return ("%-30s 响度 %5.1f dB  冲击 %4.1f dB  超低/低/中/高/空气 %4.1f/%4.1f/%4.1f/%4.1f/%4.1f%%  宽度 %.2f  鼓 %4.1f%%  %5.1f BPM  %s"
            % (name[:30], r["rms"], r["crest"], *r["band"], r["width"], r["perc"], r["bpm"], r["key"]))


def main() -> None:
    ap = argparse.ArgumentParser(description="量音乐的听感指标，和参考曲比")
    ap.add_argument("files", nargs="+")
    ap.add_argument("--ref", default=REF)
    ap.add_argument("--start", type=float, default=0.0)
    ap.add_argument("--seconds", type=float, default=None)
    args = ap.parse_args()
    refs = []
    if os.path.isdir(args.ref):
        for t in REF_TRACKS:
            path = os.path.join(args.ref, t + ".wav")
            if os.path.exists(path):
                refs.append(stats(*read(path, 25.0, 40.0)))
    if refs:
        lo = {k: min(r[k] for r in refs) for k in ("rms", "crest", "width", "perc")}
        hi = {k: max(r[k] for r in refs) for k in ("rms", "crest", "width", "perc")}
        blo = [min(r["band"][i] for r in refs) for i in range(5)]
        bhi = [max(r["band"][i] for r in refs) for i in range(5)]
        print("参考曲 %d 首的范围：响度 %.1f..%.1f dB  冲击 %.1f..%.1f dB  超低/低/中/高/空气 %s  宽度 %.2f..%.2f  鼓 %.1f..%.1f%%"
              % (len(refs), lo["rms"], hi["rms"], lo["crest"], hi["crest"], " / ".join("%.0f..%.0f" % (a, b) for a, b in zip(blo, bhi)),
                 lo["width"], hi["width"], lo["perc"], hi["perc"]))
    for f in args.files:
        r = stats(*read(f, args.start, args.seconds))
        print(line(os.path.basename(f), r))
        if refs:
            off = []
            for k, label in (("crest", "冲击"), ("width", "宽度"), ("perc", "鼓")):
                if not lo[k] <= r[k] <= hi[k]:
                    off.append("%s %.2f（参考 %.2f..%.2f）" % (label, r[k], lo[k], hi[k]))
            for i, label in enumerate(("超低", "低", "中", "高", "空气")):
                if not blo[i] <= r["band"][i] <= bhi[i]:
                    off.append("%s %.1f%%（参考 %.1f..%.1f%%）" % (label, r["band"][i], blo[i], bhi[i]))
            print("    不在参考范围里：" + ("；".join(off) if off else "没有"))


if __name__ == "__main__":
    main()
