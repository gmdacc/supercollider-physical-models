# Film scores

The music from three short animated films: two comedies about a robot family and a set of horror
clips, from Professor MacDonald's Fall 2026 sound projects. As with the rest of this repository, the code was
written by an AI coding assistant under his direction. Every sound in them was synthesized in SuperCollider, and
the scores are rendered offline, like everything else in this repository. Only the music is here: the
pictures and the voices are not (see [What is not here, and why](#what-is-not-here-and-why)).

## Listen first

Each MP3 is a whole score mixed to stereo: music, atmosphere, sound effects and the smart home's
little system tones, without the dialogue. The scores were written around spoken lines, so you will
hear some quiet stretches where someone was talking.

| Film | Listen | Source | What it is |
|---|---|---|---|
| The Unplanned Upgrade | [the-unplanned-upgrade-music.mp3](the-unplanned-upgrade/the-unplanned-upgrade-music.mp3) · 1:01 | [score.scd](the-unplanned-upgrade/score.scd) | A science-fiction family comedy with a creepy edge. A robot family's new baby arrives with firmware, and the smart home is far too eager to help. |
| Baby Has Admin Rights | [baby-has-admin-rights-music.mp3](baby-has-admin-rights/baby-has-admin-rights-music.mp3) · 3:13 | [make_score.py](baby-has-admin-rights/make_score.py), which writes [score.scd](baby-has-admin-rights/score.scd) | Episode two. The baby's first word is "admin", and he takes over breakfast, the laundry and playtime, until a wooden rattle with no password wins his parents an afternoon off. |
| Horror clips | [horror-clips-music.mp3](horror-and-comedy-clips/horror-clips-music.mp3) · 0:15 | [atmospheres.scd](horror-and-comedy-clips/atmospheres.scd) | Three five-second clips of a dystopian city run by machines: a low mechanical drone, wind and rain, scanning tones. |
| Comedy clip | [comedy-clip-music.mp3](horror-and-comedy-clips/comedy-clip-music.mp3) · 0:14 | [atmospheres.scd](horror-and-comedy-clips/atmospheres.scd) | The first sketch of The Unplanned Upgrade: nine seconds of the same city, then a nursery chime as the baby appears. |

## How the scores are built

### The synth palette

The two films share six SynthDefs, written at the top of
[the-unplanned-upgrade/score.scd](the-unplanned-upgrade/score.scd). Episode two copies them unchanged.

| SynthDef | Bus | What it is |
|---|---|---|
| `ugBed` | atmosphere | A low hum: two sines a hair apart, so they beat slowly, over band-passed pink noise (room tone), with optional high rain hiss. |
| `ugBell` | music | A struck bar. Four modes at 1, 2.756, 5.404 and 8.933 times the pitch, the partials of a free bar, each made of two sines 0.1% apart so the note shimmers. Higher modes die sooner. |
| `ugPluck` | music | A plucked string: SuperCollider's `Pluck`, a burst of noise circulating in a delay line tuned to the pitch (Karplus-Strong). |
| `ugServo` | effects | A small motor: a sine gliding down while a 35 Hz sine wobbles its phase, plus band-passed noise. |
| `ugSoftNoise` | effects | A short burst of filtered noise. Its length and cutoff make it cloth, a footstep, cardboard or a camera click. |
| `ugTone` | system tones | The smart home's notifications: a pure sine glide with a quiet octave above. |

The bells and plucks use five notes 240 cents apart, which divide the octave into five equal steps, a
scale close to the Javanese slendro of [slendro-bars.scd](../synths/slendro-bars.scd). The bells start on D4,
293.66 Hz.

The clips have their own four synths in [atmospheres.scd](horror-and-comedy-clips/atmospheres.scd):
`p3Drone` (sines and low-passed sawtooths with a slow swell), `p3Weather` (wind from pink noise swept by a slow
random filter, rain hiss, and raindrops from random impulses), `p3Scan` (a falling, wobbling tone and a noise
sweep that pans across the picture, through a small reverb), and `p3Chime`, the same struck bar as `ugBell`.

### The buses

Each score renders one multichannel WAV in which every pair of channels is a stereo **bus**, a group of
sounds that the film's mixer could raise, lower or dip under a line of dialogue on its own. A synth picks its
bus with its `out` argument.

| Score | Channels 1-2 | 3-4 | 5-6 | 7-8 |
|---|---|---|---|---|
| The two films | atmosphere (`ugBed`) | music (`ugBell`, `ugPluck`) | physical effects (`ugServo`, `ugSoftNoise`) | system tones (`ugTone`) |
| The clips | drone (`p3Drone`) | weather (`p3Weather`) | machines and chimes (`p3Scan`, `p3Chime`) | |

Episode two also sends a few very short bells to the effects bus, as taps and clicks (`ugBell` with `\out, 4`).

### The timing

There is no tempo and no bar line. Every event is placed in seconds against the picture, which runs at 24
frames per second.

- **The Unplanned Upgrade** is 1474 frames, 61.4 seconds. After a 14-second opening (the city, then the baby),
  each scene is one 121-frame (5.04 s) animation, so the score computes the scene starts as `(337 + 121 * i) / 24` and places a
  bell-and-pluck phrase in each.
- **Baby Has Admin Rights** is 4634 frames, 3:13. Its timing source is the edit:
  [scene-timing.json](baby-has-admin-rights/scene-timing.json) gives each of the 30 scenes' start and length,
  and each scene was cut long enough for its line of dialogue. [make_score.py](baby-has-admin-rights/make_score.py)
  reads it, writes a toy-box motif into every scene and a cue for each gag, and saves the result as
  `score.scd`: 374 events. To change the music, edit `make_score.py` and run it again.
- **The clips**: each horror clip is 121 frames. The comedy cut is three three-second excerpts of the city,
  then the nursery from nine seconds.

### Rendering offline

Each script builds a `Score`, a list of time-stamped OSC commands, and calls `recordNRT`. That writes the
commands to a binary score file and runs `scsynth -N` as a child process, which computes the audio as fast
as the CPU allows (about a second per film on a recent Mac), writes the WAV and exits. When scsynth exits,
`recordNRT` calls the script's action with scsynth's exit status, and the script exits with 0 if that status
was 0 and 1 if not. There is a catch: sclang passes on only an ordinary exit status, so a scsynth killed by a
signal (a segmentation fault, say) still reads as 0 here. [../docs/os-lens.md](../docs/os-lens.md) explains
that, and why the score file's name contains the process id; [../tools/render.scd](../tools/render.scd) shows
the one-line shell wrapper that turns a crash into status 139. Run under that wrapper, all four renders
here exited 0.

Every noise source follows a `RandSeed` in its synth, and every synth that uses noise has a `\seed` argument, so
a render repeats sample for sample. On SuperCollider 3.14.1, the renders made for this repository match the
films' original renders exactly.

## Render it yourself

You need SuperCollider 3.14.1, as for the rest of the repository (see the [main README](../README.md)),
Python 3.9 or newer with numpy, and [ffmpeg](https://ffmpeg.org) with its MP3 encoder (libmp3lame, included
in the usual builds; on macOS, `brew install ffmpeg`). On macOS `sclang` is at
`/Applications/SuperCollider.app/Contents/MacOS/sclang`.

```bash
cd film-scores/the-unplanned-upgrade
sclang score.scd                        # writes audio/the-unplanned-upgrade-eight-channel.wav
cd ..
python3 music_mix.py the-unplanned-upgrade

cd baby-has-admin-rights
python3 make_score.py                   # optional: rewrites score.scd from the generator
sclang score.scd
cd ..
python3 music_mix.py baby-has-admin-rights

cd horror-and-comedy-clips
sclang atmospheres.scd                  # renders the horror cut, then the comedy cut
cd ..
python3 music_mix.py horror-clips
python3 music_mix.py comedy-clip
```

Nothing plays and no sound card is used. Each `sclang` run prints `DONE` and exits by itself: status 0 when
scsynth reported success, 1 when it exited with an error (see [Rendering offline](#rendering-offline) for the
one kind of failure it cannot see). You can also open a score in the IDE and run its `( ... )` block: it
should render the same way and leave the interpreter running, though only the terminal route was tested.
These scripts were tested on macOS only; on Windows, use the `sclang.exe` path from the main README.

Everything a render makes goes into an `audio/` folder beside the script, which git ignores: the WAV (16 MB
for a clip, 94 MB for The Unplanned Upgrade, 297 MB for episode two), the score file `<name>_<process id>_<n>.osc`,
and the music mix. Delete `audio/` when you are done.

### How music_mix.py makes the stereo mix

[music_mix.py](music_mix.py) does what the films' own mixer did to the score, minus the dialogue:

1. It cuts the render to the picture's exact length. A render runs a few samples long, because scsynth works
   in blocks of 64 samples.
2. It sets each bus's level. In the films, each bus aims at a target: the RMS level of its sounding samples
   goes to, for example, -32 dBFS for the music, unless that would put its peak above a ceiling (-16 dBFS for
   the music), and then the peak decides. The clips use fixed gains instead.
3. For the two films, it fades the first and last few milliseconds, so the file starts and ends without a click.
4. It adds the buses, and sets one gain for the whole mix so that it measures -18 LUFS (a standard loudness
   measure, computed by ffmpeg), or stops at a true peak of -1.5 dBTP if that comes first.
5. It writes a float WAV and encodes it as an MP3 with
   `ffmpeg -i <name>-music.wav -codec:a libmp3lame -q:a 2 <name>-music.mp3`.

In the films, every bus also dipped by about half whenever someone spoke ("ducking"). There is nothing to
duck under here, so the music-only mix leaves that out.

To hear one bus alone, name it: `python3 music_mix.py the-unplanned-upgrade --stems music` writes
`the-unplanned-upgrade-only-music.mp3`. The stems are `atmosphere`, `music`, `effects` and `system-tones` for
the films, and `drone`, `weather` and `machines-and-chimes` for the clips.

## What is not here, and why

The films themselves are not in this repository: not the animation, not the still images, not the voices
and not the dialogue: only the music is included. The pictures were made with
AI image and video models, some of them adapted from Creative Commons photographs that carry their own
share-alike licences, and the voices are synthetic speech from a commercial text-to-speech service,
Cartesia, used under that service's terms. None of it is SuperCollider work, and this repository is about
sound made from code. The music is the part that is original code, so the music is what is here.
`scene-timing.json` keeps only the edit's times, and the comments that mention dialogue refer to lines you
will not hear.

## Credits and licence

The scores, synths and scripts are original and MIT-licensed, like the rest of the repository
([../LICENSE](../LICENSE)).

One idea is borrowed. The paired modal bell (`ugBell` in the films, and through them all of episode two, and
`p3Chime` in the clips) follows the wind chime in [../synths/wind-chime.scd](../synths/wind-chime.scd): a
free bar's mode ratios 1, 2.756, 5.404 and 8.933, each mode a pair of slightly detuned sines, and the higher
modes dying faster. The scores were written from that file as it was at revision
`97af16d10dd60e7b50e45f8238a6e8479a5bc5fa` of <https://github.com/gmdacc/supercollider-synths>. This
repository's copy has since gained an offline render (`~renderWind`); its bell physics is unchanged. It is MIT-licensed, © 2026 Gregory MacDonald; the notice is in
[source-license.txt](source-license.txt). Nothing else is borrowed or ported. `Pluck`, `FreeVerb2` and the rest
are SuperCollider's own UGens.
