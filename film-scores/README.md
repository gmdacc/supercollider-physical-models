# Film scores

The music from two short animated films, comedies about a robot family, and a set of horror
clips and a comedy clip, from Professor MacDonald's Fall 2026 sound projects. As with the rest of this repository, the code was
written by an AI coding assistant under his direction. Every sound in them was synthesized in SuperCollider, and
the scores are rendered offline, like everything else in this repository. Only the music is here: the
pictures and the voices are not (see [What is not here, and why](#what-is-not-here-and-why)).

## Listen first

Each MP3 is a whole score mixed to stereo, without the dialogue: for the two films, music, atmosphere,
sound effects and the smart home's little system tones; for the clips, the drone, the weather, and the
machines and chimes. The two films' scores were written around spoken lines, so you will hear some quiet
stretches where someone was talking.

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
| `ugBed` | atmosphere | A low hum: two sines a hair apart, one in each channel, so they beat slowly when left and right mix (mostly on speakers), over band-passed pink noise (room tone), with optional high rain hiss. |
| `ugBell` | music | A struck bar. Four modes at 1, 2.756, 5.404 and 8.933 times the pitch, the partials of a free bar, each made of two sines 0.1% apart so the note shimmers. Higher modes die sooner. |
| `ugPluck` | music | A plucked string: SuperCollider's `Pluck`, a burst of noise circulating in a delay line tuned to the pitch (Karplus-Strong). |
| `ugServo` | effects | A small motor: a sine gliding down while a 35 Hz sine wobbles its phase, plus band-passed noise. |
| `ugSoftNoise` | effects | A short burst of filtered noise. Its length and cutoff make it cloth, a footstep, cardboard or a camera click. |
| `ugTone` | system tones | The smart home's notifications: a pure sine glide, with a quiet sine held at twice its starting pitch. |

The bell motifs use five notes 240 cents apart, which divide the octave into five equal steps: the same
idealised Javanese slendro as [slendro-bars.scd](../synths/slendro-bars.scd)'s default, on the same D4,
293.66 Hz. Some motif notes drop an octave. A few bells step outside it: episode two opens on D4 (the root),
then A4, D5 and F4. A4 and F4 are not in the scale; D5 is the root's octave, though at 586.33 Hz it is about
3 cents flat. Both films end on D4 followed by a bell 3 % sharp of it, about half a semitone. The plucks use notes of their own: D2 (73.4 Hz), the scale's root two
octaves down, with its just fifth (A2, about 110 Hz) and its just major third (F♯2, about 91.8 Hz; 91.7 in episode two), and in
two scenes of episode two the octave D3 (146.8 Hz) as well.

The clips have their own four synths in [atmospheres.scd](horror-and-comedy-clips/atmospheres.scd):
`p3Drone` (sines and low-passed sawtooths with a slow swell), `p3Weather` (wind from pink noise swept by a slow
random filter, rain hiss, and raindrops from random impulses), `p3Scan` (a falling, wobbling tone and a noise
sweep that pans across the picture, through a small reverb), and `p3Chime`, the same struck bar as `ugBell`
with three small differences: each mode's two sines are 0.08 % apart instead of 0.1 %, it is high-passed at
160 Hz instead of 120 Hz, and its last 0.25 s fades out instead of the last 0.2 s.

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
  each scene is one 121-frame (5.04 s) animation (the last runs on to 169 frames), so the score computes the scene
  starts as `(337 + 121 * i) / 24`.
  It places a bell-and-pluck phrase in each of the first seven scenes; the last two get a quiet bedtime
  cadence of bells and the closing bells.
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
as the CPU allows (one to two seconds per film on an Apple M4), writes the WAV and exits. When scsynth exits,
`recordNRT` calls the script's action with scsynth's exit status, and the script exits with 0 if that status
was 0 and 1 if not. sclang passes on only an ordinary exit status, and a process killed by a signal (a
segmentation fault, say) has none, so on macOS and Linux each script runs scsynth under a one-line shell,
`sh -c '"$0" "$@"; exit $?'`, which turns death by signal n into status 128 + n: a crash reads as 139, not 0.
[../docs/os-lens.md](../docs/os-lens.md) explains that, and why the score file's name contains the process
id. Run this way, all four renders here exit 0.

Each script also sends every exit through one function that keeps only the first exit status, because
sclang's `exit` does not stop the code after it, and a later exit would replace an earlier one. Its work runs
inside a `try`, and so does the action that runs when scsynth exits, so an error (a folder it cannot write,
say) prints `ERROR` and exits 1 at once. A watchdog ends anything else: after 900 s it prints `TIMEOUT`, stops the `scsynth` it started (on macOS
and Linux; on Windows end a leftover `scsynth` in Task Manager) and exits 1.

Every synth that uses noise has a `\seed` argument and starts with a `RandSeed`, so a render repeats sample
for sample. That seed resets one random generator that every synth shares, not one per synth: each new noise
synth reseeds the noise of the ones already sounding (the `ugServo` at 15.2 s in The Unplanned Upgrade, for example, resets the room-tone noise of the `ugBed`
sounding under it).
The score as a whole repeats, but changing one cue can change the noise of others: shared global state. The WAV files themselves still differ by a few bytes from one render to
the next, because the float WAV holds a `PEAK` chunk with the time it was written: compare the samples, not
the files' hashes. On SuperCollider 3.14.1, the renders made for this repository match the films' original
renders sample for sample.

## Render it yourself

You need:

- **SuperCollider 3.14.1**, as for the rest of the repository (see the [main README](../README.md)). On macOS
  `sclang` is at `/Applications/SuperCollider.app/Contents/MacOS/sclang`; on Windows it is
  `C:\Program Files\SuperCollider-3.14.1\sclang.exe`.
- **Python 3.9 or newer with numpy**, for `music_mix.py`. The simplest way is
  [uv](https://docs.astral.sh/uv/), which fetches Python and numpy the first time and reuses them after. uv itself is one install
  (on macOS with [Homebrew](https://brew.sh), `brew install uv`; otherwise the installer on uv's site). Then:
  `uv run --with numpy python music_mix.py the-unplanned-upgrade`. If your Python already has numpy,
  `python3 music_mix.py the-unplanned-upgrade` does the same; on Windows type `py` for `python3`. (Installing
  numpy with `python3 -m pip install numpy` fails on Homebrew's and Debian's Python with
  "externally-managed-environment", which is why uv comes first here.) `make_score.py` needs nothing beyond
  Python itself.
- **[ffmpeg](https://ffmpeg.org)** with its MP3 encoder (libmp3lame, included in the usual builds): on macOS
  `brew install ffmpeg` (with [Homebrew](https://brew.sh)); on Windows `winget install ffmpeg` (not tested); on Linux your distribution's
  package, for example `sudo apt install ffmpeg` on Debian or Ubuntu.

In a terminal, from the repository's top folder. On macOS, first put `sclang` on your PATH for this terminal:

```bash
export PATH="/Applications/SuperCollider.app/Contents/MacOS:$PATH"
```

Then:

```bash
cd film-scores/the-unplanned-upgrade
sclang score.scd
cd ..
uv run --with numpy python music_mix.py the-unplanned-upgrade

cd baby-has-admin-rights
uv run python make_score.py
sclang score.scd
cd ..
uv run --with numpy python music_mix.py baby-has-admin-rights

cd horror-and-comedy-clips
sclang atmospheres.scd
cd ..
uv run --with numpy python music_mix.py horror-clips
uv run --with numpy python music_mix.py comedy-clip
```

The first `sclang` writes `audio/the-unplanned-upgrade-eight-channel.wav`. `make_score.py` is
optional: it rewrites `score.scd` from the generator, so you need it only after you edit `make_score.py`.
`atmospheres.scd` renders the horror cut, then the comedy cut. In PowerShell on Windows the same lines work
with the full path to sclang, for example
`& "C:\Program Files\SuperCollider-3.14.1\sclang.exe" score.scd` (not tested).

Nothing plays and no sound card is used. Each `sclang` run prints `RENDERING` when it starts and `DONE` when
it is finished. In between, `scsynth` prints `start time 0` and a `nextOSCPacket` line, with a time in seconds, for each
time-stamped bundle it reads from the score (about a hundred for The Unplanned Upgrade, hundreds for episode two): that is normal, not an error, and
`cleaning up OSC` may come after `DONE`. The script then exits by itself: status 0 when scsynth reported success, 1 when it did not (it prints
`SCSYNTH_EXIT n`; 139 is a crash), when the script stopped on an error (`ERROR`), or when the watchdog ran
out (`TIMEOUT`). The watchdog allows 900 s, far more than these renders need; on a slow computer, set the
environment variable `SC_RENDER_TIMEOUT` to more seconds, as `SC_RENDER_TIMEOUT=1800 sclang score.scd` in
bash, or with `$env:SC_RENDER_TIMEOUT = "1800"` in PowerShell before you run sclang. If sclang shows only the
Welcome banner and nothing else, the file did not parse: press Ctrl-C and look for the syntax error.

You can also open a score in the IDE and run its `( ... )` block: it should render the same way and leave
the interpreter running (there is no watchdog there), though only the terminal route was tested. It also
reports a crash there, because it wraps `Score.program` in the IDE too; that setting lasts for the rest of
the IDE session, so your own later `Score.recordNRT` renders run under the same shell (harmless; recompile
the class library to undo it). These
scripts were tested on macOS only.

Everything a render makes goes into an `audio/` folder beside the script, which git ignores: the WAV (about 17 MB
for the horror cut and 16 MB for the comedy cut, 94 MB for The Unplanned Upgrade, 297 MB for episode two), a score file per render,
`<name>_<process id>_<n>.osc` (`horror-atmos_…` and `comedy-atmos_…` for the clips; one more each time you
render), and the music mix: a float WAV (about 24 MB for The Unplanned Upgrade, 74 MB for episode two, 5 to 6 MB
for each clip) and the MP3. Delete `audio/` when you are done.

### How music_mix.py makes the stereo mix

[music_mix.py](music_mix.py) does what the films' own mixer (their `mix_audio.py`, not included in this
repository) did to the score, minus the dialogue:

1. It cuts the render to the picture's exact length. A render runs a few samples long, because scsynth works
   in blocks of 64 samples.
2. It sets each bus's level. In the films, each bus aims at a target: the RMS level of its sounding samples
   goes to, for example, -32 dBFS for the music, unless that would put its peak above a ceiling (-16 dBFS for
   the music), and then the peak decides. The clips use fixed gains instead.
3. For the two films, it fades in over the first 5 ms, and out over the last 20 ms (The Unplanned Upgrade)
   or 50 ms (episode two), so the file starts and ends without a click.
4. It adds the buses, and sets one gain for the whole mix so that it measures -18 LUFS (a standard loudness
   measure, computed by ffmpeg), or stops at a true peak of -1.5 dBTP (the highest the waveform reaches
   between samples) if that comes first. For the two films the peak limit comes first, so their mixes
   measure about -20 LUFS; the clips reach -18 LUFS. MP3 encoding moves the true peak a little: The Unplanned
   Upgrade's MP3 measures -1.1 dBTP, against -1.5 in its WAV.
5. It writes a float WAV and encodes it as an MP3 with
   `ffmpeg -i <name>-music.wav -codec:a libmp3lame -q:a 2 <name>-music.mp3`.

In the films, every bus also dipped by about half whenever someone spoke ("ducking"). There is nothing to
duck under here, so the music-only mix leaves that out.

To hear one bus alone, name it: `uv run --with numpy python music_mix.py the-unplanned-upgrade --stems music` writes
`the-unplanned-upgrade-only-music.mp3`. The stems are `atmosphere`, `music`, `effects` and `system-tones` for
the films, and `drone`, `weather` and `machines-and-chimes` for the clips.

## What is not here, and why

The films themselves are not in this repository: not the animation, not the still images, not the voices
and not the dialogue: only the music is included. The pictures were made with
AI image and video models, some of them adapted from Creative Commons photographs that carry their own
share-alike licences, and the voices are synthetic speech from a commercial text-to-speech service,
Cartesia, used under that service's terms. None of it is SuperCollider work, and this repository is about
sound made from code. The music is the part that is original code, so the music is what is here.
`scene-timing.json` keeps only each scene's short name and its times, with no dialogue, and the comments that
mention dialogue refer to lines you will not hear.

## Words used here

- **dBFS**: decibels relative to full scale, the largest sample a file can hold (0 dBFS).
- **RMS**: root mean square, the square root of the average of the squared samples: a level that follows
  how loud a sound is better than its peak does.
- **LUFS**: loudness units relative to full scale: RMS weighted the way ears hear, with silence left out (the EBU
  R128 standard). A change of 1 LU is a change of 1 dB.
- **dBTP**: true peak in dB, the highest point the waveform reaches between its samples, which can be above
  the highest sample.
- **cents**: hundredths of an equal-tempered semitone; 1200 cents make an octave.
- **just** (a just fifth, a just third): an interval tuned to a small whole-number ratio, 3/2 or 5/4, rather
  than to equal temperament.
- **UGen** (unit generator): SuperCollider's building block, an oscillator, filter or noise source that the
  server runs on every block of samples.
- **mode, partial**: one frequency at which an object vibrates by itself (a mode), and the sine tone it gives
  (a partial). A struck bar or a bell is a sum of them.
- **OSC** (Open Sound Control): the message format `sclang` and `scsynth` speak; a score is a list of
  time-stamped OSC commands.
- **SynthDef**: a synth's recipe, a graph of UGens, sent to the server once and then played as many synths.
- **bus, stem**: a channel that synths write into and the mix reads from (`music_mix.py` calls each one a stem). In the films each kind of sound (atmosphere,
  music, effects, system tones) has its own stereo bus; the clips have three: the drone, the weather, and the machines with the chimes.

## Credits and licence

The scores, synths and scripts are original and MIT-licensed, like the rest of the repository
([../LICENSE](../LICENSE)).

One idea is borrowed. The paired modal bell (`ugBell` in both films, `p3Chime` in the clips) follows the wind chime in [../synths/wind-chime.scd](../synths/wind-chime.scd): a
free bar's mode ratios 1, 2.756, 5.404 and 8.933, each mode a pair of slightly detuned sines, and the higher
modes dying faster. The scores were written from that file as it was at revision
`97af16d10dd60e7b50e45f8238a6e8479a5bc5fa` of <https://github.com/gmdacc/supercollider-synths>. This
repository's copy has since gained an offline render (`~renderWind`); its bell physics is unchanged. It is MIT-licensed; its notice, kept exactly as written upstream, is in
[source-license.txt](source-license.txt). Nothing else is borrowed or ported. `Pluck`, `FreeVerb2` and the rest
are SuperCollider's own UGens.
