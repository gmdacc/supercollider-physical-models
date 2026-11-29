"""Level, loop and convert the machine renders, and add them to bank.json under "machine".

python3 tools/finish_factory.py raw_factory out

Run it after tools/finish.py, which writes out/bank.json; this adds the machines to it.
Needs Python 3.9 or newer with numpy, scipy and soundfile (python3 -m pip install numpy scipy soundfile),
or, with uv: uv run --with numpy --with scipy --with soundfile python tools/finish_factory.py raw_factory out

History
  2026-11-24  Created for Canicas Locas.
  2026-11-28  Requirements note added for the student repository (Claude, for Greg); the code is unchanged.
"""
import sys, os, json, numpy as np, soundfile as sf
from scipy.signal import resample_poly

RAW, OUT = sys.argv[1], sys.argv[2]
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

machine = {}
for name, kind, target, head, body, xf in PLAN:
    x, sr = sf.read(os.path.join(RAW, name + ".wav"))
    assert sr == SR_IN and np.isfinite(x).all(), name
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
