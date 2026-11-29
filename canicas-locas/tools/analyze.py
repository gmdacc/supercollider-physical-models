"""Measure every raw render: peak, spectral centroid (of the first 0.2 s) and length, and flag NaN or infinite samples.

python3 tools/analyze.py raw

The raw renders are 32-bit float at the physics' own scale, so a peak above 0 dB here is not clipping;
tools/finish.py levels them. Run it from the canicas-locas folder; on Windows type py for python3. It
needs Python 3.9 or newer with numpy and soundfile. With uv, which fetches them for this run, nothing
needs installing:
uv run --with numpy --with soundfile python tools/analyze.py raw
Exit status: 0 done; 1 no renders in the folder; 2 a setup problem (the Python version, a missing
package, or the wrong arguments), with the uv line to use.

History
  2026-11-24  Created for Canicas Locas.
  2026-11-28  Docstring corrected to what the code measures (it computes no RMS and flags only NaN), with a
              requirements note, for the student repository (Claude, for Greg); the code is unchanged.
  2026-11-28  After a review: it checks the Python version and its imports before anything else, and
              prints the uv line and exits 2 if one is missing; it prints its usage and exits 2 without
              one argument; and it says so and exits 1 if the folder holds no renders. The measurements
              are unchanged.
  2026-11-28  The flag reads NaN/Inf, since it catches infinite samples too.
"""
import sys, glob, os

UV = "uv run --with numpy --with soundfile python tools/analyze.py raw"
if sys.version_info < (3, 9):
    print("analyze.py needs Python 3.9 or newer. With uv, from the canicas-locas folder:")
    print("    " + UV.replace("uv run ", "uv run --python 3.12 ", 1))
    sys.exit(2)
try:
    import numpy as np
    import soundfile as sf
except (ImportError, OSError) as error:
    print(f"analyze.py needs numpy and soundfile, and could not load them ({error}).")
    print("With uv, which fetches them for this run, from the canicas-locas folder:")
    print("    " + UV)
    sys.exit(2)
if len(sys.argv) != 2:
    print("usage: python3 tools/analyze.py raw   (or raw_factory; from the canicas-locas folder; on Windows, py for python3)")
    sys.exit(2)

raw = sys.argv[1]
if not glob.glob(os.path.join(raw, "*.wav")):
    print(f"no .wav renders in {raw}: render them first with  sclang src/" + ("factory_bank.scd" if "factory" in str(raw) else "marble_bank.scd"))
    sys.exit(1)
rows = []
for p in sorted(glob.glob(os.path.join(raw, "*.wav"))):
    x, sr = sf.read(p)
    name = os.path.basename(p)[:-4]
    bad = "NaN/Inf" if not np.isfinite(x).all() else ""
    pk = np.max(np.abs(x)) if not bad else float("nan")
    X = np.abs(np.fft.rfft(x[: int(sr * 0.2)] if len(x) > sr * 0.2 else x))
    f = np.fft.rfftfreq(min(len(x), int(sr * 0.2)), 1 / sr)
    m = f < 20000
    cen = float((X[m] * f[m]).sum() / max(X[m].sum(), 1e-30))
    rows.append((name, pk, cen, len(x) / sr, bad))
for r in rows:
    print(f"{r[0]:32s} peak {20*np.log10(max(r[1],1e-30)):7.1f} dB  centroid {r[2]:7.0f} Hz  {r[3]:.2f}s {r[4]}")
