# Canicas Locas: a marble sound bank

The sounds of *Canicas Locas* ("crazy marbles"), a game in development about a marble factory: every
sound a marble makes (three kinds of marble hitting six surfaces and rolling on five of them), a few
designed cues, and the factory's machines. None of it is recorded. Each sound is computed from contact and vibration
physics in SuperCollider, offline, one file at a time, then levelled and looped in Python for the
game. The game plays the finished WAV files; it never runs SuperCollider.

## Listen first

[listen_demo.mp3](listen_demo.mp3) runs 1:23. The times are approximate.

| From | What | Listen for |
|---|---|---|
| 0:00 | A glass marble hitting steel, glass, wood, rubber, felt and a pile of marbles, each at 0.3, 1 and 3 m/s | A bright click on the hard surfaces, a dull thud on rubber and felt |
| 0:12 | The same with a steel marble | Heavier and louder |
| 0:25 | The same with a plastic marble | Softer and darker than glass |
| 0:37 | A glass marble rolling on four ramps | The swell once per turn of a marble that is not quite round |
| 0:46 | The grade tones, the perfect chime, a crack and a bubble | Designed sounds, not physics |
| 0:54 | The machines: the furnace at three heats, the rollers at three speeds, the line running with the shear cutting twice a second, and a jam grinding to a stop | |

The demo was put together from the finished bank files, placed one after another. The script that
did that was not kept, so it is not here, and a fresh render will not match the demo exactly (see
[Same code, slightly different sound](#same-code-slightly-different-sound)).

## What is here

| Path | What |
|---|---|
| `src/marble_bank.scd` | The model and the render. Every constant is in it, with what is physics and what is assumed. |
| `src/factory_bank.scd` | The machines: the furnace (gas burners, blower), the shear, the rollers, the jam's grind and stop. |
| `tools/finish.py` | Levels, trims, loops and resamples the marble renders to 48 kHz 16-bit mono, and writes `out/bank.json`. |
| `tools/finish_factory.py` | Levels and loops the machines, and adds them to `bank.json` under `machine`. |
| `tools/analyze.py` | Peak, spectral centre of the first 0.2 s (how bright it sounds) and length of every raw render; flags any NaN or infinite sample. |
| `listen_demo.mp3` | The demo above. |

Building it makes three more folders, which are not kept in the repository: `raw/` (the marble
renders, 276 files of 192 kHz float, about 282 MB), `raw_factory/` (the machines, about 84 MB) and `out/` (the
bank itself, about 35 MB).

## The bank

`out/` holds 292 WAV files and `bank.json`, the index the game reads:

- **216 impacts**, keys `<marble>_<surface>_impact`. Marbles: `glass`, `steel`, `plastic` (acrylic).
  Surfaces: `glass`, `steel`, `wood`, `rubber`, `felt`, and `pile`, a marble landing in a bin of
  glass marbles. Each key has 3 speed layers (0.3, 1 and 3 m/s) of 4 variants. On a ramp the four
  variants are four strike points. The pile has no ramp: its four variants are rendered with the same
  settings and differ only in when and how loudly the neighbouring marbles knock, which `scsynth` picks
  at random (`Rand`) on every render.
- **45 rolling loops**, keys `<marble>_<surface>_roll` (no `pile`): 15 keys, each with 3 seamless loops at
  0.15, 0.5 and 1.5 m/s.
- **15 cues.** The game grades each marble by how close it is to 16 mm across: `grade_tone_1..5`
  play for a miss of 1.0, 0.75, 0.5, 0.25 and 0 mm, rising in pitch. `grade_perfect` (the same D6 as
  `grade_tone_5`, but beating against a slightly detuned copy) and `grade_perfect_fifth` (the A6 a just fifth
  above it, beating the same way) are for a perfect marble; when
  the game plays them is up to its design, which is not in this repository. Also `crack_1..4` and `bubble_1..4`.
- **16 machine sounds**, in the table under [Machines](#machines).

## The physics, and what is only a choice

Real, from textbook contact and plate theory:

- **Hertz contact.** Both materials set how long the marble touches the surface:

  ```
  1/E* = (1 - nu1^2)/E1 + (1 - nu2^2)/E2        contact time T = 2.87 (m^2 / (R E*^2 v))^(1/5)
  ```

  For a 16 mm glass marble at 1 m/s that is about 50 µs on steel (a bright click), 0.2 ms on wood,
  1.7 ms on rubber and 3.6 ms on felt (a thud). A longer touch cannot shake the high frequencies,
  so soft pairs sound dark. Contact time grows with the marble's size, so small marbles are brighter.
- **Plate modes.** The ramp is a simply supported plate, 0.60 x 0.15 m. It rings at its own
  frequencies, `f_mn = (pi/2) sqrt(D/(rho h)) ((m/Lx)^2 + (n/Ly)^2)`, each mode dying at a rate set
  by the material's internal loss. Steel and glass ring for a second, wood knocks, and rubber and
  felt linings kill the ring.
- **Strike point.** Where the marble lands decides which modes it excites. That is what makes the
  four variants in each layer differ, on every surface but the pile.
- **Rolling.** Roughness under the contact drives the same modes, and the sound swells once per turn
  of a marble that is not quite round: 20 Hz at 1 m/s for a 16 mm marble (`v / (pi d)`).

Assumed, not measured: the ramp's size and thickness; the loss factors; the contact stiffness of
wood across the grain, of rubber and of felt; rubber and felt as linings over steel and wood; the
radiation curve; the click's level; the roughness; the pile's level. Below 18 kHz the steel
plate (bare, or under rubber) has 328 modes and the glass plate 116; the wood plate (bare, or under felt) has
38 and keeps them all. The model keeps at most 48. Where there are more, it keeps the lowest 12 exactly, then splits the range above them, up
to 18 kHz, into 36 bands of equal width in log frequency. From each band that holds any modes it picks
one (from `sclang`'s seeded generator) to stand in for the rest, its level raised by the square root
of how many it stands for, at most 3 times. (Each picked mode's shape at the strike point is also floored at
0.3, so no stand-in is silenced by landing near a node, a line on the plate that does not move in that mode: an assumption, not physics.) A band with no mode gives nothing, and silent modes fill
the 48 places that are left.

Designed, not physics: the grade tones (a glass shell's partials, tuned in just intonation on D,
with a 6 Hz beat on the perfect chime), the crack and the bubble, the level compression below, and
the game's pitch shift by marble size. A marble's size barely changes the ramp's ring; the shift just
makes size audible. The marble's own ring is ultrasonic (about 180 kHz for 16 mm glass), so it is
not in the bank.

## Machines

| Key | Files | Use in the game |
|---|---|---|
| `furnace` | `furnace_heat1..3`, 18 s loops | Burner flow 0.75, 1.0 and 1.3: crossfade by furnace temperature, with a pitch_scale of 0.95 to 1.05 on top |
| `rollers` | `rollers_v1..3`, 7 s loops | Roller speed 0.5, 1.0 and 1.6: crossfade by speed |
| `shear` | `shear_1..8` | One per cut, chosen at random so repeats vary; every cut sounds, so a mistimed shear is heard |
| `jam_grind`, `jam_stop` | A 5 s loop and a 2.6 s one-shot | Grind while jammed, then the stop when the line halts |

Real, in simple form: the burner roar as turbulent combustion noise (louder and a little higher
with more gas); motors humming at 120 Hz, twice the 60 Hz mains frequency of Mexico, where the
factory is; the blower's blade-pass tone; the shear blades as free-free steel bars, which ring at
1 : 2.756 : 5.404 : 8.933; stick-slip friction in the grind. Assumed: every frequency and rate
(the burner's peak, a 1750 rpm blower with 8 blades, the 880 Hz bar, the 110 Hz cam) and the mix.

## Levels

The physics spans about 90 dB between the loudest and quietest pairs (steel on steel or glass, and a plastic
marble landing in the pile), more than a game can
use. `finish.py` keeps 40 % of each dB gap between pairs and between speed layers, and puts the
loudest hit at -3 dBFS. A pair whose 1 m/s hit would then peak under -32 dBFS is lifted to that floor,
all its layers and its rolls by the same amount. That catches felt and the pile, for all three
marbles; rubber stays above the floor (its 1 m/s hits peak at -26.1 to -22.8 dBFS) and is not lifted. These
levels are measured on the 192 kHz renders, averaged over a layer's four variants, before the bank is
resampled to 48 kHz. In the finished bank single felt hits at 1 m/s peak anywhere from -37.9 to -24.9 dBFS, and the
pile, whose clicks lose their highest content in the resample, sits under the floor: -34.8 dBFS for glass and
steel, -32.7 for plastic. Rolling has one anchor: glass rolling on steel at 0.5 m/s is set to
an RMS level 24 dB under the peak of glass hitting steel at 1 m/s (-36.1 against -12.1 dBFS, again before resampling). Every
other roll keeps 40 % of its dB gap from that one, plus its pair's lift, so the softer pairs roll much
further under their own hits: glass rolling on felt at 0.5 m/s is at -66.3 dBFS RMS, against -32.0
dBFS for glass hitting felt at 1 m/s. The layers themselves keep 40 % of their measured
gaps, so how far apart two speed layers sit depends on the pair. Between the rendered speeds, the game
sets the volume itself from the real impact speed v, as v^0.48: Hertz contact makes the force grow as
v^1.2, and 0.48 is that times the same 0.4.

## Build it yourself

You need **SuperCollider 3.14.1** (<https://supercollider.github.io/downloads>; nothing else, no
quarks or plugins) and **Python 3.9 or newer** with numpy, scipy and soundfile. The simplest way to get
those is [uv](https://docs.astral.sh/uv/), which fetches them the first time and reuses them after; the lines below use it. uv itself
is one install (on macOS with [Homebrew](https://brew.sh), `brew install uv`; otherwise the installer on uv's
site). If your Python already has the three packages, `python3 tools/finish.py raw out`
does the same as the uv line. (Installing them with `python3 -m pip install numpy scipy soundfile` fails
on Homebrew's and Debian's Python with "externally-managed-environment".) Each tool checks its Python and
its packages before it starts; if one is missing, it prints the uv line to use and exits with status 2.
Only macOS was tested. The original bank was rendered with SuperCollider 3.13 on Linux.

From the `canicas-locas` folder, in a terminal. On macOS, first put `sclang` on your PATH for this terminal:

```bash
export PATH="/Applications/SuperCollider.app/Contents/MacOS:$PATH"
```

Then:

```bash
sclang src/marble_bank.scd
uv run --with numpy --with scipy --with soundfile python tools/finish.py raw out
sclang src/factory_bank.scd
uv run --with numpy --with scipy --with soundfile python tools/finish_factory.py raw_factory out
```

1. `marble_bank.scd` renders 276 sound files, and a `manifest.txt`, into `raw/`. It took about 35 s on an Apple M4.
2. `finish.py` makes the bank in `out/` and writes `out/bank.json`.
3. `factory_bank.scd` renders the 16 machine files, and a `manifest.txt`, into `raw_factory/`, in about 3 s.
4. `finish_factory.py` levels the machines and adds them to `bank.json`. Run it after `finish.py`, and again
   whenever you rerun `finish.py`, which writes `bank.json` afresh, without the machines.

On macOS `sclang` is at `/Applications/SuperCollider.app/Contents/MacOS/sclang`. On Windows type
`py` for `python3`, and in PowerShell run `& "C:\Program Files\SuperCollider-3.14.1\sclang.exe" src\marble_bank.scd`
(not tested); the uv lines are the same in PowerShell.

`uv run --with numpy --with soundfile python tools/analyze.py raw` prints the peak, spectral centre and length
of every raw render. The raw files keep the physics' own scale, so peaks far above 0 dB are expected
there; `finish.py` levels them.

Run the `.scd` files from a terminal, not the IDE: they quit `sclang` when they finish. Nothing plays
and no sound card is used. Each script prints `RENDERING` when it starts (after `sclang`'s own start-up lines), prints nothing more while it
works (under a minute for the marble bank on an Apple M4), then prints `DONE` (and `sclang`'s own `cleaning up OSC`) and exits with status 0, or exits with 1
after printing `SCSYNTH_EXIT n` (a render failed; 139 is a crash), `TIMEOUT` or `ERROR`. The watchdog
allows 600 s; on a slow computer, set the environment variable `SC_RENDER_TIMEOUT` to more seconds, as
`SC_RENDER_TIMEOUT=1200 sclang src/marble_bank.scd` in bash, or with `$env:SC_RENDER_TIMEOUT = "1200"` in
PowerShell before you run sclang. If sclang shows only the Welcome banner and nothing else, the file did
not parse: press Ctrl-C and look for the syntax error.

## Same code, slightly different sound

Run the build twice and compare the samples. The 180 impacts that are not `pile` come out sample for
sample the same, because the random choices that shape them (the strike points and, on glass, steel and rubber, which
plate modes stand in for their neighbours) are made in `sclang` from a fixed seed (`thisThread.randSeed`). Everything with noise in it
differs a little on every run: the rolls, the pile, the grade tones and bubbles (a short noise burst
strikes the bell), the cracks and the machines. The noise comes from unit generators such as
`WhiteNoise`, `Dust` and `Rand` running inside `scsynth`, whose random generator is not seeded. (The
`thisThread.randSeed` before each crack seeds `sclang`, not `scsynth`, so it changes nothing.) Compare
samples, not the files' hashes: each raw render is a float WAV with a `PEAK` chunk that records the time
it was written, so even identical samples make a slightly different file. (The 16-bit files in `out/`
have no `PEAK` chunk.) The
levels still agree: on 2026-11-28 a fresh build matched the original bank's file names and the
structure of its `bank.json`, RMS levels agreed within about 2 dB (the pile hits, whose knocks fall at random, within
4 dB), and the 180 impacts matched the original's waveforms
closely (correlation 0.93 to 1.0) though not exactly, having been rendered on a different SuperCollider
version and operating system. To make
the noise repeatable, look up the `RandSeed` unit generator.

## For the operating systems class

- **One process per sound.** Each of the 292 files is its own `scsynth` process in non-real-time
  mode: `sclang` writes a binary score, starts `scsynth`, and its Routine waits (`cond.hang`) until
  the child exits, then starts the next. It is a sequential job queue.
- **A name race, avoided.** Each score file is named with the process id. Left to itself,
  `Score.recordNRT` names it `temp_oscscore<n>`, the same name in every `sclang` process, and renders
  run side by side would overwrite each other's scores. See section 6 of [os-lens.md](../docs/os-lens.md).
- **A crash at exit, found here.** As first written, each score left its synth running at the end.
  On stock 3.14.1, which unloads its plugins before it frees the synths still using them, 229 of the
  292 renders crashed as `scsynth` shut down: 228 with a segmentation fault (status 139) and one with
  a bus error (138). They are exactly the synths that hold a `DelayN`, a unit generator whose
  destructor lives in a plugin. The audio was already complete on disk, and nothing noticed: the
  scripts did not check the exit status, and `sclang`'s callback sees only `WEXITSTATUS`, which is 0
  for a process killed by a signal. The fix frees every synth at the end of each score, which
  silences only the last 64-sample block (a third of a millisecond); every earlier sample is unchanged.
  The scripts now also run `scsynth` under a one-line shell that turns a crash into an ordinary exit
  status (139), so a crash is reported instead of passing silently. See section 5 of
  [os-lens.md](../docs/os-lens.md).
- **Try it.** From the `canicas-locas` folder, copy the script (`cp src/marble_bank.scd src/crash.scd`),
  delete the line `[dur, ['/g_freeAll', 0]],` from `src/crash.scd`, and run `sclang src/crash.scd` with
  SuperCollider 3.14.1. On macOS the first render crashes at exit. The shell that runs `scsynth` reports it
  first, with a line like `.../scsynth: line 1: 68852 Segmentation fault: 11  "$0" "$@"`. The line starts
  with `scsynth`'s path because `sh -c` takes the first word after its script as its own name (`$0`), and
  here that word is `scsynth`. "line 1" is the line of `sh`'s one-line script, 68852 is the id of the process
  that crashed, then come the signal's description and number and the command that crashed. Then the script prints `SCSYNTH_EXIT 139` and stops with exit
  status 1. Afterwards delete `src/crash.scd` and run `sclang src/marble_bank.scd` again. The crashed run
  rewrote `raw/glass_felt_impact_v1_1.wav`, the first sound it renders (its audio is complete: the crash
  comes after the file is closed), but it left `raw/manifest.txt` empty.
- **One way out.** `sclang`'s `exit` does not stop the code that called it, so a later `exit` could
  replace the status of an earlier one. Each script sends every exit through one function that keeps
  only the first, and a watchdog makes sure it always ends.
- **The game's player** (not in this repository) shares a fixed pool of 12 voices (24 on desktop)
  among all the hits. When every voice is busy, a new hit takes the quietest voice if it is louder than
  that voice, and is dropped otherwise; two hits on the same key within 30 ms merge into one louder
  hit. It is a resource allocator with an eviction policy, like page replacement. Its draft has never
  been run inside the game, so it is described here instead of included.

## Words used here

- **dBFS**: decibels relative to full scale, the largest sample a file can hold (0 dBFS). The raw renders keep the
  physics' own scale, so their peaks can be far above 0.
- **RMS**: root mean square, the square root of the average of the squared samples: a level that follows how
  loud a sound is better than its peak does.
- **mode**: one frequency at which a plate or a marble vibrates by itself, with its own shape and decay. A
  struck plate rings as a sum of its modes.
- **Hertz contact**: Heinrich Hertz's model of two curved elastic bodies pressing together. The harder and
  lighter they are, the shorter the contact, and the shorter the contact, the brighter the click.
- **unit generator** (UGen): SuperCollider's building block, an oscillator, filter, delay or noise source
  that the server runs on every block of samples.
- **non-real-time**: `scsynth` computing a score into a file as fast as it can, with no sound card and no
  deadline ([os-lens.md](../docs/os-lens.md), section 3).
- **spectral centre**: the balance point of a sound's spectrum, in Hz; the higher it is, the brighter the
  sound.
- **pitch_scale**: the game engine's (Godot's) playback-speed setting: 1.05 plays a sound 5 % faster, and so
  a little higher.

## Notes

- The sound keys and the list of materials come from the game's design, which is not in this
  repository. The design has not named a key for marble on marble yet; `pile` is a proposal.
- As elsewhere in this repository, the comments quote Professor MacDonald's directions ("Greg: ...").
  Each file's History lists what changed for this repository on 2026-11-28.
- When the watchdog fires it stops the `scsynth` it started (on macOS and Linux; on Windows end a leftover
  `scsynth` in Task Manager). A render stopped that way can leave one score file, `canicas_marble_<pid>_<n>.osc` or
  `canicas_factory_<pid>_<n>.osc`, in `sclang`'s temp folder (`Platform.defaultTempDir` tells you where).
  You can delete it.
