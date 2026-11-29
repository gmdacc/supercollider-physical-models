"""Turn the raw 192 kHz renders into the game's bank: level, trim, loop, resample, write bank.json.

python3 tools/finish.py raw out

Run it from the canicas-locas folder; on Windows type py for python3. It needs Python 3.9 or newer with
numpy, scipy and soundfile. With uv, which fetches them for this run, nothing else needs installing:
uv run --with numpy --with scipy --with soundfile python tools/finish.py raw out
Exit status: 0 done; 1 raw does not hold all 276 renders, or one is not a 192 kHz render with finite samples
(run sclang src/marble_bank.scd first); 2 a setup problem
(the Python version, a missing package, or the wrong arguments), with the uv line to use.

Levels. The renders keep the physics' own loudness, which spans about 90 dB (between the loudest
pairs, steel on steel or glass, and the quietest, a plastic marble landing in the pile). A game cannot use that range, so the dB gap between material pairs, and
between speed layers, is cut to 40 %: louder pairs stay louder, quiet ones stay quiet but audible. The
game adds continuous volume from the real impact speed on top (see README).

History
  2026-11-24  Created for Canicas Locas.
  2026-11-28  Requirements note added for the student repository (Claude, for Greg); the code is unchanged.
  2026-11-28  After a review: it checks the Python version and its imports before anything else, and
              prints the uv line and exits 2 if one is missing; it prints its usage and exits 2 without
              two arguments; and it says so and exits 1 if raw holds no renders. The levelling is unchanged.
  2026-11-28  After an eighth review: it exits 1 unless raw holds all 276 renders, so a partial raw (a
              failed run, or the crash exercise in README.md) gets a message instead of a KeyError.
  2026-11-28  A render that is not 192 kHz or holds NaN or Inf is reported and exits 1 (it was an assert,
              which gave a traceback, or nothing at all under python -O).
"""
import sys, os, glob, json, re

UV = "uv run --with numpy --with scipy --with soundfile python tools/finish.py raw out"
if sys.version_info < (3, 9):
    print("finish.py needs Python 3.9 or newer. With uv, from the canicas-locas folder:")
    print("    " + UV.replace("uv run ", "uv run --python 3.12 ", 1))
    sys.exit(2)
try:
    import numpy as np
    import soundfile as sf
    from scipy.signal import resample_poly
except (ImportError, OSError) as error:
    print(f"finish.py needs numpy, scipy and soundfile, and could not load them ({error}).")
    print("With uv, which fetches them for this run, from the canicas-locas folder:")
    print("    " + UV)
    sys.exit(2)
if len(sys.argv) != 3:
    print("usage: python3 tools/finish.py raw out   (from the canicas-locas folder; on Windows, py for python3)")
    sys.exit(2)

RAW, OUT = sys.argv[1], sys.argv[2]
RENDERS = 276             # what src/marble_bank.scd writes: 216 impacts, 45 rolls, 15 cues
found = len(glob.glob(os.path.join(RAW, "*.wav")))
if found != RENDERS:
    print(f"{RAW} holds {found} .wav renders, not the {RENDERS} that src/marble_bank.scd makes: "
          "render them all first with  sclang src/marble_bank.scd")
    sys.exit(1)
SR_IN, SR_OUT = 192000, 48000
COMPRESS = 0.4            # keep 40 % of each physical dB gap
TOP_DB = -3.0             # loudest impact peak after levelling
FLOOR_DB = -32.0          # no pair's 1 m/s impact peaks lower than this, so felt is muffled, not missing
ROLL_BELOW_IMPACT = 24.0  # glass_steel roll RMS, dB under the glass_steel 1 m/s impact peak (assumed)
SPEEDS = [0.3, 1.0, 3.0]
ROLL_SPEEDS = [0.15, 0.5, 1.5]
CUE_PEAK = {"grade_tone": -9.0, "grade_perfect": -7.0, "grade_perfect_fifth": -13.0, "crack": -6.0, "bubble": -9.0}

db = lambda x: 20 * np.log10(max(x, 1e-30))
peak = lambda x: np.max(np.abs(x))
rms = lambda x: np.sqrt(np.mean(x ** 2))

def load(name):
    x, sr = sf.read(os.path.join(RAW, name + ".wav"))
    if sr != SR_IN or not np.isfinite(x).all():   # an explicit check: an assert vanishes under python -O
        print(f"{name}.wav is not a 192 kHz render with finite samples: render it again with  sclang src/marble_bank.scd")
        sys.exit(1)
    return x

def trim_tail(x, floor_db=-60.0, fade_s=0.02):
    """Cut where the sound stays below floor_db of its peak, then fade the last 20 ms."""
    env = np.abs(x)
    thr = peak(x) * 10 ** (floor_db / 20)
    above = np.nonzero(env > thr)[0]
    end = min(len(x), (above[-1] if len(above) else len(x)) + int(0.01 * SR_IN))
    x = x[:end].copy()
    n = min(int(fade_s * SR_IN), len(x))
    x[-n:] *= np.linspace(1, 0, n) ** 2
    return x

def make_loop(x, head_s=0.25, body_s=4.0, xfade_s=0.5):
    """A seamless loop: the tail is cross-faded (equal power, noise-like signal) into the head."""
    a, n, k = int(head_s * SR_IN), int(body_s * SR_IN), int(xfade_s * SR_IN)
    seg = x[a:a + n]
    t = np.linspace(0, np.pi / 2, k)
    out = seg[: n - k].copy()
    out[:k] = seg[:k] * np.sin(t) + seg[n - k:] * np.cos(t)
    return out

def write(name, x, loop=False):
    if loop:   # resample three copies and keep the middle, so the filter sees the wrap and the seam stays clean
        y = resample_poly(np.tile(x, 3), 1, SR_IN // SR_OUT)
        y = y[len(y) // 3: 2 * len(y) // 3]
    else:
        y = resample_poly(x, 1, SR_IN // SR_OUT)
    path = os.path.join(OUT, name + ".wav")
    sf.write(path, y, SR_OUT, subtype="PCM_16")
    return os.path.basename(path), len(y) / SR_OUT, db(peak(y))

os.makedirs(OUT, exist_ok=True)
names = [os.path.basename(p)[:-4] for p in glob.glob(os.path.join(RAW, "*.wav"))]
impacts = sorted(n for n in names if "_impact_" in n)
rolls = sorted(n for n in names if "_roll_" in n)
cues = sorted(n for n in names if n not in impacts and n not in rolls)
pairs = sorted({re.sub(r"_impact_.*", "", n) for n in impacts})
roll_pairs = sorted({re.sub(r"_roll_.*", "", n) for n in rolls})

# physical levels: per pair and speed layer, the mean peak (dB) of its variants
audio = {n: load(n) for n in impacts + rolls + cues}
lay = {}
for p in pairs:
    for vi in (1, 2, 3):
        vs = [n for n in impacts if n.startswith(f"{p}_impact_v{vi}_")]
        lay[(p, vi)] = np.mean([db(peak(audio[n])) for n in vs])
ref = max(lay[(p, 2)] for p in pairs)
gain = {}
for n in impacts:
    p, vi = re.match(r"(.*)_impact_v(\d)_\d", n).groups()
    vi = int(vi)
    target = ref + COMPRESS * (lay[(p, 2)] - ref) + COMPRESS * (lay[(p, vi)] - lay[(p, 2)])
    gain[n] = target - lay[(p, vi)]
# shift all impacts so the loudest single file peaks at TOP_DB
top = max(db(peak(audio[n])) + gain[n] for n in impacts)
for n in impacts:
    gain[n] += TOP_DB - top
lift = {p: max(0.0, FLOOR_DB - (lay[(p, 2)] + gain[f"{p}_impact_v2_1"])) for p in pairs}
for n in impacts:
    gain[n] += lift[re.sub(r"_impact_.*", "", n)]

# rolls: compress around glass_steel the same way, anchor glass_steel_roll_v2 under the impact
rl = {(p, vi): db(rms(audio[f"{p}_roll_v{vi}"])) for p in roll_pairs for vi in (1, 2, 3)}
rref = rl[("glass_steel", 2)]
anchor = lay[("glass_steel", 2)] + gain["glass_steel_impact_v2_1"] - ROLL_BELOW_IMPACT
for p in roll_pairs:
    for vi in (1, 2, 3):
        target = anchor + COMPRESS * (rl[(p, 2)] - rref) + COMPRESS * (rl[(p, vi)] - rl[(p, 2)])
        gain[f"{p}_roll_v{vi}"] = target - rl[(p, vi)] + lift.get(p, 0.0)

bank = {"_about": "Canicas Locas marble sound bank. Keys follow the game's naming scheme: <marble>_<surface>_<event>. "
                  "Rendered by src/marble_bank.scd; levelled by tools/finish.py.",
        "sample_rate": SR_OUT, "rendered_diameter_mm": 16.0, "impact": {}, "roll": {}, "cue": {}}
report = []
for p in pairs:
    layers = []
    for vi, v in enumerate(SPEEDS, 1):
        files = []
        for n in sorted(x for x in impacts if x.startswith(f"{p}_impact_v{vi}_")):
            x = trim_tail(audio[n] * 10 ** (gain[n] / 20))
            f, dur, pk = write(n, x)
            files.append(f)
            report.append((n, dur, pk))
        layers.append({"speed_mps": v, "files": files})
    bank["impact"][f"{p}_impact"] = layers
for p in roll_pairs:
    layers = []
    for vi, v in enumerate(ROLL_SPEEDS, 1):
        n = f"{p}_roll_v{vi}"
        x = make_loop(audio[n] * 10 ** (gain[n] / 20))
        f, dur, pk = write(n, x, loop=True)
        layers.append({"speed_mps": v, "file": f, "loop": True})
        report.append((n, dur, pk))
    bank["roll"][f"{p}_roll"] = layers
for n in cues:
    fam = re.sub(r"_\d+$", "", n)
    x = audio[n] * 10 ** ((CUE_PEAK[fam] - db(peak(audio[n]))) / 20)
    x = trim_tail(x, -55.0)
    f, dur, pk = write(n, x)
    bank["cue"].setdefault(fam, []).append(f)
    report.append((n, dur, pk))
bank["cue"]["_grade_tone_order"] = "grade_tone_1..5 for |d - 16.0 mm| = 1.0, 0.75, 0.5, 0.25, 0 (pitch rises as d nears 16)"

with open(os.path.join(OUT, "bank.json"), "w") as fh:
    json.dump(bank, fh, indent=1)
clipped = [r for r in report if r[2] > -0.5]
total = sum(r[1] for r in report)
size = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
print(f"{len(report)} files, {total:.1f} s of audio, {size/1e6:.1f} MB as 16-bit WAV; clipped: {len(clipped)}")
print("pair levels at 1 m/s (dB peak after levelling):")
for p in pairs:
    print(f"  {p:16s} {lay[(p, 2)] + gain[p + '_impact_v2_1']:6.1f}   v1 {lay[(p,1)] + gain[p + '_impact_v1_1']:6.1f}   v3 {lay[(p,3)] + gain[p + '_impact_v3_1']:6.1f}")
print("roll RMS at 0.5 m/s:")
for p in roll_pairs:
    print(f"  {p:16s} {rl[(p, 2)] + gain[p + '_roll_v2']:6.1f}")
