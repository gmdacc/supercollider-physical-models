# Physically modelled music in SuperCollider

String quartets, a church organ, a banjo, bells, a gamelan, a wind chime and a coop full of
chickens. Almost all of it is made from simulated physics in [SuperCollider](https://supercollider.github.io),
not from recordings. A bowed string here is friction on a waveguide, a bell is a sum of its partials, and the organ's pipes are air jets driving bores.

This repository collects the SuperCollider work from Professor MacDonald's Fall 2026 sound projects,
cleaned up so you can **listen first, then read the code, then render it yourself**.

**Start with [audition.html](audition.html)**: download or clone the repository, keep the folders together,
and open `audition.html` in Chrome: drag it onto a Chrome window, or right-click it and choose Open With > Google Chrome
(a double-click opens your default browser, which may not be Chrome). No internet or web server is needed. It lets you hear almost every
instrument on its own and shows how each one is built in SuperCollider, with the code.

## Listen first

The [`renders/`](renders/) folder has every piece as an MP3, rendered from the code in this
repository. Click a file, then **Download**, and open it in any music player. (You can also clone or
download the whole repository and play them from the `renders/` folder.)

| Piece | File | What to listen for |
|---|---|---|
| String quartet no. 1, a chorale | [string-quartet.mp3](renders/string-quartet.mp3) · [source](synths/string-quartet.scd) | 1:18 · Just intonation, so almost every chord rings without beating. Muted violins and viola, a flute descant, timpani, a cathedral. |
| String quartet no. 2, slendro toccata | [string-quartet-2.mp3](renders/string-quartet-2.mp3) · [source](synths/string-quartet-2.scd) | 0:42 · Spiccato, tremolo near the bridge, a cello glissando, col legno, a canon, in the Javanese slendro scale. |
| String quartet no. 3, a passacaglia | [string-quartet-3.mp3](renders/string-quartet-3.mp3) · [source](synths/string-quartet-3.scd) | 3:29 · Variations over a repeating bass line, in the Japanese hirajoshi scale. |
| The passacaglia on a church organ | [organ-passacaglia.mp3](renders/organ-passacaglia.mp3) · [source](synths/organ-passacaglia.scd) | 3:39 · The same music on organ pipes modelled as air jets driving bores (flue stops). |
| Drama in the Coop | [country-waltz.mp3](renders/country-waltz.mp3) · [source](synths/country-waltz.scd) | 1:51 · A Hawaiian country waltz that tells a story: the hen (twin fiddles), two roosters, a fight. Pedal steel, ukulele, drums, chickens. |
| The Coop Symphony | [coop-symphony.mp3](renders/coop-symphony.mp3) · [source](synths/coop-symphony.scd) | 2:05 · Drama in the Coop for full forces, in four movements. |
| Moonlight on the Coop | [coop-moonlight.mp3](renders/coop-moonlight.mp3) · [source](synths/coop-moonlight.scd) | 2:00 · A night variation: the steel and the ukulele, no drums. |
| A Life in the Coop | [coop-life.mp3](renders/coop-life.mp3) · [source](synths/coop-life.scd) | 4:21 · The story continues: wedding, chicks, a busy career (dissonant chords *inside* the tuning), the golden years, the end. |
| Waltz no. 1 | [waltz-1.mp3](renders/waltz-1.mp3) · [source](synths/waltz-1.scd) | 0:57 · A waltz for string quintet, flute and timpani, in ordinary 12-tone equal temperament. |
| The double bass, then the cello | [double-bass.mp3](renders/double-bass.mp3) · [source](synths/double-bass.scd) | 0:55 · An audition: the double bass plucks a waltz and a descending walk, then bows its four open strings; then the cello plays the waltz an octave higher. |
| The true banjo, then banjo-synth | [banjo-roll.mp3](renders/banjo-roll.mp3) · [source](synths/banjo-roll.scd) | 0:46 · A modelled banjo (a string on a drum head), then a simpler plucked-string synth. Can you hear what the physics adds? |
| Ombak, slendro bars | [slendro-bars.mp3](renders/slendro-bars.mp3) · [source](synths/slendro-bars.scd) | 1:40 · Gamelan bars in pairs tuned a few Hz apart, so every note beats. |
| Bells | [bells.mp3](renders/bells.mp3) · [source](synths/bells.scd) | 0:41 · Church bells built from a tuned bell's partials (hum, prime, tierce, quint..., at 1, 2, 2.4, 3... times the hum; the tierce, a minor third, is what says "bell"): a large, a medium and a small bell, a brighter small one, a peal of four, then struck glockenspiel bars. |
| Wind chime | [wind-chime.mp3](renders/wind-chime.mp3) · [source](synths/wind-chime.scd) | 0:50 · Aluminium tubes struck by a clapper that a random breeze swings around the ring. The wind is seeded, so every render is the same. |
| Bells melody | [bells-melody.mp3](renders/bells-melody.mp3) · [source](synths/bells-melody.scd) | 0:24 · A melody on struck metal bars (a free bar's partials are 1, 2.76, 5.40... times its pitch), with a chorus and a counter-melody. |

### More in this repository

- **[film-scores/](film-scores/README.md)**: the music of two short animated films, a set of horror clips and a comedy clip, every sound synthesized
  in SuperCollider, as music-only MP3s and the code that renders them.
- **[canicas-locas/](canicas-locas/README.md)**: the sound bank for a marble game, every marble against every
  surface, rendered from contact physics (Hertz contact, plate modes, rolling). Start with its listening demo.
  Its scripts once crashed with SuperCollider 3.14.1's shutdown bug; its README shows how to bring the crash back
  with a one-line edit (see [docs/os-lens.md](docs/os-lens.md), section 5).

## What is inside

```
synths/         the instruments and pieces (SuperCollider .scd files)
  string-engine.scd   the physically modelled strings, flute, organ, timpani and rooms
  mix.scd             the mixing desk's equalisers and compressor (every piece uses it)
  drum-kit.scd, banjo.scd, chickens.scd, pedal-steel.scd, ukulele.scd
                      instruments the engine loads (they play nothing on their own)
  the rest            the pieces: string quartets, organ, the coop pieces, waltz, auditions,
                      bells, gamelan bars and wind chime
audition.html   the instrument audition: almost every instrument alone, and how it is built
tools/
  render.scd          render one piece to a WAV, offline, with nothing playing
  solo.scd            render only some parts of a piece (one instrument), the way most audition clips were made
  render_all.py       render every piece and check the audio (length, level, clipping, silence)
  expected-lengths.json   each render's verified length and render time, which render_all.py uses
docs/
  how-it-works.md     the physics: waveguides, bow friction, bodies, rooms, tunings
  os-lens.md          for COSC-4302: SuperCollider as an operating-systems case study
renders/        MP3s of every piece; renders/instruments/ holds the audition's solo clips
film-scores/    the music of two short animated films, horror clips and a comedy clip
canicas-locas/  the sound bank for a marble game: contact physics, rendered offline
VERIFY.md       what was checked, on which SuperCollider build, and the results
LICENSE         MIT
```

For the physics, read [docs/how-it-works.md](docs/how-it-works.md). If you are in the operating systems
class, read [docs/os-lens.md](docs/os-lens.md): the client/server design, real-time deadlines, non-real-time
rendering, a use-after-unmap crash in SuperCollider itself, a temp-file race we hit while preparing this
repository, and (section 7) the render tool as a spooler: priority queues, job scheduling and a measured
experiment.

## Run it yourself

Everything here was checked on macOS. The Windows and Linux instructions follow SuperCollider's own
conventions but were not run; if something fails there, the error message is worth reporting.

1. Install **SuperCollider 3.14.1** from <https://supercollider.github.io/downloads>. macOS has a disk
   image (drag the app to Applications) and Windows an installer. On Linux, your distribution's package may be older; these pieces use only
   SuperCollider's core classes, so a recent 3.x should work, but only 3.14.1 was tested. On a Linux machine
   with no display (over SSH, or in WSL), `sclang` may need `QT_QPA_PLATFORM=offscreen` set to start; that was
   not tested here. Nothing else is
   needed: no quarks and no extra plugins (sc3-plugins).
2. Open a piece, for example `synths/string-quartet.scd`, in the SuperCollider IDE. Most files
   start with instructions. Usually you click inside the big `( ... )` block, press
   Cmd-Return (Ctrl-Enter on Windows and Linux), then run the lines in its "Try it" section one at a
   time. The pieces find the engine beside them, so keep the `synths/` folder together.
3. To make a WAV file instead of playing live, run the piece's own render line from its "Try it"
   section. Each writes to your Desktop by default and prints the file's name, which comes from the piece
   (`country-waltz.scd` writes `hawaiian-country-waltz.wav`, `banjo-roll.scd` writes
   `banjo-true-vs-synth.wav`). To choose the file yourself, for example when you have no Desktop folder,
   note where each function takes the path:

   | Piece | Render line | Choosing the file |
   |---|---|---|
   | Most pieces (they load the string engine) | `~render.()` | `~render.("~/piece.wav")` |
   | `organ-passacaglia.scd` | `~renderOrganPassacaglia.()` | `~renderOrganPassacaglia.(nil, "~/organ.wav")` |
   | `bells-melody.scd` | `~renderMelody.()` | `~renderMelody.(nil, "~/bells-melody.wav")` |
   | `slendro-bars.scd` | `~renderOmbak.()` | `~renderOmbak.(nil, "~/slendro-bars.wav")` |
   | `bells.scd` | `~renderBells.()` | `~renderBells.("~/bells.wav")` |
   | `wind-chime.scd` | `~renderWind.()` | `~renderWind.("~/wind-chime.wav")` |

   Use each piece's own line: `~render.()` in `bells.scd`, for example, does nothing, or renders another
   piece you loaded earlier. Or render from a terminal, from the repository's top folder, with no sound
   card involved. On macOS, first put `sclang` on your PATH for this terminal (the installer does not):

   ```bash
   export PATH="/Applications/SuperCollider.app/Contents/MacOS:$PATH"
   ```

   ```bash
   sclang tools/render.scd synths/string-quartet.scd string-quartet.wav
   ```

   On Windows, in PowerShell: `& "C:\Program Files\SuperCollider-3.14.1\sclang.exe" tools\render.scd synths\string-quartet.scd string-quartet.wav`

4. To render and check everything you need Python 3.9 or newer, and numpy for the level checks (without
   it the tool still checks each file's length, header and exit status, but not its levels). The simplest way to get both is [uv](https://docs.astral.sh/uv/),
   which fetches them for this one run:

   ```bash
   uv run --with numpy tools/render_all.py --jobs 2
   ```

   Or with any Python 3.9 or newer (on Windows type `py` instead of `python3`). The `python3` that comes with
   Xcode's Command Line Tools on macOS has no numpy, so with it the tool skips the level checks:

   ```bash
   python3 tools/render_all.py --jobs 2
   ```

   It writes about 400 MB of WAVs to `out/`. On the test Mac (an Apple M4) all the renders together took
   12 to 14 minutes of render time when it was cool (more when it ran hot), so about 4 minutes with `--jobs 4`
   and about 7 with `--jobs 2`.

## Notes and known issues

- **SuperCollider 3.14.1 is fine for everything here.** It has a known crash on shutdown (it unloads its
  plugins before freeing the synths that use them; [docs/os-lens.md](docs/os-lens.md), section 5). The offline
  renders here do not trigger it: every score in `synths/`, and every marble and factory score in `canicas-locas/`,
  frees its synths before it ends, and the film scores' `scsynth` exited 0 under the signal-reporting shell
  ([VERIFY.md](VERIFY.md)). In the IDE, quitting the
  server while a piece is still playing can make the server crash on the way out. It is harmless, since it was
  exiting anyway.
- **The big string pieces are heavy.** The string engine computes one sample at a time (a block size of 1),
  and the full-forces symphony rendered slower than real time on a fast laptop, with three other renders running beside it (see the Speed column in
  [VERIFY.md](VERIFY.md)). If live play stutters, render to a file instead with `~render.()`.
- **The first live boot may click** as the speakers open. Turn the volume down before your first `~quartet.()`.
- Comments mention decision records (`DMV-007` and so on), a tool called `tools/listen.py`, and "the C engine"
  (`src/*.c`, `include/dmv/*.h`, `demos/*.c`). All belong to the original private project, which also has a synthesizer
  written in C, and are not in this repository. Each comment states the rule it cites, so you can follow the
  code without them; [docs/how-it-works.md](docs/how-it-works.md) explains.
- sclang keeps the temporary files that renders create, in its temp folder (`Platform.defaultTempDir` tells you
  where): `score_*.osc` files and `sqdefs_*` folders, `canicas_*.osc` files if a marble render was stopped (and
  `temp_oscscore*` files from older versions of these scripts). You can delete those. Delete only
  those: on Windows that folder is SuperCollider's own settings folder.
- On macOS and Linux, a piece in `synths/` rendered from the IDE cannot tell a crashed `scsynth` from a clean
  one (sclang sees exit status 0 either way; [docs/os-lens.md](docs/os-lens.md), section 5). To check a render,
  use `tools/render.scd`, which can. (The film scores wrap `scsynth` even in the IDE, and that lasts for the rest
  of the IDE session: see [film-scores/README.md](film-scores/README.md).)

## License

MIT. See [LICENSE](LICENSE). `synths/wind-chime.scd` was first published, under the same MIT licence, in
<https://github.com/gmdacc/supercollider-synths>; its original notice is kept in
[film-scores/source-license.txt](film-scores/source-license.txt).
