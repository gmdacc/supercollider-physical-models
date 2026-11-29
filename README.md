# Physically modelled music in SuperCollider

String quartets, a church organ, a banjo, bells, a gamelan, a wind chime and a coop full of
chickens. All of it is made from simulated physics in [SuperCollider](https://supercollider.github.io),
not from recordings. A bowed string here is friction on a waveguide, a bell is its exact inharmonic
partials, and the organ's pipes are air jets driving bores.

This repository collects the SuperCollider work from Professor MacDonald's Fall 2026 sound projects,
cleaned up so you can **listen first, then read the code, then render it yourself**.

## Listen first

The [`renders/`](renders/) folder has every piece as an MP3, rendered from the code in this
repository. Click a file, then **Download**, and open it in any music player. (You can also clone or
download the whole repository and play them from the `renders/` folder.)

| Piece | File | What to listen for |
|---|---|---|
| String quartet no. 1, a chorale | [string-quartet.mp3](renders/string-quartet.mp3) · [source](synths/string-quartet.scd) | 1:18 · Just intonation, so the chords do not beat. Muted violins, a flute descant, timpani, a cathedral. |
| String quartet no. 2, slendro toccata | [string-quartet-2.mp3](renders/string-quartet-2.mp3) · [source](synths/string-quartet-2.scd) | 0:42 · Spiccato, tremolo near the bridge, a cello glissando, col legno, a canon, in the Javanese slendro scale. |
| String quartet no. 3, a passacaglia | [string-quartet-3.mp3](renders/string-quartet-3.mp3) · [source](synths/string-quartet-3.scd) | 3:29 · Variations over a repeating bass line, in the Japanese hirajoshi scale. |
| The passacaglia on a church organ | [organ-passacaglia.mp3](renders/organ-passacaglia.mp3) · [source](synths/organ-passacaglia.scd) | 3:39 · The same music on organ pipes modelled as air jets driving bores, flue and reed stops. |
| Drama in the Coop | [country-waltz.mp3](renders/country-waltz.mp3) · [source](synths/country-waltz.scd) | 1:51 · A Hawaiian country waltz that tells a story: the hen (twin fiddles), two roosters, a fight. Pedal steel, ukulele, drums, chickens. |
| The Coop Symphony | [coop-symphony.mp3](renders/coop-symphony.mp3) · [source](synths/coop-symphony.scd) | 2:05 · Drama in the Coop for full forces, in four movements. |
| Moonlight on the Coop | [coop-moonlight.mp3](renders/coop-moonlight.mp3) · [source](synths/coop-moonlight.scd) | 1:57 · A night variation: the steel and the ukulele, no drums. |
| A Life in the Coop | [coop-life.mp3](renders/coop-life.mp3) · [source](synths/coop-life.scd) | 4:21 · The story continues: wedding, chicks, a busy career (dissonant chords *inside* the tuning), the golden years, the end. |
| Waltz no. 1 | [waltz-1.mp3](renders/waltz-1.mp3) · [source](synths/waltz-1.scd) | 0:57 · A waltz for string quintet, flute and timpani, in ordinary 12-tone equal temperament. |
| The double bass, then the cello | [double-bass.mp3](renders/double-bass.mp3) · [source](synths/double-bass.scd) | 0:55 · An audition: the same lines on two modelled instruments. |
| The true banjo, then banjo-synth | [banjo-roll.mp3](renders/banjo-roll.mp3) · [source](synths/banjo-roll.scd) | 0:46 · A modelled banjo (a string on a drum head), then a simpler plucked-string synth. Can you hear what the physics adds? |
| Ombak, slendro bars | [slendro-bars.mp3](renders/slendro-bars.mp3) · [source](synths/slendro-bars.scd) | 1:40 · Gamelan bars in pairs tuned a few Hz apart, so every note beats. |
| Bells melody | [bells-melody.mp3](renders/bells-melody.mp3) · [source](synths/bells-melody.scd) | 0:24 · A melody on struck metal bars (a free bar's partials are 1, 2.76, 5.40... times its pitch), with a chorus and a counter-melody. |

Two more pieces, `synths/bells.scd` and `synths/wind-chime.scd`, play only live: open them in the IDE.

## What is inside

```
synths/         the instruments and pieces (SuperCollider .scd files)
  string-engine.scd   the physically modelled strings, flute, organ, timpani and rooms
  mix.scd, drum-kit.scd, banjo.scd, chickens.scd, pedal-steel.scd, ukulele.scd
                      instruments the engine loads (they play nothing on their own)
  the rest            the pieces: string quartets, organ, the coop pieces, waltz, auditions,
                      bells, gamelan bars and wind chime
tools/
  render.scd          render one piece to a WAV, offline, with nothing playing
  render_all.py       render every piece and check the audio (length, level, clipping, silence)
  expected-lengths.json   the verified length of every render, which render_all.py checks against
docs/
  how-it-works.md     the physics: waveguides, bow friction, bodies, rooms, tunings
  os-lens.md          for COSC-4302: SuperCollider as an operating-systems case study
renders/        MP3s of every piece that renders offline
VERIFY.md       what was checked, on which SuperCollider build, and the results
LICENSE         MIT
```

Start with [docs/how-it-works.md](docs/how-it-works.md). If you are in the operating systems class,
read [docs/os-lens.md](docs/os-lens.md): it covers the client/server design, real-time deadlines,
non-real-time rendering, and two real bugs, a use-after-unmap crash in SuperCollider itself and a
temp-file race we hit while preparing this repository.

## Run it yourself

1. Install **SuperCollider 3.14.1** from <https://supercollider.github.io/downloads>. macOS and
   Windows have installers. On Linux, your distribution's package may be older; these pieces use only
   SuperCollider's core classes, so a recent 3.x should work, but only 3.14.1 was tested. Nothing else is
   needed: no quarks and no extra plugins (sc3-plugins).
2. Open a piece, for example `synths/string-quartet.scd`, in the SuperCollider IDE. Each file
   starts with instructions. Usually you click inside the big `( ... )` block, press
   Cmd-Return (Ctrl-Enter on Windows and Linux), then run the lines in its "Try it" section one at a
   time. The pieces find the engine beside them, so keep the `synths/` folder together.
3. To make a WAV file instead of playing live, run the render line from the piece's "Try it" section:
   `~render.()` in most pieces, `~renderMelody.()` in `bells-melody.scd`, `~renderOmbak.()` in
   `slendro-bars.scd`. It writes to your Desktop and prints the file's name (named after the piece, so
   `country-waltz.scd` writes `hawaiian-country-waltz.wav`). With no Desktop folder, name the file
   yourself: `~render.("~/string-quartet.wav")`, or `~renderMelody.(nil, "~/bells.wav")` for the bar
   pieces. Or render from a terminal, from the repository's top folder, with no sound card involved:

   ```bash
   sclang tools/render.scd synths/string-quartet.scd string-quartet.wav
   ```

   On macOS `sclang` is at `/Applications/SuperCollider.app/Contents/MacOS/sclang`. On Windows, in
   PowerShell: `& "C:\Program Files\SuperCollider-3.14.1\sclang.exe" tools\render.scd synths\string-quartet.scd string-quartet.wav`

4. To render and check everything (Python 3.9 or newer; the level checks use numpy). It writes about
   380 MB of WAVs to `out/` and takes 10 to 20 minutes. On Windows type `py` instead of `python3`.

   ```bash
   python3 tools/render_all.py --jobs 2
   ```

   or, with [uv](https://docs.astral.sh/uv/):

   ```bash
   uv run --with numpy tools/render_all.py --jobs 2
   ```

## Notes and known issues

- **SuperCollider 3.14.1 is fine for everything here.** It has a known crash on shutdown (it unloads its
  plugins before freeing the synths that use them; [docs/os-lens.md](docs/os-lens.md), section 5). The offline
  renders never trigger it, because every score frees its synths before it ends. In the IDE, quitting the
  server while a piece is still playing can make the server crash on the way out. It is harmless, since it was
  exiting anyway.
- **The big string pieces are heavy.** The string engine computes one sample at a time (a block size of 1),
  and the full-forces pieces render slower than real time on a fast laptop (see the Speed column in
  [VERIFY.md](VERIFY.md)). If live play stutters, render to a file instead with `~render.()`.
- **The first live boot may click** as the speakers open. Turn the volume down before your first `~quartet.()`.
- Comments mention decision records (`DMV-007` and so on), a tool called `tools/listen.py`, and "the C engine"
  (`src/*.c`, `include/dmv/*.h`, `demos/*.c`). All belong to the original private project, which also has a synthesizer
  written in C, and are not in this repository. Each comment states the rule it cites, so you can follow the
  code without them; [docs/how-it-works.md](docs/how-it-works.md) explains.
- sclang keeps the temporary score files and SynthDef folders that renders create, in its temp folder
  (`Platform.defaultTempDir` tells you where). You can delete them.

## License

MIT. See [LICENSE](LICENSE).
