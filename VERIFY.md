# Verification

Checked on 2026-11-28 on an Apple M4 MacBook Air (4 performance and 6 efficiency cores, no fan), macOS 26.6,
with SuperCollider 3.14.1, the current release. Every number below comes from a results file of the run named.

## How

- `tools/render_all.py` ran every file in `synths/` through `tools/render.scd`, four at a time, offline (`scsynth -N`).
  No real-time server was booted and nothing played.
- sclang ran with a configuration that loads **no quarks and no extensions** (an `sclang_conf.yaml` with no
  `includePaths` and the user Extensions folder in `excludePaths`, passed with `--lang-config`): sclang reported
  compiling 330 class files, against 388 with the test machine's own quarks and extensions. A fresh install has
  none, so nothing here depends on anything you would have to add. `--lang-config` does not skip the user's
  `startup.scd`, and on the test machine that file points sclang at a patched `scsynth` when the `SC_SCSYNTH` environment
  variable is set. It was unset for every run here, and no log shows the switch, so every run used the stock
  3.14.1 `scsynth`.
- Each WAV was read back and measured: length, peak and RMS (dBFS is decibels relative to full scale, the
  largest sample a file can hold; RMS measures the average power), clipped samples, NaN or infinite samples, the share of
  100 ms windows below -60 dBFS, each channel's peak, and whether the WAV header was finished. A render fails
  if its length is further from `tools/expected-lengths.json` than the tolerance there, if it is under a second,
  if its header is unfinished, on any NaN, infinite or clipped sample, if its peak is under -40 dBFS, if more
  than half its 100 ms windows are below -60 dBFS, if a channel is silent, or on any `ERROR:` line in its log. RMS is
  recorded, not judged.
- `scsynth`'s exit status was recorded. On macOS and Linux `tools/render.scd` runs `scsynth` under a one-line shell
  that turns death by a signal into status 128 + n, because sclang on its own reports a crash as 0
  ([docs/os-lens.md](docs/os-lens.md), section 5). A fake `scsynth` that kills itself with SIGSEGV was used to
  check that the tools report 139 and fail the render.
- The final code was rendered twice: **pass A** with `--order longest` and **pass B** with `--order name`, each after
  an eight-minute idle cool-down. The MP3s in `renders/` are encoded from pass A (variable bit rate, LAME quality 2).

## Pieces in `synths/`

| Piece | Length | Peak dBFS (A / B) | RMS dBFS (A / B) | scsynth exit (A / B) | Clipped | Quiet windows | Render time (A) | Speed (A) |
|---|---:|---|---|---|---:|---:|---:|---:|
| `string-quartet` | 1:18 | -6.8 / -6.1 | -23.3 / -23.5 | 0 / 0 | 0 | 9% | 54.6 s | 1.43× |
| `string-quartet-2` | 0:42 | -8.3 / -8.1 | -28.6 / -28.5 | 0 / 0 | 0 | 8% | 27.7 s | 1.52× |
| `string-quartet-3` | 3:29 | -6.6 / -7.3 | -26.5 / -26.5 | 0 / 0 | 0 | 2% | 98.5 s | 2.12× |
| `organ-passacaglia` | 3:39 | -6.8 / -6.2 | -26.2 / -26.0 | 0 / 0 | 0 | 4% | 58.3 s | 3.75× |
| `country-waltz` | 1:51 | -5.4 / -4.8 | -24.4 / -24.3 | 0 / 0 | 0 | 4% | 77.3 s | 1.44× |
| `coop-symphony` | 2:05 | -4.3 / -4.4 | -24.5 / -24.5 | 0 / 0 | 0 | 5% | 162.2 s | 0.77× |
| `coop-moonlight` | 2:00 (varies) | -7.8 / -7.8 | -27.9 / -27.9 | 0 / 0 | 0 | 15% | 68.4 s | 1.76× |
| `coop-life` | 4:21 | -5.6 / -6.9 | -24.9 / -24.9 | 0 / 0 | 0 | 8% | 214.6 s | 1.22× |
| `waltz-1` | 0:57 | -6.4 / -6.8 | -23.3 / -23.8 | 0 / 0 | 0 | 4% | 42.6 s | 1.33× |
| `double-bass` | 0:55 | -12.3 / -11.5 | -27.7 / -27.1 | 0 / 0 | 0 | 6% | 15.5 s | 3.52× |
| `banjo-roll` | 0:46 | -16.9 / -16.8 | -35.8 / -35.9 | 0 / 0 | 0 | 6% | 4.2 s | 10.84× |
| `slendro-bars` | 1:40 | -20.3 / -21.2 | -41.5 / -41.6 | 0 / 0 | 0 | 12% | 4.3 s | 23.15× |
| `bells-melody` | 0:24 | -22.2 / -21.3 | -41.0 / -40.8 | 0 / 0 | 0 | 24% | 1.1 s | 21.94× |
| `bells` | 0:41 | -19.8 / -19.8 | -44.3 / -44.3 | 0 / 0 | 0 | 46% | 1.0 s | 41.10× |
| `wind-chime` | 0:50 | -25.5 / -25.5 | -46.7 / -46.7 | 0 / 0 | 0 | 22% | 2.7 s | 18.36× |

Every render passed in both passes, and every `scsynth` exited 0. The renders are not seeded (the bow's grain and the
players' small timing variations change each time), except `wind-chime`, which is, and `bells`, which uses no randomness. Between the two passes RMS moved by
at most 0.6 dB and single peaks by at most 1.3 dB. `coop-moonlight` draws new random hops every time
it loads, but its length varies for another reason: its crickets, coqui and surf are spaced at random and outlast the music,
so they set its length (120.3 and 122.2 s here). "Quiet windows" is the share of 100 ms
windows below -60 dBFS; a render fails above 50%. Pieces with pauses and long ring-outs, the bells most of all, sit high.

**Render time** is the whole `sclang` run (start-up, building the score, then `scsynth -N`) while three others ran
beside it. **Speed** is seconds of audio per second of render time: above 1× is faster than real time. Read it as how
heavy each piece is, not as a controlled experiment: the pieces are different workloads, and about a second of each
time is `sclang` starting up. The string engine runs at a block size of 1, so its heavier pieces come close to real
time or below it. Played live with `~quartet`, a piece below 1× could not keep up with the sound card
([docs/os-lens.md](docs/os-lens.md), section 2), but these speeds were measured with three other renders running;
no piece was timed alone, and live play was not tested here.

The libraries load with the engine, in both passes, with no `ERROR:` line in the log: `string-engine`, `mix`, `drum-kit`, `banjo`, `chickens`, `pedal-steel`, `ukulele`.

**Compared with the author's own earlier renders** of the same pieces (made while they were written): lengths are the same except `coop-moonlight` (its night sounds are spaced at random, +0.9 s) and `bells-melody` (-2.5 s: its earlier render predates the last change to the counter-melody's ending), and RMS levels are within 0.6 dB. `coop-symphony` now plays the true banjo where its earlier render had the banjo-synth, at a fader chosen to match the two (see the file); its overall RMS is unchanged (+0.0 dB).

## Film scores (`film-scores/`)

Each score was rendered from the repository with plain `sclang <score>.scd` in its folder, with the same configuration.

| Score | Channels | Length | Exit | Against the film's original render |
|---|---:|---:|---:|---|
| `the-unplanned-upgrade/score.scd` | 8 | 1:01 | 0 | identical samples (largest difference 0.0) |
| `baby-has-admin-rights/score.scd` | 8 | 3:13 | 0 | identical samples |
| `horror-and-comedy-clips/atmospheres.scd`, horror | 6 | 0:15 | 0 | identical samples |
| `horror-and-comedy-clips/atmospheres.scd`, comedy | 6 | 0:14 | 0 | identical samples |

Each score renders in one to two seconds (`baby-has-admin-rights`, the longest, took 1.8 s in a final timing check).

The scores are seeded (`RandSeed` in every noise synth), so a render repeats sample for sample. Like the marble scripts,
these run `scsynth` under the signal-reporting shell, so a crash reads as 139; a fake `scsynth` that kills itself with
SIGSEGV was used to check it, and a forced error exits 1 at once instead of waiting for the watchdog.

## Marble sound bank (`canicas-locas/`)

`sclang src/marble_bank.scd` rendered 276 files and `sclang src/factory_bank.scd` 16, every `scsynth` exiting 0
(these scripts do run `scsynth` under the signal-reporting shell). `tools/finish.py` and `tools/finish_factory.py`
then made the bank: 292 sound files with the same names as the game's original bank, and a `bank.json` of the same structure.
Against that original bank (rendered with SuperCollider 3.13 on Linux), the 180 impacts other than the pile correlate
with the original waveforms at 0.93 to 1.0 (median 0.995) and their RMS levels agree within 0.2 dB; every other file's
RMS agrees within 1.6 dB except the randomly knocked pile hits (within 3.5 dB). In a final timing check
`marble_bank.scd` took 33 s and `factory_bank.scd` 2.6 s.
Before the fix described in [docs/os-lens.md](docs/os-lens.md), section 5, the same scripts crashed `scsynth` at exit
in 229 of the 292 renders, every one whose synth contains `DelayN`. The impacts other than the pile are seeded and repeat exactly;
the rolls, the pile, the cues (grade tones, bubbles, cracks) and the machines use the server's own noise and differ a
little each time. `listen_demo.mp3` is
the bank's original demo; no script for it survives, so it cannot be rebuilt exactly.

## The audition's solo clips (`renders/instruments/`)

The first fifteen clips were rendered with `tools/solo.scd` (only the named parts, in the piece's own room; every `scsynth` exited 0); the last four are cut from the pieces' own renders. Each was then
cut to 13-25 s starting just before the instrument first sounds (the organ at 65 s, where its Great division enters), faded out over 1.5 s, and levelled for listening: about -20 dBFS RMS over the parts where the
instrument sounds, with peaks kept near -1.5 dBFS at most (the ukulele reaches -1.4). So a clip with pauses measures lower over its whole length, and where the peak limit
held the gain (sharp attacks: the ukulele, the drum kit, the timpani, the bells) even the sounding part can
sit under -20 dBFS: the ukulele's, about -24. Loudness is not comparable from clip to clip. Every code excerpt on [audition.html](audition.html)
was checked, by a script, to match its file and lines exactly.

| Clip | From | Parts | Peak dBFS | RMS dBFS |
|---|---|---|---:|---:|
| `violin` | `string-quartet-3` | vn1 | -7.1 | -20.4 |
| `viola` | `string-quartet-3` | va | -7.0 | -20.3 |
| `cello` | `string-quartet-3` | vc | -4.3 | -20.3 |
| `double-bass` | `double-bass` | bass | -6.7 | -20.1 |
| `flute` | `string-quartet` | fl | -5.3 | -20.1 |
| `organ` | `organ-passacaglia` | all five organ parts | -7.1 | -20.2 |
| `pedal-steel` | `coop-moonlight` | steel | -5.6 | -21.0 |
| `ukulele` | `country-waltz` | uke | -1.4 | -24.4 |
| `banjo` | `banjo-roll` | banjo | -2.6 | -20.1 |
| `banjo-synth` | `banjo-roll` | synth | -1.6 | -20.7 |
| `timpani` | `string-quartet` | timpA, timpD | -1.5 | -22.6 |
| `drum-kit` | `country-waltz` | kick, hat, crash, hand | -1.5 | -24.0 |
| `coop-bell` | `coop-life` | bells | -2.4 | -21.1 |
| `chickens` | `country-waltz` | hen, hen2, rooster, rival, lastWord, coos, feathers | -3.2 | -24.6 |
| `night-sounds` | `coop-life` | surf, coqui, crickets | -5.8 | -22.1 |
| `bells` | `bells` | the start of the demo (rendered whole with `~renderBells`) | -1.5 | -26.0 |
| `struck-bars` | `bells-melody` | the whole performance (rendered whole; the last ring is cut short) | -1.6 | -20.0 |
| `gamelan` | `slendro-bars` | the start of the piece (rendered whole) | -1.5 | -20.9 |
| `wind-chime` | `wind-chime` | a breeze (rendered whole with `~renderWind`, seeded) | -2.0 | -20.1 |

## Job order and batch time

`render_all.py --order` was measured in four runs, described in [docs/os-lens.md](docs/os-lens.md), section 7, with every
job's time in [docs/data/spool-runs.csv](docs/data/spool-runs.csv). On a cooled machine the whole batch took 215 s
longest-first and 221 s alphabetically; on a machine already hot from earlier renders it took 312 to 362 s.

## Not verified

- **Live play in the IDE.** Every check here is offline. The live paths share their scores and SynthDefs with the
  renders, but were not run, because that would have meant playing through the test machine's speakers.
- **Windows and Linux.** The code uses only built-in unit generators and portable paths, and the tools look for
  `sclang` in the usual places, but these checks ran on macOS only.
- **Listening.** Measurements say a render is complete and sane, not that it sounds right. The pieces were shaped by
  ear as they were written; these renders were measured, and the instructor auditioned some of them.

## Problems found while preparing this repository

- A temp-file race between sclang processes truncated or crashed most renders when four ran at once, in a run before
  the fix ([docs/os-lens.md](docs/os-lens.md), section 6).
- SuperCollider 3.14.1's shutdown crash, for real, in the marble bank (section 5, and `canicas-locas/`).
- Rounds of independent review, each by reviewers reading the repository cold, found among other things that the
  tools could not see a crashed `scsynth` (fixed with the shell above) and that `render.scd` would render over a non-WAV
  output path, because sclang's `exit` does not stop the code that follows it (fixed). Every finding was fixed or
  answered before publication.
