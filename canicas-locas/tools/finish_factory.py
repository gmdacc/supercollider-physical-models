"""Level, loop and convert the machine renders, and add them to bank.json under "machine".

python3 tools/finish_factory.py raw_factory out

Run it after tools/finish.py, which writes out/bank.json; this adds the machines to it.
Run it from the canicas-locas folder; on Windows type py for python3. It needs Python 3.9 or newer
with numpy, scipy and soundfile. With uv, which fetches them for this run, nothing else needs installing:
uv run --with numpy --with scipy --with soundfile python tools/finish_factory.py raw_factory out
Exit status: 0 done; 1 out/bank.json or a machine render is missing, or a render is not 192 kHz with finite
samples (it says which step to run first);
2 a setup problem (the Python version, a missing package, or the wrong arguments), with the uv line to use.

History
  2026-11-24  Created for Canicas Locas.
  2026-11-28  Requirements note added for the student repository (Claude, for Greg); the code is unchanged.
  2026-11-28  After a review: it checks the Python version and its imports before anything else, and
              prints the uv line and exits 2 if one is missing; it prints its usage and exits 2 without
              two arguments; and before it writes anything it checks that bank.json and all 16 machine
              renders are there, and says which step to run first if not (exit 1). The levelling is unchanged.
  2026-11-28  After a ninth review: a render that is not 192 kHz or holds NaN or Inf is reported and exits
              1 instead of failing an assert, and the missing-bank message gives the uv line.
"""
import sys, os, json

UV = "uv run --with numpy --with scipy --with soundfile python tools/finish_factory.py raw_factory out"
if sys.version_info < (3, 9):
    print("finish_factory.py needs Python 3.9 or newer. With uv, from the canicas-locas folder:")
    print("    " + UV.replace("uv run ", "uv run --python 3.12 ", 1))
    sys.exit(2)
try:
    import numpy as np
    import soundfile as sf
    from scipy.signal import resample_poly
except (ImportError, OSError) as error:
    print(f"finish_factory.py needs numpy, scipy and soundfile, and could not load them ({error}).")
    print("With uv, which fetches them for this run, from the canicas-locas folder:")
    print("    " + UV)
    sys.exit(2)
if len(sys.argv) != 3:
    print("usage: python3 tools/finish_factory.py raw_factory out   (from the canicas-locas folder; on Windows, py for python3)")
    sys.exit(2)

RAW, OUT = sys.argv[1], sys.argv[2]
if not os.path.isfile(os.path.join(OUT, "bank.json")):
    print(f"{os.path.join(OUT, 'bank.json')} is missing. This adds the machines to the bank that tools/finish.py")
    print("writes, so run that first:  uv run --with numpy --with scipy --with soundfile python tools/finish.py raw out")
    sys.exit(1)
SR_IN, SR_OUT = 192000, 48000
# (name, kind, target dB, loop head s, loop body s, crossfade s). Loops by RMS, one-shots by peak.
# Assumed mix: the furnace sits under the marble hits, the rollers under the furnace.
PLAN = [
    ("furnace_heat1", "loop", -27, 1.0, 20.0, 2.0),
    ("furnace_heat2", "loop", -24, 1.0, 20.0, 2.0),
    ("furnace_heat3", "loop", -21, 1.0, 20.0, 2.0),
    ("rollers_v1", "loop", -32, 0.5, 8.0, 1.0),
    ("rollers_v2", "loop", -29, 0.5, 8.0, 1.0),
    ("rollers_v3", "loop", -26, 0.5, 8.0, 1.0),
    ("jam_grind", "loop", -24, 0.25, 6.0, 1.0),
    ("jam_stop", "shot", -8, 0, 0, 0),
] + [(f"shear_{i}", "shot", -7, 0, 0, 0) for i in range(1, 9)]

db = lambda x: 20 * np.log10(max(x, 1e-30))

def loop(x, head, body, xf):
    a, n, k = int(head * SR_IN), int(body * SR_IN), int(xf * SR_IN)
    seg = x[a:a + n]
    t = np.linspace(0, np.pi / 2, k)
    out = seg[: n - k].copy()
    out[:k] = seg[:k] * np.sin(t) + seg[n - k:] * np.cos(t)
    y = resample_poly(np.tile(out, 3), 1, SR_IN // SR_OUT)
    return y[len(y) // 3: 2 * len(y) // 3]

missing = [p[0] for p in PLAN if not os.path.isfile(os.path.join(RAW, p[0] + ".wav"))]
if missing:
    print(f"{len(missing)} machine renders missing from {RAW} ({', '.join(missing)}): render them first with  sclang src/factory_bank.scd")
    sys.exit(1)

machine = {}
for name, kind, target, head, body, xf in PLAN:
    x, sr = sf.read(os.path.join(RAW, name + ".wav"))
    if sr != SR_IN or not np.isfinite(x).all():   # an explicit check: an assert vanishes under python -O
        print(f"{name}.wav is not a 192 kHz render with finite samples: render it again with  sclang src/factory_bank.scd")
        sys.exit(1)
    if kind == "loop":
        y = loop(x, head, body, xf)
        y *= 10 ** ((target - db(np.sqrt(np.mean(y ** 2)))) / 20)
    else:
        y = resample_poly(x, 1, SR_IN // SR_OUT)
        y *= 10 ** ((target - db(np.max(np.abs(y)))) / 20)
        n = int(0.02 * SR_OUT)
        y[-n:] *= np.linspace(1, 0, n) ** 2
    pk = db(np.max(np.abs(y)))
    if pk > -1.0:
        y *= 10 ** ((-1.0 - pk) / 20)
    sf.write(os.path.join(OUT, name + ".wav"), y, SR_OUT, subtype="PCM_16")
    group = next(g for g in ("furnace", "rollers", "shear", "jam_grind", "jam_stop") if name.startswith(g))
    machine.setdefault(group, []).append({"file": name + ".wav", "loop": kind == "loop"})
    seam = abs(y[0] - y[-1]) / max(np.sqrt(np.mean(np.diff(y) ** 2)), 1e-12) if kind == "loop" else 0
    print(f"{name:15s} {len(y)/SR_OUT:5.1f}s  peak {pk:6.1f} dB  rms {db(np.sqrt(np.mean(y**2))):6.1f} dB  seam {seam:4.1f}")

bp = os.path.join(OUT, "bank.json")
bank = json.load(open(bp))
bank["machine"] = machine
bank["machine"]["_about"] = ("furnace: heat1..3 for burner flow 0.75, 1.0, 1.3 (crossfade by furnace T); "
                             "rollers: v1..3 for roller speed 0.5, 1.0, 1.6 (crossfade by speed); "
                             "shear: one per cut, random; jam_grind loops while jammed, then jam_stop")
json.dump(bank, open(bp, "w"), indent=1)
print("bank.json machine groups:", sorted(k for k in machine if not k.startswith("_")))
