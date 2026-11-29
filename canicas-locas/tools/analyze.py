"""Measure every raw render: peak, spectral centroid (of the first 0.2 s) and length, and flag NaN.

python3 tools/analyze.py raw

The raw renders are 32-bit float at the physics' own scale, so a peak above 0 dB here is not clipping;
tools/finish.py levels them. Needs Python 3.9 or newer with numpy and soundfile, or, with uv:
uv run --with numpy --with soundfile python tools/analyze.py raw

History
  2026-11-24  Created for Canicas Locas.
  2026-11-28  Docstring corrected to what the code measures (it computes no RMS and flags only NaN), with a
              requirements note, for the student repository (Claude, for Greg); the code is unchanged.
"""
import sys, glob, os, numpy as np, soundfile as sf
raw = sys.argv[1]
rows = []
for p in sorted(glob.glob(os.path.join(raw, "*.wav"))):
    x, sr = sf.read(p)
    name = os.path.basename(p)[:-4]
    bad = "NaN" if not np.isfinite(x).all() else ""
    pk = np.max(np.abs(x)) if not bad else float("nan")
    X = np.abs(np.fft.rfft(x[: int(sr * 0.2)] if len(x) > sr * 0.2 else x))
    f = np.fft.rfftfreq(min(len(x), int(sr * 0.2)), 1 / sr)
    m = f < 20000
    cen = float((X[m] * f[m]).sum() / max(X[m].sum(), 1e-30))
    rows.append((name, pk, cen, len(x) / sr, bad))
for r in rows:
    print(f"{r[0]:32s} peak {20*np.log10(max(r[1],1e-30)):7.1f} dB  centroid {r[2]:7.0f} Hz  {r[3]:.2f}s {r[4]}")
