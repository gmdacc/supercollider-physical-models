# Verification

Checked on 2026-11-28 on an Apple-silicon Mac (macOS), with SuperCollider 3.14.1, the current release.

## How

- Every file in `synths/` was run through `tools/render.scd` by `tools/render_all.py`, four at a time, with an
  sclang configuration that loads **no quarks and no extensions**. That is what a fresh install has, so
  nothing here depends on anything you would have to add.
- No real-time server was booted and nothing played. The renders are offline (`scsynth -N`).
- Each WAV was read back and measured: length, peak and RMS level, clipped samples, NaN or infinite
  samples, the share of 100 ms windows below -60 dBFS, and whether the WAV header was finished.
- The exit status of every `scsynth` process was recorded: 0 is a clean exit, 139 (or -11) a segmentation fault.
  `tools/render.scd` reports it (`SCSYNTH_EXIT n`) and fails the render when it is not 0; `render_all.py` records it.
- The no-quarks configuration was an `sclang_conf.yaml` with no `includePaths`, passed with
  `--lang-config`. A fresh SuperCollider install behaves the same way without one. The fixed build was
  3.14.1 with upstream commit `d183d9c0b` applied; you do not need it.
- The whole set was rendered four times, three of them on the stock 3.14.1 `scsynth`, which is what you will
  download, and once on 3.14.1 built with the upstream plugin-unload fix (see [docs/os-lens.md](docs/os-lens.md), section 5).
- A fourth pass rendered the final code with the repository's own tools and no test wrapper: 22 of 22 files
  passed, every `scsynth` exited 0. The MP3s in `renders/` are encoded from that pass (VBR, about 190 kbps).
- The renders were compared with the author's earlier approved renders of the same pieces. Lengths match,
  and RMS levels are within 0.6 dB. The renders are not seeded, so the bow's grain and the players' small
  timing variations differ a little each time. RMS levels stay within about 0.5 dB between renders, but single
  peaks move by up to about 3 dB (string-quartet-3: -9.0 to -5.7 dBFS over four passes).

## Results: pieces that render offline

| Piece | Length | Peak dBFS (4 passes) | RMS dBFS | scsynth exit (4 passes) | Clipped | Render time | Speed |
|---|---:|---|---:|---|---:|---:|---:|
| `string-quartet` | 1:18 | -6.5 / -7.0 / -6.3 / -6.3 | -23.6 | 0 / 0 / 0 / 0 | 0 | 59.4 s | 1.32× |
| `string-quartet-2` | 0:42 | -7.6 / -8.1 / -8.8 / -8.1 | -28.4 | 0 / 0 / 0 / 0 | 0 | 32.2 s | 1.31× |
| `string-quartet-3` | 3:29 | -7.6 / -5.7 / -6.4 / -9.0 | -26.8 | 0 / 0 / 0 / 0 | 0 | 124.5 s | 1.68× |
| `organ-passacaglia` | 3:39 | -6.6 / -6.2 / -5.7 / -6.6 | -25.9 | 0 / 0 / 0 / 0 | 0 | 88.8 s | 2.46× |
| `country-waltz` | 1:51 | -5.7 / -6.0 / -6.0 / -5.3 | -24.2 | 0 / 0 / 0 / 0 | 0 | 72.2 s | 1.54× |
| `coop-symphony` | 2:05 | -4.6 / -5.0 / -4.7 / -5.7 | -24.2 | 0 / 0 / 0 / 0 | 0 | 216.0 s | 0.58× |
| `coop-moonlight` | 1:57 (varies) | -8.2 / -8.8 / -8.8 / -8.4 | -27.6 | 0 / 0 / 0 / 0 | 0 | 70.7 s | 1.65× |
| `coop-life` | 4:21 | -5.4 / -6.1 / -6.2 / -5.3 | -24.9 | 0 / 0 / 0 / 0 | 0 | 267.4 s | 0.98× |
| `waltz-1` | 0:57 | -6.2 / -7.0 / -6.9 / -7.3 | -23.3 | 0 / 0 / 0 / 0 | 0 | 58.6 s | 0.97× |
| `double-bass` | 0:55 | -11.3 / -10.9 / -10.9 / -11.3 | -27.1 | 0 / 0 / 0 / 0 | 0 | 15.4 s | 3.54× |
| `banjo-roll` | 0:46 | -16.7 / -16.9 / -16.8 / -16.8 | -35.9 | 0 / 0 / 0 / 0 | 0 | 4.1 s | 11.10× |
| `slendro-bars` | 1:40 | -20.5 / -20.8 / -21.4 / -20.6 | -41.5 | 0 / 0 / 0 / 0 | 0 | 5.7 s | 17.46× |
| `bells-melody` | 0:24 | -21.8 / -21.3 / -21.7 / -20.5 | -40.8 | 0 / 0 / 0 / 0 | 0 | 1.5 s | 16.09× |

Every render passed: no clipping, no NaN, no unfinished header, no long silences.

**Render time** (first pass) is the whole `sclang` run (start-up, building the score, then `scsynth -N`), measured while
three other renders ran beside it. **Speed** is seconds of audio per second of render time: above 1× is faster
than real time. Read it as how heavy each piece is, not as a controlled experiment: the pieces are different
workloads, and about a second of each time is `sclang` starting up. The bell and gamelan pieces render about 16
to 18 times faster than they play. The string engine runs at a block size of 1, and the heavier its pieces, the
closer they come to real time: the quartets at 1.3 to 1.7×, waltz no. 1 and A Life in the Coop at about real
time (0.97× and 0.98×), and the full-forces symphony at 0.58×, slower than it plays. Offline that only costs time.
Played live with `~quartet`, a piece below 1× cannot keep up with the sound card
([docs/os-lens.md](docs/os-lens.md), section 2, which also has a controlled block-size experiment). Live play
was not tested here.
`coop-moonlight` draws new random hops every time it loads, so its length differs between renders by design
(116.7, 118.7 and 120.6 s here).

## Results: files that do not render on their own

| File | What it is | Result |
|---|---|---|
| `bells` | played live only | PASS, compiles in all four passes |
| `wind-chime` | played live only | PASS, compiles in all four passes |
| `string-engine` | the engine | PASS, loads with the engine in all four passes |
| `mix` | library | PASS, loads with the engine in all four passes |
| `drum-kit` | library | PASS, loads with the engine in all four passes |
| `banjo` | library | PASS, loads with the engine in all four passes |
| `chickens` | library | PASS, loads with the engine in all four passes |
| `pedal-steel` | library | PASS, loads with the engine in all four passes |
| `ukulele` | library | PASS, loads with the engine in all four passes |

`bells.scd` and `wind-chime.scd` build their SynthDefs when the real-time server boots, so they have no
offline render. Open them in the IDE and run the lines in their "Try it" sections.

## Not verified

- **Live play in the IDE.** Every check above is offline. The live paths (`~quartet.()`, `~melody.()`,
  `~ombak.()`, `~wind.()`, `~ring.()`) share their scores and SynthDefs with the renders, but were not
  run here, because that would have meant playing through the test machine's speakers.
- **Windows and Linux.** The code uses only built-in unit generators and portable paths, and
  `tools/render_all.py` looks for `sclang` in the usual Windows and Linux places, but these checks were run on macOS only.
- **The listening.** Measurements say a render is complete and sane, not that it sounds right. The
  pieces were shaped by ear as they were written; these particular renders were measured, not auditioned.

## A bug found while verifying

The first parallel pass truncated or crashed most renders, while one at a time they were fine. The cause
was a temp-file race between sclang processes, fixed in `synths/string-engine.scd`, `bells-melody.scd` and
`slendro-bars.scd`. It is written up in [docs/os-lens.md](docs/os-lens.md), section 6.
