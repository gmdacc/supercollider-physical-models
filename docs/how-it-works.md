# How the instruments work

Almost nothing here plays a recording. Each instrument is a **physical model**: a small simulation
of the thing that makes the sound, computed sample by sample. The code comments in each file explain
the physics in detail and say which constants were measured and which were assumed. This page is
the map.

## The string engine (`synths/string-engine.scd`)

```
bow / pluck  -->  string (a waveguide)  -->  bridge force  -->  body (resonant modes)  -->  room
```

**The string** is a *digital waveguide*. A vibrating string carries waves travelling in both
directions, and two delay lines carry them: one between the bow and the nut, one between the bow
and the bridge. The nut reflects a wave back inverted (-1). The bridge reflects it inverted too,
through a gentle low-pass filter, so high harmonics die faster than low ones, as on a real string.
The delay lengths set the pitch, corrected for the filter's own delay (measured within 4 cents).

**The bow** is friction. On every sample the string either *sticks* to the bow hair, when the force
needed is below the static friction limit, or *slips*, with a friction that falls as the sliding
speed rises. This is a simplified form of the McIntyre–Schumacher–Woodhouse (1983) model (it leaves out stick-slip
hysteresis: the string sticks whenever it can). Stick, slip, stick, slip, once
per period, gives the sawtooth-like "Helmholtz motion" of a bowed string. The model shows the real
behaviour: too little bow force gives a thin "surface sound", too much a raucous scrape, and the
usable window narrows as the bow moves toward the bridge (Schelleng's diagram).

Because the bow and string form a loop that must close **every sample**, the engine runs its own
server with a block size of 1. [os-lens.md](os-lens.md) explains why that matters.

**The body** is a bank of resonant modes (`Klank`): the instrument's signature resonances, then many
more at the density a wooden plate would have, thinned where they would overlap, with mixed signs. Its signature modes are the violin's
rounded from published measurements, the viola's from a maker's figures, the cello's scaled down
from the violin's, and the double bass's from Askenfelt 1982.

**The room** is one of two, and each piece chooses. The stone cathedral (string quartet no. 1 and the organ
passacaglia) is a feedback delay network: eight delay lines feeding back into each other through a mixing
matrix, tuned to ring about 7 s in the middle of the range (10 s in the organ passacaglia's larger nave). The small hall that the other string pieces use is
SuperCollider's built-in reverb, `FreeVerb2`, a standard network of comb and all-pass filters: it sounds
like a room, but it is not a model of one.

**The bowed expression** is set in physical units, per instrument or per note: bow `speed` (m/s),
`force` (N), contact `pos` (fraction of the string length from the bridge), rosin (`muS`, `muD`,
`v0`, `grit`) and vibrato. A small pulse of about 6 Hz on the bow arm, which no instrument or note
sets, keeps the bow from being perfectly steady, as no human bow is. Open `string-quartet.scd` and look at its
"Try it" section for lines that change them.

## The other instruments

| Instrument | File | Model |
|---|---|---|
| Flute and organ flue pipes | `string-engine.scd` (`\sqFlute`, `\sqPipe`) | An air jet driving a bore with physical wall and radiation losses; organ stops built from the same physics |
| Organ reed pipes | `string-engine.scd` (`\sqReedPipe`) | A reed valve at the closed end of a cylindrical bore (the waveguide reed of McIntyre, Schumacher and Woodhouse). The engine has three reed stops, but no piece here draws them |
| Timpani | `string-engine.scd` (`\sqTimpani`) | A felt mallet on a membrane's modes, over a kettle |
| Pedal steel | `pedal-steel.scd` | The engine's string, picked and stopped by a sliding steel bar |
| Banjo | `banjo.scd` | A steel string on a bridge standing on a drum head (a membrane, from Woodhouse, Politzer and Mansour 2021) |
| Ukulele, "banjo synth" | `ukulele.scd` | Karplus–Strong plucked strings (`Pluck`) into a small box. The true banjo uses the same `Pluck` string; what it adds is a triangle-shaped pluck and the drum head's modes |
| Drum kit | `drum-kit.scd` | Kick, snare, brushes, hi-hat and crash, each from its own physics |
| Chickens | `chickens.scd` | A syrinx buzz through two throat resonances |
| Bells | `bells.scd` | A tuned bell's partials as sine waves: hum, prime, tierce, quint, nominal... at 1, 2, 2.4, 3, 4... times the hum. Only the tierce (a minor third above the prime) is off the harmonic series, and it is what makes a bell sound like a bell |
| Struck bars | `bells-melody.scd` | A free metal bar's partials (1, 2.76, 5.40... times the pitch, from beam theory), through a chorus |
| Gamelan bars | `slendro-bars.scd` | Pairs of bars tuned a few Hz apart, so they beat (*ombak*) |
| Wind chime | `wind-chime.scd` | Free-free tubes, struck by a clapper that a random wind (an Ornstein–Uhlenbeck process) swings |

`mix.scd` is the mixing desk: an equaliser for most instruments (its header lists those without one), after the physics and before the pan (the gamelan bars: after their pan).

## Tunings

The pieces are written in scale degrees, and each tuning maps the degrees to pitch in cents. Most
default to **just intonation** (`ji5`: frequency ratios such as 5/4 and 3/2, so most chords do not beat; with one fixed table two
intervals, E against B and E against G, come out 22 cents off pure).
Many also offer equal temperaments with 12, 19, 22 or 31 steps, Javanese *slendro* and *pelog*,
the Japanese *hirajoshi*, the Arabic *maqam Rast*, and the harmonic series. In the first two string
quartets, the "Try it" line `~quartet.(\edo12)` plays the same music in ordinary piano
tuning, so you can hear the difference.

## Notes on reading the code

- The comments quote Professor MacDonald's directions as the pieces were built ("Greg: ..."), and
  most files have a dated History at the top. The code was written by an AI coding assistant (Claude)
  under those directions, then rendered, measured and adjusted, one round at a time.
- Comments mention decision records such as `DMV-007`, a measuring tool, `tools/listen.py`, and "the C
  engine" (`src/partials.c`, `include/dmv/band.h`, `demos/demo_bells.c` and others). All belong to the original private
  project, which also has a synthesizer written in C that some of these pieces were ported from. They
  are not in this repository. `DMV-007`, for example, is the rule that a mix should sit under a noise colour's
  spectral curve (brown, wherever a piece here applies it).
- Everything uses SuperCollider's built-in unit generators: no third-party plugins (sc3-plugins) and no
  copied code.
