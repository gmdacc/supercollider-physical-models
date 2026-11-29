// String engine: physically modelled strings for the quartet pieces. An exciter (the bow, or a
// finger plucking) drives a string, and the force the string puts on the bridge drives a resonator:
// the instrument's body. Most pieces in synths/ load this file, the string quartets, the waltz, the
// auditions and the coop pieces among them (some through another piece).
//
//   bow / pluck  -->  string (a waveguide)  -->  bridge force  -->  body (resonant modes)  -->  room
//
// To use it, open a piece and follow its instructions; it loads this file. Loading it plays nothing.
//
// Why its own server: the bow and the string form a loop that has to be computed one sample at a
// time, so this server runs with a block size of 1. It uses port 57113.
//
// The room is a stone cathedral or a small hall (each piece chooses). The cathedral is a feedback
// delay network ringing about 7 s in the middle of the range and 2.8 s at 4 kHz (measured: 6.8 s
// and 2.9 s), its reverberant sound about 3 dB under the direct sound; ~sqRoomSet.(\wet, 0.6) or
// (\rt60Low, 9) changes it while it plays. The hall is SuperCollider's FreeVerb2.
//
// Headroom: the room's output is scaled by master, then passes a limiter at -1 dBFS that only
// guards: it acts only on a peak that would otherwise clip. A performance's peaks vary by a dB or
// so from one run to the next (the rosin's grain, the players' timing), and a timpani stroke at
// fortissimo peaks about 13 dB above its own loudness. So each piece sets master to leave several
// dB of headroom, and the limiter should never act.
// ~sqRoomSet.(\master, 0.6) changes it while it plays.
//
// The string is a digital waveguide: two delay lines carry velocity waves between the bow and the
// nut and between the bow and the bridge. The nut reflects with -1. The bridge reflects with -g
// through a one-pole low-pass, set so the string rings t60Low seconds at the bottom and t60High
// at 4 kHz. Both delays are shortened by the filter's delay at the note's pitch, and by the one
// sample the feedback adds to each, so the string is in tune (measured: within 4 cents).
//
// The bow is friction. Each sample the string either sticks to the hair, if the force needed is
// below muS x bow force, or slips, with friction mu(v) = muD + (muS - muD) v0 / (v0 + |v|), where
// v is how fast the hair slides over the string. With this curve the slip solves exactly (a
// quadratic), so nothing is iterated. Stick-slip hysteresis is not modelled: the string sticks
// whenever it can.
//
// The bowed expression, as physical quantities you can set per instrument or per note (all but bowRate
// and bowPulse, which are fixed):
//   speed      bow speed in m/s; its sign is the bow direction (down +, up -)
//   force      bow force on the string in newtons: "pressure"
//   pos        where the bow meets the string, as a fraction of its length from the bridge:
//              about 0.05 is sul ponticello (glassy), 0.2 sul tasto (soft)
//   muS, muD   rosin: static friction (how hard it grips) and sliding friction
//   v0         rosin: how quickly the grip gives way as the hair starts to slide (m/s)
//   grit       rosin grain: small random wobbles in the grip, heard as bow noise
//   vibRate, vibDepth   the left hand's vibrato (Hz, and depth as a fraction of the pitch)
//   bowRate, bowPulse   the bow arm's own pulse: a sine on the bow's speed (Hz, and fraction either way);
//              no instrument or note sets these: every string plays \sqString's defaults, 6 Hz and 0.12
//   lag        on a part: seconds it plays behind the beat, as a singer does
//   vib        on a part: a scale on its vibrato's depth (less lets a just harmony ring)
//   sway       each player's back and forth in the stereo field, a swung sine: (rate Hz, swing, depth) (see ~mixSway)
//   bowChange  seconds the bow takes to slow, turn and speed up again (0.15 to 0.28 s on the bowed instruments here)
//   pluckAmp, pluckWidth   pizzicato: the string's velocity when let go (m/s, at any pitch), and
//              how long the finger's contact lasts (seconds)
// A dynamic sets speed, force and position together; a swell glides between dynamics over half
// the note each way, the way a player's arm moves.
// What the physics does with them, measured on a 440 Hz string (Z 0.17 kg/s, 0.1 m/s, pos 0.1):
//   too little force (0.02 N) gives "surface sound", two slips per cycle (the octave dominates);
//   0.05 to 0.4 N gives Helmholtz motion, harmonics falling as 1/n within 0.4 dB;
//   too much (6 N) gives a raucous, noisy tone. The window scales with the string's impedance and
//   with bow speed, and narrows as the bow moves toward the bridge, as in Schelleng's diagram.
//   Bowing at 1/n of the length leaves the nth harmonic weak, as on a real string.
// What the bow does not do here (measured 2026-11-04, violin G4 C5 E5 A5): soften the tone. While the
// string is in Helmholtz motion, a lighter force, a contact point farther from the bridge, softer
// rosin, less grit or more loss in the string each leave the 2-5 kHz partials within 0.5 dB. A real
// violin sweetens under a light bow because the rosin's grip changes with its temperature, which
// rounds the corner of each slip; this friction law has no such memory, so every slip is sharp. The
// edge comes from the body's bridge hill (1.9-3.6 kHz), which the high notes' harmonics land on:
// against the body of the tone, A5 is 2.5 dB down there, G4 22 dB.
//
// Assumed, not measured here (DMV-045 asks that this be said): the body's signature modes (rounded from
// typical published measurements), its statistics (see bodyModes), the string impedances and ring times,
// the rosin constants, and the grit.
//
// Licensing (DMV-004): everything here is our own SuperCollider code using its built-in UGens; no
// compiled plugin and no copied code. The friction model follows McIntyre, Schumacher and
// Woodhouse (1983) and J. O. Smith's waveguide papers.
//
// History
//   2026-11-04  Created, after Greg: "we'd have an exciter that would feed a resonator - the body of
//               the violin. Let's try for a string quartet." and "We need several parameters to
//               capture the bowed expression. Pressure. Rosin stickiness. speed of the bowing".
//   2026-11-04  DMV-047: physical models render live; offline tables only as an optimization.
//   2026-11-04  Split from string-quartet.scd so several pieces share it; glissando (finger
//               slides), spiccato, tremolo and col legno; per-note bow position (sul ponticello
//               / sul tasto).
//   2026-11-04  Timpani: a felt mallet on a membrane's measured modes over a kettle.
//   2026-11-04  A cathedral; swells glide instead of stepping ("it's a square swell"); bow changes
//               of 0.15-0.22 s ("50ms is too fast"); plucks set in m/s, louder ("plucks should be
//               louder"), so the low ones are no longer lost.
//   2026-11-04  Headroom (Greg: "the timpanis don't have enough head room. I'm hearing some
//               distortion"): a fortissimo hard-stick stroke peaked at +2 dBFS on its own, and the
//               toccata's climax reached -0.1 dBFS in some performances, so live play could clip.
//               A master gain per piece, a guard limiter at -1 dBFS, and the timpani's pitch glide
//               capped near its intended 17 cents (loud strokes had been reaching 48).
//   2026-11-04  Timpani overtones tuned to the harmonic series by default (Greg: "Are the timpani's
//               using our tuning system? the final timpani roll sounds a bit off"); \measured keeps
//               the real drum's.
//   2026-11-04  Mix pass (Greg: "Do a mix pass on all our pieces..."): mix.scd's equaliser on every
//               instrument, a fader per part, the rooms fed only above verbCut.
//   2026-11-04  The violins dip 2 dB at 3 kHz instead of the mix pass's 2 dB lift, and the viola's
//               lift is gone (Greg: "The high strings are kind of strident. Can we soften the tone by
//               adjusting the bowing technique? perhaps less pressure? lighter touch?"). Measured: the
//               bow's force, position and rosin do not change the edge in this model (see above).
//   2026-11-04  Con sordino (Greg: "sounds better. add con sordino"): a mute on the bridge, as the
//               change in the bridge's response from its added mass; mute: 1 on a part or a note.
//   2026-11-04  A lighter mute, 1.2 g on the violin instead of 2 (Greg: "the strings could be a little
//               less muted"): above the bridge's resonance about 6.8 dB down instead of 9.5.
//   2026-11-05  Reed stops (Greg: "more reed pipes"): \sqReedPipe, cylindrical; Cromorne 8' (Great),
//               Clarinette 8' (Swell), Dulzian 16' (Pedal), each voiced and tuned from measurements.
//   2026-11-04  An organ (Greg: "make another version of this on a church organ. The pipe sound is almost
//               the organ sound."): \sqPipe, the flute's physics as an organ's flue pipe, open or stopped,
//               one per note and stop; ~sqStops; ~sqOrganPart; piece keys roomSet and tail. Measured: pipes
//               speak D1 to D8 within about 2 cents (see \sqPipe for what it took).
//   2026-11-04  ~render.(\hirajoshi) works, and names the file after the tuning when it is not the
//               piece's own (string-quartet-2-hirajoshi.wav). A tuning as the only argument had been
//               taken for the file's path.
//   2026-11-05  A living vibrato and bow (Greg: "the viola sounds like a harmonica needs more vibrato
//               perhaps?", "seems flat"). Measured on the passacaglia's dry viola: in tune (+1 cent over
//               its held notes, the violins and cello +0.6 to +1.3), but steady as a reed: vibrato 10
//               cents peak to peak where players use 20-35 (Geringer and Allen 2004: about 24), every
//               cycle the same depth and length, full from its first cycle 0.2 s into the note; partials
//               moving under 1 dB over a held note, the level 0.2 dB. Now (measured): vibrato 22-25 cents
//               on the viola, 22-24 on the violins, 20 on the cello, growing in from 0.2 s to full by
//               about 0.75 s, each cycle a little different; carried through slurs and repeated notes;
//               the bow's speed and force wander a little. Partials over a held viola A3 now move 1.5-3
//               dB, the level 0.5 dB. Pitch unchanged, and the same with the vibrato off (+1.7 cents).
//   2026-11-06  A statistical body (Greg: "it sounds like it's going through a resonator", "could we add brilliance?
//               It sounds a little too muted", then "that sounded amazing", "I love it"). The 17 in-phase modes, the
//               viola and cello the violin scaled, left regular notches every 300-400 Hz below 3 kHz, and above them
//               only their skirts. Now the signature modes, then modes at a plate's density with mixed signs: 149 on
//               the violin, 164 on the viola, 206 on the cello (see bodyModes). The viola has its own signature modes.
//               Measured on the passacaglia's dry parts, against the old body, third-octave: the viola +6 to +7.6 dB
//               from 3 to 12 kHz, the violin +4.5 at 3-5 kHz, the cello +4 to +6.6 at 3-5 kHz; below 1 kHz within
//               about 2 dB, but for the viola's new modes. Levels trimmed to hold each part's RMS. About 8% slower
//               (the passacaglia at 2.02 times real time against 2.18). The high notes' stridency, which the violins
//               had before the mute, has not come back in any measurement here, but that was by ear (see the History).
//   2026-11-06  The bow arm pulses (Greg: "Put a sine on the bow speed. Humans can't bow perfectly", "at about 6 Hz",
//               "The player should also be simulating pitch by finger-wiggle"). A sine of 12% either way on the bow's speed
//               at about 6 Hz, and the finger's vibrato up to 5.8-6.2 Hz from 5.0-5.6. Each player has their own rate
//               and phase: the parts' synths all start together, and identical sines would throb like a tremolo. Measured
//               on the passacaglia's dry parts, held notes: pitch wiggle 6.0-6.3 Hz at the same depth (21-29 cents peak
//               to peak), level pulse 5.7-6.2 Hz, 3.0-3.7 dB peak to peak (it was 1.4-2.3, from the vibrato alone). The string
//               speaks as cleanly as before (harmonicity unchanged), and the whole pieces' RMS moved at most 0.4 dB.
//   2026-11-06  A stereo sway (Greg: "a quick back and forth pan on a sine wave", "perhaps a swung sine wave", "perhaps
//               it's own unique contribution"): ~mixSway on the strings and flute, each instrument its own rate, swing and depth,
//               each player their own rate and phase. ~sway.() switches it. Not the timpani or the organ's pipes. Measured on
//               the dry parts: violin 4.7 Hz, 0.19 either way; viola 4.3, 0.24; cello 3.2, 0.15; flute 5.1, 0.19. Swing as set,
//               within 0.02. A swung sine's mean is not zero, which moved parts 0.015-0.045 off their seats, so it is removed.
//   2026-11-07  The double bass (Greg: "can we add a double bass?"), its body from Askenfelt 1982.
//   2026-11-28  Renders run side by side: the SynthDef folder and the score file carry the process id. UniqueID
//               starts at 1000 in every sclang, so two renders started in the same second had shared one
//               folder and one score file (Score's own temp_oscscore<n>, the same n in every process) and
//               overwrote each other mid-render. done now gets scsynth's exit status, and a failed render says so
//               instead of printing "rendered". The audio is unchanged.
//   2026-11-28  The flute comment: this model reaches the twelfth before the octave; a real flute usually
//               reaches the octave first, so the comment no longer says "as a flute does".
//   2026-11-28  Comments: the contact pulses are Env.sine's raised cosine (a Hann window), not a half sine as
//               they had said; the sound is unchanged.
//   2026-11-28  The small hall's comment, which said its last steps twice, says them once.
//   2026-11-28  The header: the feedback delay network is the cathedral only (the hall is FreeVerb2), and
//               more pieces than the three quartets load this file. Comments: plate is the average spacing of
//               the drawn modes, and the cathedral's Sabine volume is not ~sqNave's.
//   2026-11-28  The headroom comments no longer claim a -6 dBFS peak, which the final renders do not show.
//   2026-11-28  bowChange's range includes the double bass's 0.28 s.
//   2026-11-29  Comments checked line by line against the code and corrected where they disagreed (what the code
//               reads and plays, mode counts, from 149 on the violin, ring times, where the eq and the loss filter
//               apply, the sniff's physics). Two 2026-11-28 entries above need correcting too: done sees a crash
//               as 0 unless tools/render.scd or tools/solo.scd runs scsynth under its shell (or a film score has
//               set that up earlier in the IDE session), and plate is the spacing only where modes are sparse
//               (above that, overlap sets it). The sound is unchanged.
//   2026-11-29  The bowed-expression list says bowRate and bowPulse are fixed, as the code has them.

(
// The mixing desk's equaliser (mix.scd), beside this file.
var mixFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "mix.scd" }.detect { |path| File.exists(path) };
// The drum kit (drum-kit.scd), the same way.
var kitFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "drum-kit.scd" }.detect { |path| File.exists(path) };
// The pedal steel (pedal-steel.scd), the same way.
var steelFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "pedal-steel.scd" }.detect { |path| File.exists(path) };
// The ukulele (ukulele.scd), the same way.
var ukeFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "ukulele.scd" }.detect { |path| File.exists(path) };
// The true banjo (banjo.scd), the same way.
var banjoFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "banjo.scd" }.detect { |path| File.exists(path) };
// The chickens (chickens.scd), the same way.
var chickenFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "chickens.scd" }.detect { |path| File.exists(path) };

// ---- The instruments ----------------------------------------------------------------------

// A body's modes: [Hz, seconds to -60 dB, gain]. The low ones, the signature modes a player knows an
// instrument by, are listed: A0 (air), then the corpus modes around B1. Above them a wooden box has far more
// modes than anyone could list, and no two instruments agree on them, so they are drawn at random, the same
// draw every time (seed), and only their statistics are set. What each statistic does:
//   plate     Hz between modes, on average: each mode is moved up to 40% of its spacing either way. A plate's modes are about evenly dense at all frequencies, n = (A / 2) sqrt(rho h / D),
//             and near the bridge hill a violin's plates have about the density of flat ones (Woodhouse 2005). Spruce
//             over maple comes to a mode every 42 Hz or so on the violin; the viola's and cello's are scaled by area.
//   q         30. Woodhouse's model uses 50, typical published values run 30-50; the lower end rings less.
//   overlap   above where modes overlap the ear cannot hear them apart, so spacing never falls below a mode per
//             half a bandwidth (f / (2 q)). This keeps a body to 149-240 modes (149 on the violin, 240 on the double bass).
//   envelope  [Hz, dB] the power the body radiates, whatever the density and the decay: a resonator's energy
//             goes as gain squared times its decay, so a mode's gain is the envelope times sqrt(spacing / t60).
//             Set from the 17-mode body this replaced, measured, then lifted (see the History).
//   signs     mixed. What reaches the air is the mode's motion at the bridge times how it radiates, and that has
//             either sign (at the bridge alone they are all positive). All-positive modes leave a notch between every
//             two neighbours, and their skirts add up into a smooth false top above the last mode.
//   seed      of the first 80 draws, the nearest its envelope: within 2.5 dB in every third-octave band.
var bodyModes = { |signature, from, to, plate, envelope, seed|
    var q = 30, overlap = 2;
    var dbAt = Env(envelope.flop[1], envelope.flop[0].log2.differentiate.drop(1));
    var saved = thisThread.randData, modes = signature, x = from;
    thisThread.randSeed = seed;
    while { x < to } {
        var spacing = max(plate, x / (q * overlap));
        var f = x + (spacing * 0.4.rand2), t60 = 2.2 * q / f;
        var gain = dbAt.at(f.log2 - envelope[0][0].log2).dbamp * 0.04 * (spacing / t60).sqrt;
        modes = modes.add([f, t60, gain * rrand(0.7, 1.3) * [-1, 1].choose]);
        x = x + spacing;
    };
    thisThread.randData = saved;
    modes
};
// Violin: A0, CBR, B1-, B1+, rounded from typical published measurements. The top is lifted only a little: the
// high notes' harmonics land on it (see "What the bow does not do" above).
var violinBody = bodyModes.([[275, 0.12, 1.0], [405, 0.08, 0.5], [460, 0.10, 0.9], [540, 0.10, 1.0]], 600, 13000, 42,
    [[600, -10.5], [800, -13], [1000, -14], [1600, -14.5], [2000, -13.5], [2500, -12], [3150, -14.5], [4000, -17],
     [5000, -19.5], [6300, -22], [8000, -25.5], [10000, -29], [12500, -32.5]], 15);
// Viola: its air mode near B-flat (230) and main corpus modes near F (350) and A (440), a maker's figures,
// lower than the violin's for its size. The viola is not a scaled violin: its body is too small for its strings.
var violaBody = bodyModes.([[230, 0.14, 1.0], [350, 0.10, 0.9], [440, 0.09, 1.0]], 500, 13000, 32,
    [[500, -10], [800, -12], [1000, -12], [1600, -10.5], [2000, -9], [2500, -9.5], [3150, -11.5], [4000, -14],
     [5000, -16.5], [6300, -19.5], [8000, -23], [10000, -27], [12500, -31]], 77);
// Cello: the violin's signature modes scaled down, keeping their Qs.
var celloBody = bodyModes.([[115.5, 0.286, 1.0], [170, 0.19, 0.5], [193, 0.238, 0.9], [227, 0.238, 1.0]], 300, 13000, 15,
    [[300, -3.5], [630, -6], [800, -7.5], [1000, -5], [1250, -7], [1600, -10], [2000, -12], [2500, -14], [3150, -16.5],
     [4000, -18.5], [5000, -21], [6300, -23], [8000, -25.5], [10000, -28.5], [12500, -31.5]], 79);

// Double bass: the figures are Askenfelt, "Eigenmodes and tone quality of the double bass" (STL-QPSR 23, 1982). The air mode A0 near 62 Hz (65 on a typical bass, 60 on a fine
// one), the first top mode T1 with the corpus modes C3 and C4 in one prominent peak near 100 Hz, then almost equally high and equally spaced plate modes from 150 to 400 Hz, and
// the bridge's humps above 400 Hz. Qs are the cello's. The box is small for its notes: below A0 it hardly radiates, so the lowest notes' fundamentals are weak and their
// harmonics carry the pitch, as he measured. Assumed, not measured (DMV-045): the plate spacing, scaled by area from the cello, and the envelope above 400 Hz.
var bassBody = bodyModes.([[62, 0.53, 1.0], [98, 0.47, 0.8], [104, 0.44, 0.9], [112, 0.41, 0.7]], 150, 13000, 9,
    [[150, -3], [300, -4], [400, -6], [680, -7], [900, -7.5], [1150, -9], [1600, -11], [2000, -14], [2500, -17], [3150, -20], [4000, -23],
     [5000, -26], [6300, -29], [8000, -32.5], [10000, -36], [12500, -40]], 56);

// bridge: the bridge's main (rocking) resonance, Hz and Q, and its effective mass at the strings, kg;
// muteMass: the mute's, kg: a light one, 1.2 g on the violin (a wire mute is about 1 g, a rubber one
// about 2 g; heavier veils more). Assumed, not measured: the
// resonance set where these bodies' bridge hill sits, the masses typical published figures.
// Per instrument. z: the string's impedance, kg/s. force: bow force at 0.1 m/s; it scales with
// bow speed, which keeps the bow inside the playable window. bowChange: seconds for the bow to
// slow, turn and speed up again. pluckAmp: the pluck's string velocity in m/s, set so a
// pizzicato starts about 2 dB above the same note bowed. level: the body's output gain, measured
// so each part plays at about -30 dBFS RMS on its own, dry; the cathedral adds the rest (the
// cello's heavier string and bigger, longer-ringing body need far less).
if(mixFile.isNil) { "mix.scd not found beside string-engine.scd".error } { mixFile.load };

// eq: each instrument's settings on the mixing desk (mix.scd), after its model; a part may add
// its own (part[\eq]). Each high-passes just under its lowest note; the strings and the drums also
// dip where they pile up on the others in the low mids (the flute does not): the violins and viola
// at 250-320 Hz, where their lowest strings and the bodies' air resonance (A0: ~275 Hz on the
// violin, 230 on the viola) sit on the cello and the drums. The cello keeps its low end, and the
// drums give way around 300 Hz to the viola. The violins dip 2 dB at 3 kHz, on their bodies'
// bridge hill, where the high notes turn strident. Set by measurement, not by ear
// (2026-11-04, see the History).
~sqInstruments = (
    violin: (z: 0.25, t60Low: 1.8, t60High: 0.25, force: 0.25, muS: 0.8, muD: 0.3, v0: 0.1, grit: 0.02,
             vibRate: 6.2, vibDepth: 0.0075, bowChange: 0.15, pluckAmp: 6.8, pluckWidth: 0.0006, level: 0.0106,
             body: violinBody, bridge: (freq: 2600, q: 2, mass: 0.001), muteMass: 0.0012,
             sway: (rate: 4.7, swing: 0.6, depth: 0.2),
             eq: (lowCut: 180, mudFreq: 320, mudGain: -3, presFreq: 3000, presGain: -2)),
    viola:  (z: 0.35, t60Low: 2.0, t60High: 0.28, force: 0.35, muS: 0.8, muD: 0.3, v0: 0.1, grit: 0.02,
             vibRate: 6.0, vibDepth: 0.007, bowChange: 0.18, pluckAmp: 6.3, pluckWidth: 0.0007, level: 0.0097,
             body: violaBody, bridge: (freq: 2200, q: 2, mass: 0.0014), muteMass: 0.0015,
             sway: (rate: 4.1, swing: 0.64, depth: 0.25),
             eq: (lowCut: 120, mudFreq: 260, mudGain: -3)),
    cello:  (z: 0.9, t60Low: 3.0, t60High: 0.35, force: 0.9, muS: 0.8, muD: 0.3, v0: 0.1, grit: 0.02,
             vibRate: 5.8, vibDepth: 0.0056, bowChange: 0.22, pluckAmp: 4.5, pluckWidth: 0.0009, level: 0.00124,
             body: celloBody, bridge: (freq: 1100, q: 2, mass: 0.004), muteMass: 0.005,
             sway: (rate: 3.3, swing: 0.58, depth: 0.15),
             eq: (lowCut: 55, mudFreq: 350, mudGain: -2, mudQ: 1.2, presFreq: 2000, presGain: 1)),
    // The double bass: four strings in fourths, E1 A1 D2 G2, some 1.06 m long. z from tension about 270 N over the strings' weights. Assumed: the rest, scaled from the cello.
    doubleBass: (z: 2.0, t60Low: 4.0, t60High: 0.5, force: 2.0, muS: 0.8, muD: 0.3, v0: 0.1, grit: 0.02,
             vibRate: 5.2, vibDepth: 0.005, bowChange: 0.28, pluckAmp: 3.8, pluckWidth: 0.0016, level: 0.0006,
             body: bassBody, bridge: (freq: 800, q: 2, mass: 0.012), muteMass: 0.012,
             sway: (rate: 2.9, swing: 0.56, depth: 0.12),
             eq: (lowCut: 32, mudFreq: 300, mudGain: -1.5, mudQ: 1.2)),
    // The flute: a jet of breath driving an air column open at both ends (see \sqFlute below).
    // pressure: blowing pressure in Pa at dynamic 0 and how much more at 1. lipRatio: the jet's
    // travel time over the edge as a fraction of the period, which the player keeps (0.9 speaks
    // the fundamental). aim: how far the jet is aimed into the tube, in jet half-widths (sets the
    // even harmonics). noise: breath turbulence (0.8 is about 38 dB under the tone). tune: cents
    // that correct for the jet pulling the pitch sharp (measured). vibDepth: breath vibrato, as a
    // fraction of the pressure. level: measured against the strings.
    flute:  (kind: \wind, pressure: [400, 600], lipRatio: 0.9, lipFollow: 0.8, aim: 0.7, noise: 0.8,
             radius: 0.0095, tune: -29, vibRate: 5.0, vibDepth: 0.06, level: 0.43,
             sway: (rate: 5.3, swing: 0.62, depth: 0.2), eq: (lowCut: 250, airFreq: 6000, airGain: 1.5)),
    // The organ: flue pipes on a steady wind, one pipe per note and rank (see \sqPipe and ~sqStops
    // below). wind: Pa (church organs blow about 70-100 mm of water, 700-1000 Pa). noise: the wind's
    // turbulence at the mouth. level: a pipe's level at 0 dB, before its stop's.
    organ:  (kind: \organ, wind: 800, noise: 0.3, level: 0.2),
    // The cathedral's people (see ~sqAmbienceEvents): each sound's level at refDist (5 m), and how much
    // of it feeds the reverberant field, the same wherever it is.
    people: (sqStep: 0.016, sqShuffle: 0.075, sqCough: 0.65, sqSniff: 0.1, sqClap: 0.025, send: 0.3),
    // Timpani: a membrane over a kettle, struck by a felt mallet (see \sqTimpani below).
    // modes: [m, n, Bessel zero j_mn, frequency over the (1,1) mode, seconds to -60 dB, radiation
    // weight]. Measured (Rossing): the pitch modes (1,1) (2,1) (3,1) (4,1) at 1.00 1.50 1.98 2.44, the
    // air loading pulling them toward 2:3:4:5; their decay times relative to one another (45, 73, 91
    // and 84 percent); the (0,1) mode the one partial below the principal, radiating strongly and
    // dying fast. Estimated: the other modes' frequencies, from the ideal membrane's Bessel zeros with
    // an air-loading correction fitted to the four measured ratios (it matches them within 2-4
    // percent); the overall ring time; the radiation weights. radius: where the mallet lands, as a
    // fraction of the head's radius (0.75: a quarter of the way in from the rim, as players do; 0 is
    // the centre, a thud). mallets: contact time in seconds at a mezzo-forte stroke; it shortens as
    // the stroke gets harder (Hertz contact, ~ velocity^-0.2). glide: cents a big stroke starts sharp
    // (the head stretched by its own motion), at the peak of a fortissimo stroke with the general
    // mallet; glideRef is that stroke's motion (measured). The glide grows as the square of the
    // motion, up to 1.5 times glide, and falls as the drum decays (measured: mezzo-forte 4 cents,
    // fortissimo 17, the hardest stroke 20). level: measured, a mezzo-forte stroke at about -24 dBFS
    // for its first half second, before the master gain. rollGain: a roll's strokes are
    // lighter than a single stroke at the same dynamic, as a timpanist plays them: sixteen strokes a
    // second, each ringing for seconds, would otherwise pile up about 10 dB louder (measured).
    // overtones: \tuned puts the (m,1) modes on the harmonic series: the (m,1) mode at (m + 1) / 2
    // times the note (3/2, 2, 5/2, 3, 7/2), harmonics 2 to 7 of the octave below, as a maker tunes a
    // bar's overtones by undercutting it. The drum then sits in the piece's tuning beside the
    // strings, whose partials are harmonic. \measured keeps a real kettledrum's: its octave 17 cents
    // flat, its tenth and twelfth 42-47 cents flat. The tuned note, the (1,1) mode, radiates best and
    // so dies first (33 dB down after a second, the octave only 17, from the ring times below), so what
    // rings on, above all in a roll, is those flat overtones: against the strings the drum sounds flat
    // and sour (measured).
    timpani: (kind: \drum, radius: 0.75, mallet: \general, overtones: \tuned, rollRate: 16, rollGain: 0.32, glide: 17, glideRef: 3.2, level: 0.14,
              // lows up and highs down on the drums' own channel too (Greg: "yes, and the timpanis"), on
              // top of each piece's master EQ
              eq: (lowCut: 40, mudFreq: 300, mudGain: -4, mudQ: 0.8, eqLowFreq: 200, eqLowGain: 4, eqHighFreq: 2500, eqHighGain: -8),
              mallets: (soft: 0.004, general: 0.0025, hard: 0.0012, wood: 0.0005),
              modes: [
                  [0, 1, 2.4048, 0.80, 0.35, 1.0], [1, 1, 3.8317, 1.00, 1.8, 0.9], [2, 1, 5.1356, 1.50, 2.9, 0.8],
                  [0, 2, 5.5201, 1.70, 0.5, 1.0],  [3, 1, 6.3802, 1.98, 3.6, 0.8], [1, 2, 7.0156, 2.25, 0.8, 0.7],
                  [4, 1, 7.5883, 2.44, 3.4, 0.7],  [2, 2, 8.4172, 2.85, 0.7, 0.6], [5, 1, 8.7715, 2.92, 3.0, 0.6],
                  [0, 3, 8.6537, 3.05, 0.4, 0.8],  [6, 1, 9.9361, 3.40, 2.5, 0.5], [3, 2, 9.7610, 3.45, 0.6, 0.5]
              ])
);

// How strongly a point force at fraction rho of the radius drives each membrane mode: the mode's
// normalised shape there, J_m(j_mn rho) / (|J_(m+1)(j_mn)| / sqrt 2), times its radiation weight.
~sqBesselJ = { |m, x|
    var sum = 0, term = (x / 2) ** m / m.factorial;
    40.do { |k| sum = sum + term; term = term.neg * (x / 2).squared / ((k + 1) * (k + 1 + m)) };
    sum
};
~sqDrumAmps = { |modes, rho|
    modes.collect { |md| (~sqBesselJ.(md[0], md[2] * rho) / (~sqBesselJ.(md[0] + 1, md[2]).abs / 2.sqrt)).abs * md[5] }
};

// Organ stops. Each is a rank of pipes: kind \open or \stopped (closed at the top: an octave lower
// for its length, odd harmonics only); scale, the pipes' width against a principal's (normal scale:
// 155.5 mm across at C 8', halving every 16 semitones); ranks, the pitches it sounds as multiples of
// the key's (8' 1, 16' 0.5, 4' 2, 2' 4; a mixture several); db, its level. A rank that would sound
// above `ceiling` Hz breaks back by octaves, as builders lay out mixtures; wide pipes stop speaking
// near 2 kHz (measured), so the flutes break back lower.
~sqStops = (
    subbass16:    (kind: \stopped, scale: 1.3, ranks: [0.5], db: 0),
    principal16:  (kind: \open, scale: 1, ranks: [0.5], db: -2),
    octave8:      (kind: \open, scale: 1, ranks: [1], db: -2),
    choralbass4:  (kind: \open, scale: 1, ranks: [2], db: -5),
    pedalMixture: (kind: \open, scale: 1, ranks: [3, 4], db: -9),
    principal8:   (kind: \open, scale: 1, ranks: [1], db: 0),
    flute8:       (kind: \open, scale: 1.5, ranks: [1], db: -1, ceiling: 1700),
    octave4:      (kind: \open, scale: 1, ranks: [2], db: -3),
    superoctave2: (kind: \open, scale: 1, ranks: [4], db: -4),
    mixture:      (kind: \open, scale: 1, ranks: [6, 8, 12, 16], db: -6),
    gedackt8:     (kind: \stopped, scale: 1.3, ranks: [1], db: -3),
    gamba8:       (kind: \open, scale: 0.7, ranks: [1], db: -5),
    flute4:       (kind: \open, scale: 1.5, ranks: [2], db: -5, ceiling: 1700),
    principal4:   (kind: \open, scale: 1, ranks: [2], db: -5),
    // Reeds (cylindrical: a reed at a closed end, so the odd harmonics; see \sqReedPipe). wind: the reed's
    // blowing pressure as a share of what closes it. tuneRow and rmsRow: measured on the model (2026-11-05)
    // at ~sqReedHz, the cents each pipe sounds sharp and its RMS (dB); worked out per pipe between them.
    cromorne8:    (kind: \reed, scale: 0.35, wind: 0.8, ranks: [1], db: -4, ceiling: 2400,
                   tuneRow: [14.7, 15.9, 17.3, 18.4, 20.5, 23.4, 25.7], rmsRow: [-5.5, -6.0, -6.6, -7.3, -8.3, -9.7, -11.1]),
    clarinet8:    (kind: \reed, scale: 0.5, wind: 0.7, ranks: [1], db: -5, ceiling: 2400,
                   tuneRow: [16.9, 17.1, 18.8, 20.6, 22.0, 24.2, 26.3], rmsRow: [-5.9, -6.2, -6.6, -7.2, -7.9, -8.8, -9.9]),
    dulzian16:    (kind: \reed, scale: 0.7, wind: 0.8, ranks: [0.5], db: -3, ceiling: 2400,
                   tuneRow: [16.7, 18.4, 20.2, 22.1, 22.9, 24.0, 26.2], rmsRow: [-4.5, -4.7, -5.1, -5.7, -6.3, -7.0, -8.0])
);
~sqReedHz = [36.7, 73.4, 146.8, 293.7, 587.3, 1174.7, 2349.3];
// A stop's measured row, worked out at frequency f (in octaves between the measured pitches).
~sqReedRow = { |row, f| row.blendAt(~sqReedHz.collect(_.log2).indexInBetween(f.log2).clip(0, ~sqReedHz.size - 1)) };
~sqPipeCeiling = 4800;
// The organ is a permanent installation in the cathedral (Greg, DMV-048): one instrument, its stops
// on three divisions, which every piece plays as an organist plays the church's organ. A piece chooses
// a part's division and its registration, never the stops themselves. pan and width: where the
// division stands, and how far its chest's C and C# sides reach left and right (the pedal towers
// widest, the Swell behind the Great).
// eq: the division's own general equaliser (mix.scd, ~mixEQ3), on the division's bus before the room;
// a piece may add to it (organEQ: (great: (eqMidGain: -2))). Flat as installed.
~sqOrgan = (
    pedal: (stops: [\subbass16, \principal16, \octave8, \choralbass4, \pedalMixture, \dulzian16], pan: 0, width: 0.7, eq: ()),
    great: (stops: [\principal8, \flute8, \octave4, \superoctave2, \mixture, \cromorne8], pan: 0, width: 0.35, eq: ()),
    swell: (stops: [\gedackt8, \gamba8, \flute4, \principal4, \clarinet8], pan: 0, width: 0.2, eq: ())
);
// A pipe's width: a principal's at normal scale, times the stop's scale.
~sqPipeRadius = { |f, scale| 0.0778 * scale * ((f / 65.41) ** -0.75) };
// The jet pulls a pipe sharp, by cents measured on this model (2026-11-04, D1 to D8): open pipes
// about 24.2 + 2 x scale, stopped ones 1.7 + 3.6 x (73.4 / f). Corrected, they sound within about
// 2 cents of the note.
~sqPipeTune = { |f, stop|
    switch(stop[\kind],
        \reed, { ~sqReedRow.(stop[\tuneRow], f).neg },
        \stopped, { (1.7 + (3.6 * (73.4 / f))).neg },
        { (24.2 + (2 * stop[\scale])).neg })
};
// The voicer's regulation: each pipe's gain so a rank sounds even across the compass. Measured
// steady RMS (dB) of single pipes at these pitches, for each kind and scale.
~sqPipeVoicing = (
    hz: [36.7, 55, 73.4, 110, 146.8, 220.2, 293.7, 440.5, 587.3, 881, 1174.7, 1762, 2349.3, 3524, 4698.6],
    open: [
        [0.7, [-7.8, -5.8, -4.6, -4.7, -5.3, -6.5, -7.3, -8.1, -7.6, -7.9, -8.2, -9.1, -9.9, -11.3, -12.6]],
        [1.0, [-9.0, -6.4, -6.0, -6.5, -7.4, -8.7, -9.6, -11.0, -12.0, -11.2, -10.9, -12.0, -13.2, -15.5, -17.9]],
        [1.5, [-11.0, -9.5, -9.6, -10.6, -11.6, -13.0, -14.1, -15.6, -16.8, -18.7, -20.0, -22.7, -22.7, -22.7, -22.7]]
    ],
    stopped: [[1.3, [0.6, 1.5, 1.2, 0.1, -0.9, -2.4, -3.5, -5.0, -6.1, -7.6, -7.9, -9.4, -10.8, -13.2, -15.7]]]
);
~sqPipeGain = { |f, stop|
    var v = ~sqPipeVoicing;
    if(stop[\kind] == \reed) { (-10 - ~sqReedRow.(stop[\rmsRow], f)).dbamp } { ~sqFlueGain.(f, stop) }
};
~sqFlueGain = { |f, stop|
    var v = ~sqPipeVoicing, table = v[stop[\kind]], i = v[\hz].collect(_.log2).indexInBetween(f.log2).clip(0, v[\hz].size - 1);
    var row = table.minItem { |r| (r[0] - stop[\scale]).abs }[1];
    (-10 - row.blendAt(i)).dbamp                           // every pipe to about -10 dB RMS on its own
};

// How a dynamic from 0 (pp) to 1 (ff) is bowed: faster, harder in proportion, nearer the bridge.
~sqBowing = { |inst, dyn|
    var speed = 0.05 + (0.3 * dyn);
    [speed, inst[\force] * (speed / 0.1), 0.14 - (0.06 * dyn)]   // speed m/s, force N, pos
};

~sqRoom = \cathedral;            // the room when a piece does not choose
~sqMaster = 0.5;                 // the master gain when a piece does not choose (6 dB down)
~sqVerbCut = 180;                // Hz: the rooms hear only what is above this (verbCut in a piece)
// An instrument's mixing-desk settings, with the part's own on top, as s_new arguments.
~sqEQ = { |inst, part| ~mixArgs.((inst[\eq] ? ()) ++ (part[\eq] ? ())) };

// ---- Sound --------------------------------------------------------------------------------

// The string. Its controls are the expression parameters described at the top.
// Con sordino: a mute clamped on the bridge adds its mass to the bridge's, so the bridge's main
// resonance falls by the square root of the mass ratio, and above it the bridge passes less, by the
// mass ratio itself: the veiled, slightly nasal sound of a muted string. As a filter on the bridge
// force before the body: the muted bridge's response over the open bridge's, each a resonance of
// the same Q (prewarped bilinear transform). With the mute off it is exactly 1. `on` glides from
// 0 to 1 as the mute goes on. Not modelled: the mute's small change to the string's own damping.
~sqMute = { |x, on, inst|
    var br = inst[\bridge], m = br[\mass], q = br[\q];
    var u0 = tan(pi * br[\freq] * SampleDur.ir);
    var u1 = tan(pi * br[\freq] * (m / (m + (on * inst[\muteMass]))).sqrt * SampleDur.ir);
    var g = u1.squared / u0.squared;
    var n0 = 1 + (u0 / q) + u0.squared, n1 = 2 * (u0.squared - 1), n2 = 1 - (u0 / q) + u0.squared;
    var d0 = 1 + (u1 / q) + u1.squared, d1 = 2 * (u1.squared - 1), d2 = 1 - (u1 / q) + u1.squared;
    SOS.ar(x, g * n0 / d0, g * n1 / d0, g * n2 / d0, d1.neg / d0, d2.neg / d0)
};

// ---- The cathedral's people: footsteps, shuffling, coughs, sniffs ---------------------------
// The nave, for placing sounds in it, in metres: x across (0 the middle), y along it (0 the west door,
// the altar at the east end), z up. Stone, reflecting 0.9 of a sound's pressure. The listener sits in
// the nave facing the altar. refDist: the distance at which a sound has its own level (as 1 / distance
// beyond it). Assumed, not measured: a large Gothic nave's size; the stone's reflection.
~sqNave = (width: 30, length: 100, height: 30, listener: [0, 35, 1.2], reflect: 0.9, refDist: 5);
// How a sound at pos = [x, y, z] reaches the listener: directly, and off the two side walls, the west
// and east walls and the vault (first reflections, as image sources), each as [delays s, gains, pans,
// air cutoffs Hz]. The air absorbs about 0.1 dB a metre at 8 kHz (20 C, half humidity): a low-pass that
// loses that much at 8 kHz over the path. Pan is the sine of the angle from straight ahead.
~sqPlace = { |pos|
    var n = ~sqNave, l = n[\listener], w = n[\width] / 2;
    var images = [
        [pos, 1],
        [[(2 * w.neg) - pos[0], pos[1], pos[2]], n[\reflect]],
        [[(2 * w) - pos[0], pos[1], pos[2]], n[\reflect]],
        [[pos[0], pos[1].neg, pos[2]], n[\reflect]],
        [[pos[0], (2 * n[\length]) - pos[1], pos[2]], n[\reflect]],
        [[pos[0], pos[1], (2 * n[\height]) - pos[2]], n[\reflect]]
    ];
    images.collect { |im|
        var d = im[0] - l, dist = d.squared.sum.sqrt.max(0.5), across = (d[0].squared + d[1].squared).sqrt.max(0.01);
        [dist / 343.4, im[1] * n[\refDist] / dist, d[0] / across, (8000 / ((10 ** (0.01 * dist)) - 1).sqrt).clip(200, 18000)]
    }.flop
};
// Inside a person's SynthDef: the sound, heard over its six paths, and its share of the reverberant
// field (sent when its direct sound arrives). The longest path in this nave is about 0.47 s (a step
// near the west door, off the east wall), so the delays hold 0.6 s. It frees itself once the last
// reflection has passed.
~sqSpread = { |src, dur|
    var delays = \delays.kr(0 ! 6), gains = \gains.kr(0 ! 6), pans = \pans.kr(0 ! 6), air = \air.kr(18000 ! 6);
    var level = \level.kr(0.1);
    var paths = 6.collect { |k| DelayN.ar(src, 0.6, delays[k]) };
    var heard = Mix.fill(6, { |k| Pan2.ar(LPF.ar(paths[k], air[k]), pans[k], gains[k]) });
    Out.ar(\out.kr(0), heard * level);
    Out.ar(\wetOut.kr(0), (paths[0] * \send.kr(0.3) * level) ! 2);
    Line.kr(0, 0, dur + 0.8, doneAction: Done.freeSelf);
};

~sqDefs = [
    SynthDef(\sqString, { |out = 0, freq = 440, pos = 0.12, z = 0.25, speed = 0, force = 0, ramp = 0.15,
            muS = 0.8, muD = 0.3, v0 = 0.1, grit = 0.02, t60Low = 2, t60High = 0.3,
            vibRate = 5.5, vibDepth = 0, t_pluck = 0, pluckAmp = 1, pluckWidth = 0.0006, fglide = 0|
        // The left hand's vibrato, centred on the note. It grows in over about half a second (an S-shaped
        // rise, two lags in a row) and stops quickly when the finger moves. No hand keeps it even: the
        // depth wanders vibDrift either way about once a second, and the rate vibWander about 1.5 times a
        // second. Each player has their own rate and phase, so the parts never pulse together. Assumed: the
        // wanders; measured on players: rate 5.5-6 Hz, 20-35 cents peak to peak.
        var vd = Lag2UD.kr(vibDepth, 0.7, 0.15) * (1 + (\vibDrift.ir(0.18) * LFNoise2.kr(0.8)));
        var vr = vibRate * Rand(0.96, 1.04) * (1 + (\vibWander.ir(0.07) * LFNoise2.kr(1.5)));
        var f = Lag.kr(VarLag.kr(freq, fglide), 0.004)           // the finger moves, or slides (fglide s)
            * (1 + (vd * SinOsc.kr(vr, Rand(0, 2pi))));
        // Bow speed, force and contact point glide to each new value over `ramp` seconds: a bow
        // change (the bow slows, turns and speeds up again), or the length of a swell. No arm holds
        // the bow perfectly steady (Greg: "Humans can't bow perfectly"). Its speed pulses, a sine of
        // bowPulse either way at about bowRate Hz, each player at their own rate and phase; and its speed
        // wanders by bowWobble and its force by 1.5 times that, slowly, so a held note's level and colour
        // breathe a little. Assumed: all of these amounts.
        var wob = \bowWobble.ir(0.04);
        var pulse = \bowPulse.ir(0.12)
            * SinOsc.kr(\bowRate.ir(6) * Rand(0.96, 1.04) * (1 + (0.07 * LFNoise2.kr(1.3))), Rand(0, 2pi));
        var p = VarLag.kr(pos, ramp);
        var vb = VarLag.ar(K2A.ar(speed), ramp) * (1 + (wob * LFNoise2.kr(2.3)) + pulse);
        var k = VarLag.kr(force, ramp) * (1 + (1.5 * wob * LFNoise2.kr(1.7))) / (2 * z);
        // Losses: -g (1 - a) / (1 - a z^-1) at the bridge, from the two ring times.
        var period = 1 / f;
        var gLow = 10 ** (-3 * period / t60Low);
        var r = (10 ** (-3 * period / t60High)) / gLow;
        var c = cos(2pi * 4000 * SampleDur.ir);
        var bq = (2 - (2 * r.squared * c)) / (r.squared - 1);
        var a = ((bq.neg - (bq.squared - 4).max(0).sqrt) / 2).clip(0, 0.99);
        var w = 2pi * f * SampleDur.ir;
        var pd = atan2(a * sin(w), 1 - (a * cos(w))) / w;
        var d = (SampleRate.ir / f) - 2 - pd;
        var bridgeLen = (d * p).max(1) * SampleDur.ir;
        var neckLen = (d * (1 - p)).max(1) * SampleDur.ir;
        var muSn = muS * (1 + (grit * LFNoise1.ar(3000)));                   // rosin grain
        var fb = LocalIn.ar(2);
        var bridgeRefl = OnePole.ar(fb[1], a) * gLow.neg;
        var nutRefl = fb[0].neg;
        var big = vb - (bridgeRefl + nutRefl);   // the slip if the bow pressed with no force
        var mag = big.abs, sgn = big.sign;
        var stick = mag <= (k * muSn);
        var bb = v0 - mag + (k * muD);
        var x = (bb.neg + (bb.squared + (4 * v0 * (mag - (k * muSn)))).max(0).sqrt) / 2;
        var bowV = (stick * big) + ((1 - stick) * (big - (sgn * x)));
        // Pizzicato: the finger lets go, a pulse of string velocity pluckAmp m/s high at any pitch.
        // The one-pole gives a pluck's 1/n fall above the fundamental.
        var pc = exp(-2pi * f * SampleDur.ir);
        var pluckV = OnePole.ar(EnvGen.ar(Env.sine(pluckWidth), t_pluck), pc) / (1 - pc)
            / (0.6366 * pluckWidth * SampleRate.ir) * pluckAmp;
        var newV = bowV + pluckV;
        var neckOut = DelayC.ar(bridgeRefl + newV, 0.05, neckLen);
        var bridgeOut = DelayC.ar(nutRefl + newV, 0.05, bridgeLen);
        LocalOut.ar([neckOut, bridgeOut]);
        Out.ar(out, LeakDC.ar(bridgeOut * z));                               // force on the bridge, N
    }),
    // The flute. The exciter is the jet: breath at pressure p leaves the lips at U = sqrt(2p / rho)
    // (Bernoulli) and crosses to the edge of the mouth hole in tau seconds. The sound in the tube
    // deflects it; tau later the edge splits it, and the share U tanh(deflection - aim) going in
    // drives the tube, with turbulence. The resonator is the air column, open at both ends: the
    // wave inverts at each, so the round trip keeps its sign, and every harmonic is a resonance.
    // Per round trip it loses e^(-2 alpha L) to the walls (alpha = 2.99e-5 sqrt(f) / a per metre, a
    // the bore's radius) and about e^(-(ka)^2) to radiation at the two open ends, the same loss
    // filter as the strings. Measured on this model: too soft (150-300 Pa) does not speak; the jet
    // crossing in 0.9 of a period speaks the fundamental; blow harder with the lip still and it
    // jumps to the twelfth and then overblows to the octave (a real flute usually reaches the octave first). The player keeps
    // tau near lipRatio periods as the pressure changes; lipFollow 1 is a perfect player, 0 a
    // still lip (then swells move tau, and enough pressure overblows).
    SynthDef(\sqFlute, { |out = 0, pan = 0, level = 0.1, freq = 587.33, pressure = 0, lipFor = 700,
            ramp = 0.03, lipRatio = 0.9, lipFollow = 0.8, aim = 0.7, noise = 0.8, radius = 0.0095,
            tune = -29, vibRate = 5, vibDepth = 0|
        var c = 343.4, rho = 1.204;
        var p = VarLag.kr(pressure, ramp) * (1 + (Lag.kr(vibDepth, 0.3) * SinOsc.kr(vibRate)));
        var u = (2 * p.max(0) / rho).sqrt;                                   // jet speed, m/s
        var tau = (lipRatio / freq * ((lipFor.max(1) / p.max(1)) ** (0.5 * (1 - lipFollow))))
            .clip(2 * SampleDur.ir, 0.03);
        var fb = freq * (2 ** (tune / 1200));                                // the bore's own pitch
        var len = c / (2 * fb);
        var gAt = { |f| exp(-2 * (2.99e-5 * f.sqrt / radius) * len) * exp((2pi * f / c * radius).squared.neg) };
        var gLow = gAt.(fb), r = gAt.(4000) / gLow;
        var cs = cos(2pi * 4000 * SampleDur.ir);
        var bq = (2 - (2 * r.squared * cs)) / (r.squared - 1);
        var a = ((bq.neg - (bq.squared - 4).max(0).sqrt) / 2).clip(0, 0.99);
        var w = 2pi * fb * SampleDur.ir;
        var pd = atan2(a * sin(w), 1 - (a * cos(w))) / w;
        var boreLen = ((SampleRate.ir / fb) - 1 - pd).max(1) * SampleDur.ir;
        var back = LocalIn.ar(1);
        var temp = LeakDC.ar(OnePole.ar(back, a) * gLow);                   // open at both ends
        var defl = DelayC.ar(temp, 0.03, tau) * 8;                           // the jet's deflection
        var flow = u * ((defl - aim).tanh + (noise * 0.6 * WhiteNoise.ar));
        var boreOut = DelayC.ar(temp + (flow * 0.001), 0.05, boreLen);
        LocalOut.ar(boreOut);
        Out.ar(out, Pan2.ar(~mixEQ.(LeakDC.ar(HPF.ar(boreOut, 200))) * level,
            (pan + ~mixSway.(\panRate.ir(4), \panSwing.ir(0.6), \panDepth.ir(0))).clip(-1, 1)));
    }),
    // An organ pipe: the flute's physics (above), voiced and blown as an organ's flue pipe is. The
    // wind is steady: the pallet opens (attack) and closes (release) under the key, and the pipe
    // speaks from its own rising wind. The cut-up is fixed, so the jet crosses the mouth in lipRatio
    // periods at full wind, more slowly while the wind rises. Open pipes resonate at every harmonic;
    // a stopped pipe (closed at the top) is a quarter wavelength long and inverts the wave on each
    // round trip, so it resonates at the odd harmonics only, an octave below an open pipe of its
    // length. The loss filter is matched where ka reaches 1, or at 4 kHz if that is lower, but never
    // below the third harmonic (so at 3 x fb in pipes above 1333 Hz): the radiation formula holds only
    // while ka is small, and a wide bass pipe at 4 kHz has ka near 9.
    // Measured on this model (2026-11-04): with the jet crossing in one period (lipRatio 1) and drive
    // 16, open and stopped pipes speak D1 to D8 and hold their pitch within 0.1 cent (open pipes in
    // 20-40 periods: a 16' pipe takes 0.6-0.8 s, a 2' pipe 0.03 s); in 0.9 periods open pipes turn
    // chaotic. The DC blocker in the loop cuts below a tenth of the pitch in an open pipe, whose loop
    // keeps its sign, so the jet's steady flow cannot build up at 0 Hz and push the jet about; a
    // stopped pipe's loop inverts, so its blocker sits at 0.7 Hz.
    // Everything but the key (gate) is fixed for a pipe's life, so it is read once as it starts (ir): on the
    // strings' one-sample blocks a control-rate input is worked out every sample, and the pipe's own design
    // (its loss filter, its length) then cost five times its sound. Measured: the organ passacaglia's climax
    // rendered at 1.1-1.3 times real time with them at control rate, too little for live play.
    SynthDef(\sqPipe, { |out = 0, gate = 1|
        var pan = \pan.ir(0), level = \level.ir(0.01), freq = \freq.ir(293.66), wind = \wind.ir(800);
        var attack = \attack.ir(0.025), release = \release.ir(0.03), lipRatio = \lipRatio.ir(1), aim = \aim.ir(0.7);
        var noise = \noise.ir(0.3), radius = \radius.ir(0.02), tune = \tune.ir(0), stopped = \stopped.ir(0);
        var drive = \drive.ir(16);
        var c = 343.4, rho = 1.204;
        var p = wind * EnvGen.kr(Env.asr(attack, 1, release, \sin), gate);
        var u = (2 * p.max(0) / rho).sqrt;
        var tau = (lipRatio / freq * (wind / p.max(1)).sqrt).clip(2 * SampleDur.ir, 0.06);
        var fb = freq * (2 ** (tune / 1200));
        var len = c / ((2 + (2 * stopped)) * fb);                                 // half a wavelength, or a quarter
        var gAt = { |f| exp(-2 * (2.99e-5 * f.sqrt / radius) * len) * exp((2pi * f / c * radius).squared.neg * (1 - (0.5 * stopped))) };
        var fRef = (c / (2pi * radius)).clip(3 * fb, 4000);
        var gLow = gAt.(fb), r = gAt.(fRef) / gLow;
        var cs = cos(2pi * fRef * SampleDur.ir);
        var bq = (2 - (2 * r.squared * cs)) / (r.squared - 1);
        var a = ((bq.neg - (bq.squared - 4).max(0).sqrt) / 2).clip(0, 0.99);
        var w = 2pi * fb * SampleDur.ir;
        var pd = atan2(a * sin(w), 1 - (a * cos(w))) / w;
        var loop = (SampleRate.ir / fb) * (1 - (0.5 * stopped));                 // a period, or half of one
        var boreLen = (loop - 1 - pd).max(1) * SampleDur.ir;
        var back = LocalIn.ar(1);
        var dcCut = (fb * 0.1 * (1 - stopped)) + (0.7 * stopped);
        var temp = LeakDC.ar(OnePole.ar(back, a) * gLow, 1 - (2pi * dcCut * SampleDur.ir)) * (1 - (2 * stopped));
        var defl = DelayC.ar(temp, 0.06, tau) * drive;
        var flow = u * ((defl - aim).tanh + (noise * 0.6 * WhiteNoise.ar));
        var boreOut = DelayC.ar(temp + (flow * 0.001), 0.1, boreLen);
        LocalOut.ar(boreOut);
        DetectSilence.ar(boreOut, 1e-5, 0.1, Done.freeSelf);                     // gone once it has died away
        Out.ar(out, Pan2.ar(LeakDC.ar(boreOut, 0.9995) * level, pan));
    }),
    // A reed pipe, cylindrical (Cromorne, Clarinette, Dulzian): the reed is a valve at the closed end of a
    // cylinder, which the pressure across it closes; its reflection is offset + slope x that pressure,
    // clipped to [-1, 1] (the waveguide reed of McIntyre, Schumacher and Woodhouse, as in J. O. Smith's and
    // P. Cook's clarinet). The open end inverts and loses as the flue pipes' does, so the cylinder sounds
    // the odd harmonics. Measured on this model (2026-11-05): speaks D1 to D7 within 0.4 cent of steady,
    // 26-49 dB of harmonic over noise, the 3rd harmonic 12-17 dB and the 5th 19-32 dB under the
    // fundamental, the even ones 37-56 dB under. A conical reed (Trompette) needs the tongue's own motion
    // (a beating mass-spring), not this memoryless valve: with it the cone either locks to the octave or,
    // stable, is dark. Its settings are fixed for its life (ir), as the flue pipe's.
    SynthDef(\sqReedPipe, { |out = 0, gate = 1|
        var pan = \pan.ir(0), level = \level.ir(0.01), freq = \freq.ir(293.66), wind = \wind.ir(0.8);
        var attack = \attack.ir(0.02), release = \release.ir(0.03), offset = \offset.ir(0.7), slope = \slope.ir(-0.3);
        var radius = \radius.ir(0.02), tune = \tune.ir(0), noise = \noise.ir(0.02);
        var c = 343.4;
        var pw = wind * EnvGen.kr(Env.asr(attack, 1, release, \sin), gate) * (1 + (noise * WhiteNoise.ar));
        var fb = freq * (2 ** (tune / 1200));
        var len = c / (2 * fb);
        var gAt = { |f| exp(-2 * (2.99e-5 * f.sqrt / radius) * len) * exp((2pi * f / c * radius).squared.neg * 0.5) };
        var fRef = (c / (2pi * radius)).clip(3 * fb, 4000);
        var gLow = gAt.(fb), r = gAt.(fRef) / gLow;
        var cs = cos(2pi * fRef * SampleDur.ir);
        var bq = (2 - (2 * r.squared * cs)) / (r.squared - 1);
        var a = ((bq.neg - (bq.squared - 4).max(0).sqrt) / 2).clip(0, 0.99);
        var w = 2pi * fb * SampleDur.ir;
        var pd = atan2(a * sin(w), 1 - (a * cos(w))) / w;
        var back = LocalIn.ar(1);
        var bell = LeakDC.ar(OnePole.ar(back, a) * gLow.neg, 1 - (2pi * fb * 0.05 * SampleDur.ir));
        var dp = bell - pw;
        var refl = (offset + (slope * dp)).clip(-1, 1);
        var toBell = DelayC.ar(pw + (dp * refl), 0.1, (((SampleRate.ir / fb) / 2) - 1 - pd).max(1) * SampleDur.ir);
        LocalOut.ar(toBell);
        DetectSilence.ar(toBell, 1e-5, 0.1, Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(toBell, 0.9995) * level, pan));
    }),
    // Timpani. The exciter is the mallet: a force pulse lasting `contact` seconds (Env.sine, a raised cosine,
    // close to the half sine of a real contact), its momentum
    // set by `vel`, so a shorter contact (a harder stick, or a harder stroke) reaches higher modes.
    // The resonator is the membrane: one resonator per mode at its frequency and ring time, driven
    // in proportion to the mode's shape where the mallet lands. A big stroke stretches the head, so
    // the drum starts sharp and settles as it decays; the pedal (freq with ramp) retunes a ringing
    // drum; damp is a hand on the head.
    SynthDef(\sqTimpani, { |out = 0, pan = 0, level = 0.14, freq = 110, ramp = 0, t_strike = 0, vel = 0.5,
            contact = 0.0025, glide = 17, glideRef = 3.2, damp = 0|
        var ratios = NamedControl.kr(\ratios, 1 ! 12), amps = NamedControl.kr(\amps, 0 ! 12);
        var t60 = NamedControl.kr(\t60, 1 ! 12);
        var motion = LocalIn.kr(1);
        var tension = 2 ** (glide * (motion / glideRef).squared.min(1.5) / 1200);
        var f = VarLag.kr(freq, ramp) * tension;
        var pulse = EnvGen.ar(Env.sine(1), t_strike, timeScale: contact);
        var force = pulse / (contact * SampleRate.ir * 0.6366) * Latch.kr(vel, t_strike);   // momentum ~ vel
        var sound = DynKlank.ar(`[ratios, amps, t60], force, f, 0, 1 - (Lag.kr(damp, 0.05) * 0.97));
        LocalOut.kr(Amplitude.kr(sound, 0.01, 0.3));
        Out.ar(out, Pan2.ar(~mixEQ.(LeakDC.ar(sound)) * level, pan));
    }),
    // A small hall (~sqRoom = \hall).
    SynthDef(\sqRoom, { |in = 0, out = 0, mix = 0.25, room = 0.8, damp = 0.4, master = 0.5, lowCut = 180, wetIn = 22|
        var sig = In.ar(in, 2);
        // The room hears only above lowCut; wetIn feeds it alone (a far sound's reverberation).
        var wet = FreeVerb2.ar(*HPF.ar(sig + In.ar(wetIn, 2), lowCut) ++ [1, room, damp]);
        // Dry and wet as FreeVerb2 mixes them (it is linear in mix: checked, bit for bit); then the master's
        // equalisers and compressor (mix.scd: ~mixEQ3, ~mixCuts, ~mixEQ8, ~mixComp), then master, then the
        // guard: a limiter at -1 dBFS (it looks 10 ms ahead, so the sound is 20 ms late).
        Out.ar(out, Limiter.ar(~mixComp.(~mixEQ8.(~mixCuts.(~mixEQ3.((sig * (1 - mix)) + (wet * mix))))) * master, -1.dbamp, 0.01));
    }),
    // A stone cathedral (~sqRoom = \cathedral), as a feedback delay network: eight delay lines,
    // 67 to 151 ms long times `size`, mixed through an orthogonal (lossless) Hadamard matrix. Each
    // line loses energy so the space rings rt60Low seconds in the middle of the range and
    // rt60High at 4 kHz, through the same loss filter as the strings. Sabine's equation gives
    // about 7 s for a stone nave of some 30,000 cubic metres (assumed; ~sqNave, which only places the
    // cathedral's people, is a larger 30 x 100 x 30 m); air absorbs the highs sooner.
    // The pre-delay and the sparse early reflections are the floor and the nearest pillars.
    SynthDef(\sqCathedral, { |in = 0, out = 0, dry = 1, wet = 1.0, predelay = 0.045, size = 1,
            rt60Low = 7, rt60High = 2.8, master = 0.5, lowCut = 180, wetIn = 22|
        var sig = In.ar(in, 2);
        // The room hears only above lowCut; wetIn feeds it alone (a far sound's reverberation).
        var feed = DelayN.ar(HPF.ar((sig + In.ar(wetIn, 2)).sum * 0.5, lowCut), 0.3, predelay);
        var early = [[0.019, 0.5, -0.6], [0.027, 0.45, 0.7], [0.041, 0.4, -0.2], [0.053, 0.35, 0.5],
            [0.067, 0.3, -0.8], [0.083, 0.25, 0.3]].collect { |e|
            Pan2.ar(DelayN.ar(feed, 0.3, e[0] * size), e[2], e[1]) }.sum;
        var lens = [0.0671, 0.0793, 0.0899, 0.1017, 0.1133, 0.1271, 0.1397, 0.1513] * size;
        var hadamard = { |v|
            var u = v;
            [1, 2, 4].do { |h|
                u = u.collect { |x, i| var j = i.bitXor(h); if(i.bitAnd(h) == 0) { u[i] + u[j] } { u[j] - u[i] } };
            };
            u * 8.sqrt.reciprocal
        };
        var back = hadamard.(LocalIn.ar(8));
        var c4k = cos(2pi * 4000 * SampleDur.ir);
        var lines = lens.collect { |len, i|
            var g = 10 ** (-3 * len / rt60Low);
            var r = (10 ** (-3 * len / rt60High)) / g;
            var bq = (2 - (2 * r.squared * c4k)) / (r.squared - 1);
            var a = ((bq.neg - (bq.squared - 4).max(0).sqrt) / 2).clip(0, 0.99);
            var wander = LFNoise2.kr(0.07 + (0.031 * i)) * 0.0003;   // a slow drift, against ringing
            var x = back[i] + (feed * [1, -1].wrapAt(i) * 0.3);
            OnePole.ar(DelayC.ar(x, 0.5, len - SampleDur.ir + wander), a) * g
        };
        var late = [lines[0, 2..].sum, lines[1, 3..].sum] * 0.35;
        LocalOut.ar(lines);
        Out.ar(out, Limiter.ar(~mixComp.(~mixEQ8.(~mixCuts.(~mixEQ3.((sig * dry) + ((early + late) * wet))))) * master, -1.dbamp, 0.01));   // as \sqRoom
    }),
    // A footstep on stone: the heel strikes, then the sole. Each contact is a smooth force pulse (Env.sine-shaped; a hard
    // heel's lasts 0.5 to 1.1 ms, the sole's three times as long, and softer), which rings the
    // shoe's own modes and clicks on the stone; the body's weight landing adds a low thud. Assumed, not
    // measured: the shoe's modes and ring times, the contact times, the thud.
    SynthDef(\sqStep, { |strength = 1, heel = 0.0008, toe = 0.09|
        var force = { |when, contact| EnvGen.ar(Env([0, 0, 1, 0], [when, contact / 2, contact / 2], \sin)) };
        var f = (force.(0, heel) * strength) + (force.(toe, heel * 3) * strength * 0.4);
        var shoe = Klank.ar(`[[680, 1520, 2750, 4350, 6900], [1, 0.7, 0.5, 0.35, 0.2], [0.035, 0.022, 0.015, 0.01, 0.006]], f);
        var click = HPF.ar(f, 2500) * 4;
        var thud = Ringz.ar(f, 85, 0.04) * 0.5;
        ~sqSpread.(LeakDC.ar(shoe + click + thud), 0.3);
    }),
    // A shoe sliding on gritty stone: friction noise that follows the sliding speed (rising and falling
    // over the slide), and grains of grit under the sole, each a tiny click ringing briefly. Assumed.
    SynthDef(\sqShuffle, { |strength = 1, dur = 0.3|
        var v = EnvGen.ar(Env.sine(dur));
        var rub = BPF.ar(PinkNoise.ar, 1400, 1.5) * v.pow(1.5);
        var grit = Klank.ar(`[[3200, 4700, 6100, 8300], [1, 0.8, 0.6, 0.4], [0.004, 0.003, 0.0025, 0.002]], Dust.ar(v * 300));
        ~sqSpread.((rub + (grit * 0.3)) * strength, dur);
    }),
    // A cough: pressure built up behind the closed glottis is released at once. The burst of air is
    // turbulent at the glottis (noise, as the square of the flow) and, as the vocal folds close again,
    // briefly voiced (the folds vibrating at f0). Both ring the vocal tract: an open vowel's formants,
    // scaled by the tract's length (tract 1 for about 17 cm, a shorter tract higher). Assumed: the flow's
    // envelope, the formants and their widths.
    SynthDef(\sqCough, { |strength = 1, f0 = 120, tract = 1, dur = 0.3|
        var flow = EnvGen.ar(Env([0, 1, 0.4, 0], [0.008, 0.07, dur], [3, -2, -4]));
        var voicing = EnvGen.ar(Env([0, 0, 1, 0], [0.03, 0.04, dur * 0.6], [0, 0, -3]));
        var glottis = Decay2.ar(Impulse.ar(f0 * LFNoise1.kr(40).range(0.96, 1.04)), 0.0004, 0.002) * voicing;
        var source = (WhiteNoise.ar * flow.squared) + (glottis * flow * 2);
        var tractOut = [[650, 80], [1150, 110], [2500, 170], [3400, 250]].collect { |fb, i|
            BPF.ar(source, fb[0] / tract, fb[1] / fb[0]) * [1, 0.7, 0.4, 0.25][i] }.sum;
        ~sqSpread.(tractOut * strength, dur + 0.1);
    }),
    // A sniff: air drawn in through the nose. Its turbulence grows as the cube of the air's speed (sound
    // power as the sixth power, as for turbulence at an edge; a free jet's goes as the eighth), shaped by
    // the nasal passages, whose edge tones rise as the air speeds up. A wet nose adds a few bubbles.
    // Assumed: the resonances, the speeds, the bubbles.
    SynthDef(\sqSniff, { |strength = 1, dur = 0.18, wet = 0.3|
        var v = EnvGen.ar(Env([0, 1, 0.7, 0], [dur * 0.3, dur * 0.4, dur * 0.3], [2, 0, -2]));
        var turb = WhiteNoise.ar * v.cubed;
        var nose = BPF.ar(turb, 2400 * (0.75 + (0.4 * v)), 0.7) + (BPF.ar(turb, 5000 * (0.8 + (0.3 * v)), 0.5) * 0.6)
            + (BPF.ar(turb, 950, 0.9) * 0.4);
        var bubbles = Klank.ar(`[[1700, 2600, 3900], [1, 0.6, 0.4], [0.006, 0.004, 0.003]], Dust.ar(wet * 80 * v));
        ~sqSpread.((nose + (bubbles * 0.2)) * strength, dur);
    }),
    // Hard wood knocking on hard wood: one impact between two pieces, sticks or plates. The contact is a
    // force pulse of 0.15-0.3 ms (a raised cosine, Env.sine's shape; hard wood on hard wood), which rings both pieces at their own
    // modes: a stick's are a free beam's (1, 2.76, 5.40, 8.93, 13.34 times the lowest, as the bars
    // elsewhere here), a plate's closer together (a free plate's, about 1, 1.47, 1.82, 2.6, 3.4, 4.3).
    // Hard, free wood loses little (loss factor about 0.012: the lowest mode of a 250 Hz plate rings
    // 0.7 s, a 3 kHz mode 0.06 s). Plates slapping flat also squeeze the air out from between them: a
    // crack. shape 0 is sticks, 1 plates. Assumed, not measured: the pieces' sizes, the loss factor,
    // the plate's mode ratios (a square plate's), the crack.
    SynthDef(\sqClap, { |strength = 1, f1 = 900, f2 = 1050, contact = 0.0002, shape = 0|
        var force = EnvGen.ar(Env.sine(contact)) * strength;
        var piece = { |f|
            var beam = [1, 2.756, 5.404, 8.933, 13.34] * f, plate = [1, 1.47, 1.82, 2.6, 3.4, 4.3] * f;
            var ring = { |fs| fs.collect { |x| 2.2 / (x * 0.012) } };
            (Klank.ar(`[beam, [1, 0.7, 0.5, 0.35, 0.25], ring.(beam)], force) * (1 - shape))
            + (Klank.ar(`[plate, [1, 0.8, 0.7, 0.55, 0.4, 0.3], ring.(plate)], force) * shape)
        };
        var crack = BPF.ar(WhiteNoise.ar, 1600, 1) * EnvGen.ar(Env.perc(0.0003, 0.004)) * strength * shape;
        ~sqSpread.(LeakDC.ar(piece.(f1) + piece.(f2) + (crack * 3)), 0.8);
    }),
    // An organ division's equaliser: its pipes play into its bus, and this passes them to the room.
    SynthDef(\sqDivision, { |in = 40, out = 20| Out.ar(out, ~mixEQ3.(In.ar(in, 2))) }),
    // The people's switch (~ambience): passes their sounds to the room, fading over 2 s.
    SynthDef(\sqAmbienceGain, { |in = 24, wetIn = 26, out = 20, wetOut = 22, on = 1|
        var g = VarLag.kr(on, 2);
        Out.ar(out, In.ar(in, 2) * g);
        Out.ar(wetOut, In.ar(wetIn, 2) * g);
    })
] ++ [\violin, \viola, \cello, \doubleBass].collect { |name|
    var body = ~sqInstruments[name][\body];
    // The body: driven by the bridge force, it rings at its modes and radiates.
    SynthDef(("sqBody_" ++ name).asSymbol, { |in = 0, out = 0, pan = 0, level = 1, mute = 0|
        var x = ~sqMute.(In.ar(in, 1), Lag.kr(mute, 0.5), ~sqInstruments[name]);   // the bridge, muted or not
        var sound = Klank.ar(`[body.collect(_[0]), body.collect(_[2]), body.collect(_[1])], x);
        var sway = ~mixSway.(\panRate.ir(4), \panSwing.ir(0.6), \panDepth.ir(0));
        Out.ar(out, Pan2.ar(~mixEQ.(LeakDC.ar(sound)) * level, (pan + sway).clip(-1, 1)));
    })
};

if(kitFile.isNil) { "drum-kit.scd not found beside string-engine.scd".error } { kitFile.load };
if(steelFile.isNil) { "pedal-steel.scd not found beside string-engine.scd".error } { steelFile.load };
if(ukeFile.isNil) { "ukulele.scd not found beside string-engine.scd".error } { ukeFile.load };
if(chickenFile.isNil) { "chickens.scd not found beside string-engine.scd".error } { chickenFile.load };
if(banjoFile.isNil) { "banjo.scd not found beside string-engine.scd".error } { banjoFile.load };

// ---- The score: every message with its time, for live play or for rendering -----------------
// A piece is an Event:
//   title, file      its name, and the file name for renders
//   bpm, ritard      the tempo; ritard: (beats: 7.5, to: 40) slows the last beats, or nil
//   room             \cathedral or \hall
//   master           the output gain, chosen to leave several dB of headroom (~sqMaster if not)
//   verbCut          Hz: the room hears only what is above this (~sqVerbCut if not)
//   roomSet          the room's own settings, e.g. (wet: 1.4, rt60Low: 10) for the cathedral
//   masterEQ         the master's equaliser (mix.scd): (eq3: (eqLowGain: -2), cuts: [[Hz, dB, Q], ...])
//   organEQ          added to the organ's divisions' own equalisers: (great: (eqMidGain: -2), ...)
//   tail             seconds after the last note before the score ends (9 in the cathedral, 4 in the hall)
//   tempoMap         a function from beat to bpm, in place of bpm, for a piece with several tempi
//   ambience         the cathedral's people (see ~sqAmbienceEvents), e.g. (walks: 2, coughs: 2); ~ambience
//                    switches them on and off
// An organ part sets division and registration (see ~sqOrgan and ~sqOrganPart).
// A string (not the steel), wind or timpani part may also set eq (mix.scd settings, on top of its
// instrument's); any part may set fader: its level on the mixing desk, in dB (0 if not).
//   tunings, tuning  named lists of cents for its scale, and the default
//   pitch            { |token, cents| Hz }: how the piece spells its notes
//   parts            [(name, instrument, pan, notes)], one per player
// Each note: [pitch, beats, dynamic 0..1, how, options]. how:
//   \d  a new bow stroke (directions alternate)      \s  slurred: same stroke, the finger moves
//   \gl glissando: the finger slides to the pitch over the note, same stroke
//   \st spiccato: a short, bounced stroke            \tr tremolo: fast bow changes (options: rate)
//   \p  pizzicato                                    \cl col legno: struck with the wood of the bow
//   \r  a rest
// A dynamic can be [start, peak, end] for a swell, peaking just before the middle of the note.
// options, an Event: pos (where the bow meets the string, e.g. 0.04 sul ponticello, 0.2 sul tasto),
// force and speed (multipliers), rate (tremolo strokes per second), mute (1 con sordino from this
// note on, 0 senza sordino). A string part may set mute: 1 to play muted throughout.

// A wind part: a tongued note (\d) breaks the breath for a moment; staccato (\st) is tongued and
// cut short; a slurred one (\s) moves the fingers and the pressure without a break in the breath
// (its vibrato starts afresh); a swell glides the pressure; breath vibrato grows into long notes;
// \r stops blowing.
~sqWindPart = { |part, inst, id, at, add, pitch, verbBus|
    var b = 0;
    var press = { |dy| inst[\pressure][0] + (inst[\pressure][1] * dy) };
    add.(0, [\s_new, \sqFlute, id, 0, 100, \out, verbBus, \pan, part[\pan], \level, inst[\level] * (part[\fader] ? 0).dbamp,
        \lipRatio, inst[\lipRatio], \lipFollow, inst[\lipFollow], \aim, inst[\aim], \noise, inst[\noise],
        \radius, inst[\radius], \tune, inst[\tune], \vibRate, inst[\vibRate]] ++ ~sqSwayArgs.(inst, part) ++ ~sqEQ.(inst, part));
    part[\notes].do { |n|
        var t = at.(b) + rrand(0, 0.012), len = at.(b + n[1]) - at.(b);
        var how = n[3] ? \r, dyns = n[2].asArray, dyn = dyns[0];
        switch(how,
            \d, {
                add.((t - 0.03).max(0), [\n_set, id, \pressure, 0, \ramp, 0.015]);   // the tongue
                add.(t, [\n_set, id, \freq, pitch.(n[0]), \pressure, press.(dyn), \lipFor, press.(dyn),
                    \ramp, 0.025, \vibDepth, 0]);
            },
            \st, {                                                                   // staccato: tongued, cut short
                add.((t - 0.03).max(0), [\n_set, id, \pressure, 0, \ramp, 0.015]);
                add.(t, [\n_set, id, \freq, pitch.(n[0]), \pressure, press.(dyn), \lipFor, press.(dyn),
                    \ramp, 0.02, \vibDepth, 0]);
                add.(t + min(len * 0.6, 0.14), [\n_set, id, \pressure, 0, \ramp, 0.03]);
            },
            \s, { add.(t, [\n_set, id, \freq, pitch.(n[0]), \pressure, press.(dyn), \ramp, 0.08, \vibDepth, 0]) },
            \r, { add.(t, [\n_set, id, \pressure, 0, \ramp, 0.05]) }
        );
        if([\d, \s].includes(how) and: { dyns.size == 3 }) {
            add.(t + 0.05, [\n_set, id, \pressure, press.(dyns[1]), \ramp, (len * 0.45) - 0.05]);
            add.(t + (len * 0.45), [\n_set, id, \pressure, press.(dyns[2]), \ramp, len * 0.5]);
        };
        if([\d, \s].includes(how) and: { len >= 0.8 }) {
            add.(t + 0.25, [\n_set, id, \vibDepth, inst[\vibDepth]]);
        };
        b = b + n[1];
    };
    add.(at.(b), [\n_set, id, \pressure, 0, \ramp, 0.12]);                         // the last breath ends
};

// An organ part: each note opens a pipe for every rank of every stop drawn at that moment (one pipe
// where two ranks break back to the same pitch), and closes them when the next note comes (or at a
// rest). The part plays one of the organ's divisions
// (division: \pedal, \great or \swell, in ~sqOrgan), and its registration is [[beat, [stops]], ...]:
// from that beat on, those of the division's stops. \d lifts the hand 40 ms before the note, as an organist
// articulates; \s and \gl are legato; \p, \st and \cl are detached (half the note, at most 0.6 s);
// \tr is held. Dynamics are not played: on an organ the registration is the dynamic. Each pipe stands
// on its division's C or C# side, as on a real windchest.
~sqOrganPart = { |part, inst, at, add, pitch, verbBus, nodeBase|
    var b = 0, node = nodeBase, sounding = [];
    var level = inst[\level] * (part[\fader] ? 0).dbamp;
    var division = ~sqOrgan[part[\division]];
    var wrong = (part[\registration] ? []).collect(_[1]).flatten.asSet.reject { |s| division.notNil and: { division[\stops].includes(s) } };
    var regAt = { |beat| (part[\registration].select { |r| r[0] <= beat }.last ? [0, []])[1] };
    var close = { |when| sounding.do { |id| add.(when, [\n_set, id, \gate, 0]) }; sounding = [] };
    var open = { |when, f, stopNames|
        stopNames.do { |name|
            var stop = ~sqStops[name], ceiling = stop[\ceiling] ? ~sqPipeCeiling;
            var pitches = stop[\ranks].collect { |m| var pf = f * m; while { pf > ceiling } { pf = pf / 2 }; pf }.asSet;
            pitches.do { |pf|
                var side = ((pf.cpsmidi.round.asInteger % 2) * 2) - 1;
                var common = [\out, verbBus, \freq, pf,
                    \pan, ((division !? { division[\pan] } ? 0) + (side * (division !? { division[\width] } ? 0.3))).clip(-1, 1),
                    \level, level * stop[\db].dbamp * ~sqPipeGain.(pf, stop),
                    \radius, ~sqPipeRadius.(pf, stop[\scale]), \tune, ~sqPipeTune.(pf, stop)];
                if(stop[\kind] == \reed) {
                    add.(when, [\s_new, \sqReedPipe, node, 0, 100, \wind, stop[\wind]] ++ common);
                } {
                    add.(when, [\s_new, \sqPipe, node, 0, 100, \wind, inst[\wind], \noise, inst[\noise],
                        \stopped, (stop[\kind] == \stopped).binaryValue] ++ common);
                };
                sounding = sounding.add(node); node = node + 1;
            };
        };
    };
    if(division.isNil) { "organ part %: no division called % (the organ has %)".format(part[\name], part[\division], ~sqOrgan.keys.asArray.sort).warn };
    if(division.notNil and: { wrong.notEmpty }) { "organ part %: the % has no %".format(part[\name], part[\division], wrong.asArray).warn };
    part[\notes].do { |n|
        var t = at.(b) + rrand(0, 0.006), len = at.(b + n[1]) - at.(b), how = n[3] ? \r;
        if(how == \r) { close.(t) } {
            close.(if([\s, \gl].includes(how)) { t } { (t - 0.04).max(0) });
            open.(t, pitch.(n[0]), regAt.(b));
            if([\p, \st, \cl].includes(how)) { close.(t + min(len * 0.5, 0.6)) };
        };
        b = b + n[1];
    };
    close.(at.(b));
};

// A drum part: \h one stroke (with a flam before it if ~flam is on, or flam: true on the part or the note);
// \roll strokes alternating between two mallets for the whole note
// (options: rate, strokes per second); \glroll a roll while the pedal glides the drum to the note's
// pitch; \gl the pedal alone; \damp a hand on the head; \r nothing (the drum rings on).
// options: mallet (\soft \general \hard \wood), rate. Roll on general or soft sticks: a hard stick's short
// contact is heard as a click on every stroke (measured: 24 dB more above 1 kHz than general sticks). A part may set overtones (\tuned or \measured).
~sqDrumPart = { |part, inst, id, at, add, pitch, verbBus|
    var b = 0, modes = inst[\modes];
    var tuned = (part[\overtones] ? inst[\overtones]) == \tuned;
    var ratios = modes.collect { |md| if(tuned and: { md[1] == 1 } and: { md[0] >= 1 }) { (md[0] + 1) / 2 } { md[3] } };
    var first = part[\notes].detect { |n| n[0] != \r and: { n[3] != \damp } };
    var contact = { |dy, mallet| inst[\mallets][mallet ? inst[\mallet]] * ((dy.max(0.05) / 0.5) ** -0.2) };
    add.(0, [\s_new, \sqTimpani, id, 0, 100, \out, verbBus, \pan, part[\pan], \level, inst[\level] * (part[\fader] ? 0).dbamp,
        \freq, pitch.(first[0]), \glide, inst[\glide], \glideRef, inst[\glideRef]] ++ ~sqEQ.(inst, part));
    add.(0, [\n_setn, id, \ratios, modes.size] ++ ratios);
    add.(0, [\n_setn, id, \amps, modes.size] ++ ~sqDrumAmps.(modes, part[\radius] ? inst[\radius]));
    add.(0, [\n_setn, id, \t60, modes.size] ++ modes.collect(_[4]));
    part[\notes].do { |n|
        var t = at.(b) + rrand(0, 0.008), len = at.(b + n[1]) - at.(b);
        var how = n[3] ? \r, dyns = n[2].asArray, dyn = dyns[0] ? 0, opts = n[4] ? ();
        var dynAt = { |frac|
            if(dyns.size == 3) {
                if(frac < 0.45) { dyns[0] + ((dyns[1] - dyns[0]) * (frac / 0.45)) }
                    { dyns[1] + ((dyns[2] - dyns[1]) * ((frac - 0.45) / 0.55)) }
            } { dyn }
        };
        var strike = { |when, dy|
            add.(when, [\n_set, id, \damp, 0, \vel, dy, \contact, contact.(dy, opts[\mallet]), \t_strike, 1]) };
        var roll = {
            var rate = opts[\rate] ? inst[\rollRate], count = (len * rate).round.max(1).asInteger;
            count.do { |k| strike.(t + (k / rate) + 0.006.rand, dynAt.(k / count) * inst[\rollGain] * (1 + 0.06.rand2)) };
        };
        // A flam (~flam, or flam: true on the part or the note): the other mallet's grace stroke 25 ms
        // before the stroke, at 40% of its strength, on the same drum.
        var flam = opts[\flam] ?? { part[\flam] ?? { ~sqFlam ? false } };
        switch(how,
            \h, {
                if(flam == true) {
                    var g = (t - 0.025).max(0);
                    add.(g, [\n_set, id, \freq, pitch.(n[0]), \ramp, 0]); strike.(g, dyn * 0.4); strike.(t, dyn);
                } { add.(t, [\n_set, id, \freq, pitch.(n[0]), \ramp, 0]); strike.(t, dyn) };
            },
            \roll, { add.(t, [\n_set, id, \freq, pitch.(n[0]), \ramp, 0]); roll.() },
            \glroll, { add.(t, [\n_set, id, \freq, pitch.(n[0]), \ramp, len]); roll.() },
            \gl, { add.(t, [\n_set, id, \freq, pitch.(n[0]), \ramp, len]) },
            \damp, { add.(t, [\n_set, id, \damp, 1]) }
        );
        b = b + n[1];
    };
};

// The people in the cathedral during a piece: someone walking up or down an aisle now and then, and
// the congregation in the pews shuffling, coughing and sniffing, each at a random moment and seat.
// amb: walks (in the whole piece), shuffles, coughs, sniffles, claps (hard wooden plates or sticks
// knocking, flipping and bouncing into each other; each a minute, on average), level (dB).
// Every sound is placed in the nave (~sqPlace), so a far one is mostly echo and reverberation.
~sqAmbienceEvents = { |amb, dur, add, nodeBase|
    var node = nodeBase, levels = ~sqInstruments[\people], gain = (amb[\level] ? 0).dbamp;
    var sound = { |when, def, pos, args|
        var p = ~sqPlace.(pos);
        add.(when, [\s_new, def, node, 0, 100, \out, 24, \wetOut, 26, \send, levels[\send], \level, levels[def] * gain] ++ args);
        [\delays, \gains, \pans, \air].do { |name, k| add.(when, [\n_setn, node, name, 6] ++ p[k]) };
        node = node + 1;
    };
    var seat = { [rrand(2.5, 10.0) * [-1, 1].choose, rrand(15.0, 70.0), 1.1] };
    // Random moments, perMinute on average (a Poisson process).
    var times = { |perMinute|
        var t = 0, ts = [];
        if(perMinute > 0) { while { t = t + ((60 / perMinute) * (1.0 - 1.0.rand).log.neg); t < dur } { ts = ts.add(t) } };
        ts
    };
    // A walk: 25 to 45 m along a side aisle, at 1.2 to 1.45 m/s; the feet alternate a little left and
    // right, and one lands harder than the other.
    (amb[\walks] ? 0).do { |k|
        var count = amb[\walks], start = dur * (k + 0.5 + rrand(-0.3, 0.3)) / count;
        var x = [-12.5, 12.5].choose, length = rrand(25.0, 45.0), dir = [1, -1].choose;
        var from = if(dir > 0) { rrand(5.0, 25.0) } { rrand(30.0, 50.0) + length };
        var speed = rrand(1.2, 1.45), stride = rrand(0.68, 0.78), heel = rrand(0.0005, 0.0011);
        (length / stride).asInteger.do { |i|
            var t = start + (i * stride / speed * rrand(0.97, 1.03));
            if(t < dur) {
                sound.(t, \sqStep, [x + (0.25 * i.odd.binaryValue) - 0.125, from + (dir * stride * i), 0.05],
                    [\strength, (if(i.odd) { 0.85 } { 1 }) * rrand(0.92, 1.08), \heel, heel, \toe, rrand(0.07, 0.11)]);
            };
        };
    };
    times.(amb[\shuffles] ? 0).do { |t|
        var pos = seat.(), s = rrand(0.4, 1.0);
        rrand(1, 3).do { |j|
            sound.(t + (j * rrand(0.25, 0.6)), \sqShuffle, pos + [rrand(-0.3, 0.3), rrand(-0.3, 0.3), -1.05],
                [\strength, s * rrand(0.7, 1.1), \dur, rrand(0.15, 0.45)]);
        };
    };
    times.(amb[\coughs] ? 0).do { |t|
        var pos = seat.(), f0 = [rrand(95.0, 140.0), rrand(180.0, 240.0)].choose;
        var tract = if(f0 > 160) { rrand(0.82, 0.92) } { rrand(0.95, 1.1) }, s = rrand(0.5, 1.0), when = t;
        [1, 1, 2, 2, 3].choose.do { |j|
            sound.(when, \sqCough, pos, [\strength, s * (0.85 ** j), \f0, f0, \tract, tract, \dur, rrand(0.2, 0.35)]);
            when = when + rrand(0.3, 0.5);
        };
    };
    // Claps: two or three hard wooden sticks or plates, knocked together; then one flips and bounces
    // against the others, each bounce sooner and softer (a fraction r of the last gap), as a thing
    // settling does; now and then it flips back for a second burst. Each knock pairs two of the pieces.
    times.(amb[\claps] ? 0).do { |t|
        var pos = seat.(), plates = 0.5.coin, pieces = { if(plates) { exprand(200, 500) } { exprand(600, 1400) } } ! rrand(2, 3);
        var knock = { |when, s|
            var pair = pieces.scramble.keep(2);
            sound.(when, \sqClap, pos + [rrand(-0.2, 0.2), rrand(-0.2, 0.2), -0.6],
                [\strength, s, \f1, pair[0], \f2, pair[1], \contact, rrand(0.00015, 0.0003), \shape, plates.binaryValue]);
        };
        var burst = { |start, s0|
            var when = start, gap = rrand(0.08, 0.2), r = rrand(0.55, 0.8), s = s0;
            knock.(when, s);
            rrand(3, 8).do { gap = gap * r * rrand(0.9, 1.1); when = when + gap; s = s * r * rrand(0.85, 1.1); knock.(when, s) };
            when
        };
        var last = burst.(t, rrand(0.5, 1.0));
        if(0.3.coin) { burst.(last + rrand(0.2, 0.5), rrand(0.3, 0.6)) };
    };
    times.(amb[\sniffles] ? 0).do { |t|
        var pos = seat.(), s = rrand(0.5, 1.0), wet = rrand(0.0, 0.8), when = t;
        [1, 2, 2, 3].choose.do { |j|
            sound.(when, \sqSniff, pos, [\strength, s * rrand(0.8, 1.1), \dur, rrand(0.12, 0.25), \wet, wet]);
            when = when + rrand(0.35, 0.7);
        };
    };
};

// people: whether a piece's people (its ambience) are in the score. nil (live play): they are, and the
// switch ~ambience fades them in or out; true or false: in, sounding, or left out (renders).
~quartetScore = { |piece, tuning, people|
    var cents = piece[\tunings][tuning ? piece[\tuning]];
    var pitch = { |token| piece[\pitch].(token, cents) };
    var room = piece[\room] ? ~sqRoom;
    var events = [], order = 0;
    var add = { |t, msg| events = events.add([t, order, msg]); order = order + 1 };
    var beats = piece[\parts].collect { |p| p[\notes].sum { |n| n[1] } }.maxItem;
    var rit = piece[\ritard];
    // Seconds at a beat: the piece's tempo, slowing over its last beats if it has a ritard.
    // (A table of the seconds at every hundredth of a beat, worked out once: adding the steps up afresh
    // for every note made a long score slow to build.)
    var slowFrom = if(rit.notNil) { beats - rit[\beats] } { inf };
    var tempoAt = { |x|
        var bpm = (piece[\tempoMap] !? { |f| f.(x) }) ? piece[\bpm];                  // tempoMap: a function of the beat, for a piece with movements
        if(x < slowFrom) { bpm } { bpm + ((rit[\to] - bpm) * ((x - slowFrom) / rit[\beats]).min(1)) } };
    var secs = { var t = 0; ((beats / 0.01).ceil.asInteger + 3).collect { |k| var here = t; t = t + (0.6 / tempoAt.(k * 0.01)); here } }.value;
    var at = { |b|
        var i = (b / 0.01).floor.asInteger.clip(0, secs.size - 2);
        secs[i] + ((b - (i * 0.01)) * 60 / tempoAt.(i * 0.01))
    };
    var verbBus = 20, end, divBus = ();
    add.(0, [\g_new, 100, 0, 0]);                   // strings
    add.(0, [\g_new, 200, 3, 100]);                 // bodies, after the strings
    add.(0, [\g_new, 300, 3, 200]);                 // the room, last
    add.(0, [\s_new, (cathedral: \sqCathedral, hall: \sqRoom)[room], 3000, 0, 300, \in, verbBus, \out, 0,
        \master, piece[\master] ? ~sqMaster, \lowCut, piece[\verbCut] ? ~sqVerbCut]);
    piece[\roomSet] !? { |rs| add.(0, [\n_set, 3000] ++ rs.asPairs) };
    piece[\masterEQ] !? { |me| ~mixMasterMsgs.(3000, me).do { |m| add.(0, m) } };
    // The organ's divisions in this piece, each on its own bus through its own equaliser.
    piece[\parts].select { |p| ~sqInstruments[p[\instrument]][\kind] == \organ }.collect(_[\division]).asSet.asArray.sort
        .do { |div, k|
            divBus[div] = 40 + (2 * k);
            add.(0, [\s_new, \sqDivision, 3200 + k, 0, 200, \in, divBus[div], \out, verbBus]
                ++ (((~sqOrgan[div] ? ())[\eq] ? ()) ++ ((piece[\organEQ] ? ())[div] ? ())).asPairs);
        };
    piece[\ambience] !? { |amb|                     // the people: see `people` above
        if(people != false) {
            add.(0, [\s_new, \sqAmbienceGain, 3100, 0, 200, \in, 24, \wetIn, 26, \out, verbBus, \wetOut, 22,
                \on, if(people == true) { 1 } { (~sqAmbience ? false).binaryValue }]);
            ~sqAmbienceEvents.(amb, at.(beats), add, 900000);
        };
    };
    piece[\parts].do { |part, i|
        var inst = ~sqInstruments[part[\instrument]];
        var bus = if(i < 10) { 10 + i } { 60 + i }, id = 1000 + i, dir = -1, b = 0, lastPitch;    // 20 to 59 are the rooms' and the organ's
        if(inst[\kind] == \organ) { ~sqOrganPart.(part, inst, at, add, pitch, divBus[part[\division]] ? verbBus, 100000 * (i + 1)) } {
        if(inst[\kind] == \wind) { ~sqWindPart.(part, inst, id, at, add, pitch, verbBus) } {
        if(inst[\kind] == \drum) { if(inst[\kit] == true) { ~sqKitPart.(part, inst, at, add, verbBus, 1000000 + (100000 * i)) }
            { ~sqDrumPart.(part, inst, id, at, add, pitch, verbBus) } } {
        var first = part[\notes].detect { |n| n[0] != \r };
        add.(0, [\s_new, ("sqBody_" ++ part[\instrument]).asSymbol, 2000 + i, 0, 200,
            \in, bus, \out, verbBus, \pan, part[\pan], \level, inst[\level] * (piece[\gain] ? 1) * (part[\fader] ? 0).dbamp,
            \mute, part[\mute] ? 0] ++ ~sqSwayArgs.(inst, part) ++ ~sqEQ.(inst, part));
        add.(0, [\s_new, \sqString, id, 0, 100, \out, bus, \freq, pitch.(first[0]),
            \z, inst[\z], \t60Low, inst[\t60Low], \t60High, inst[\t60High], \muS, inst[\muS],
            \muD, inst[\muD], \v0, inst[\v0], \grit, inst[\grit], \vibRate, inst[\vibRate],
            \pluckWidth, inst[\pluckWidth]]);
        part[\notes].do { |n|
            var t = at.(b) + rrand(0, 0.012) + (part[\lag] ? 0), len = at.(b + n[1]) - at.(b);
            var how = n[3] ? \r, dyns = n[2].asArray, dyn = dyns[0], opts = n[4] ? ();
            // Bow at a dynamic, gliding there over `ramp` seconds (by default the bow change).
            var bow = { |when, dy, ramp| var sfp = ~sqBowing.(inst, dy);
                add.(when, [\n_set, id, \speed, dir * sfp[0] * (opts[\speed] ? 1),
                    \force, sfp[1] * (opts[\force] ? 1), \pos, opts[\pos] ? sfp[2],
                    \ramp, ramp ? inst[\bowChange]]) };
            // The dynamic a fraction of the way through the note, following a swell if there is one.
            var dynAt = { |frac|
                if(dyns.size == 3) {
                    if(frac < 0.45) { dyns[0] + ((dyns[1] - dyns[0]) * (frac / 0.45)) }
                        { dyns[1] + ((dyns[2] - dyns[1]) * ((frac - 0.45) / 0.55)) }
                } { dyn }
            };
            // The finger stops its vibrato when it moves to a new note; slurred notes and a note
            // repeated on a new bow keep it going, as players do.
            var finger = { |when, glide = 0, keepVib = false|
                add.(when, [\n_set, id, \fglide, glide, \freq, pitch.(n[0])] ++ (if(keepVib) { [] } { [\vibDepth, 0] })) };
            var same = lastPitch == n[0];
            var lift = { |when, ramp = 0.02| add.(when, [\n_set, id, \speed, 0, \force, 0, \ramp, ramp]) };
            // The mute goes on (1) or comes off (0) just before the note: half a second to settle.
            opts[\mute] !? { |m| add.((t - 0.5).max(0), [\n_set, 2000 + i, \mute, m]) };
            // A volume pedal after the pickup, on the instruments that have one: [level, seconds].
            opts[\vol] !? { |v| add.(t, [\n_set, 2000 + i, \volRamp, v[1], \vol, v[0]]) };
            switch(how,
                \d, { dir = dir.neg; finger.(t, 0, same); bow.(t, dyn) },
                \s, { finger.(t, 0, true); bow.(t, dyn) },
                \gl, { finger.(t, len); bow.(t, dyn) },
                \sl, { finger.(t, len, true) },                // a steel bar: the pitch moves, nothing strikes the string
                \st, {
                    dir = dir.neg; finger.(t); bow.(t, dyn, 0.012);
                    lift.(t + min(len * 0.55, 0.11));          // the bow bounces off again
                },
                \tr, {
                    var rate = opts[\rate] ? 12, strokes = (len * rate).round.max(1).asInteger;
                    finger.(t);
                    strokes.do { |k| dir = dir.neg; bow.(t + (k / rate), dynAt.(k / strokes), 0.012) };
                },
                \p, {
                    // The bow lifts quickly, or still resting on the string it would damp the pluck.
                    add.(t, [\n_set, id, \speed, 0, \force, 0, \ramp, 0.02, \vibDepth, 0, \fglide, 0,
                        \freq, pitch.(n[0])]);
                    add.(t + 0.002, [\n_set, id, \pluckWidth, inst[\pluckWidth],
                        \pluckAmp, inst[\pluckAmp] * (0.4 + (0.8 * dyn)), \t_pluck, 1]);
                },
                \cl, {
                    // The stick strikes the string where the bow would be: a short, hard contact.
                    add.(t, [\n_set, id, \speed, 0, \force, 0, \ramp, 0.01, \vibDepth, 0, \fglide, 0,
                        \freq, pitch.(n[0]), \pos, opts[\pos] ? 0.12]);
                    add.(t + 0.002, [\n_set, id, \pluckWidth, 0.00015,
                        \pluckAmp, inst[\pluckAmp] * 0.35 * (0.4 + (0.8 * dyn)), \t_pluck, 1]);
                },
                \r, { lift.(t, inst[\bowChange]) }
            );
            // A swell within the note, [start, peak, end]: a slow rise to the peak just before the
            // middle of the note, then a slow fall to the end. No steps.
            if([\d, \s, \gl].includes(how) and: { dyns.size == 3 }) {
                bow.(t + inst[\bowChange], dyns[1], (len * 0.45) - inst[\bowChange]);
                bow.(t + (len * 0.45), dyns[2], len * 0.5);
            };
            // Vibrato grows into notes long enough to have it, from 0.2 s in. Players widen it only a
            // little when they play louder (measured: about 4 cents from piano to forte, MacLeod 2008).
            if(([\d, \s, \gl].includes(how) or: { (how == \p) and: { inst[\bar] == true } }) and: { len >= 0.6 }) {
                add.(t + 0.2, [\n_set, id, \vibDepth, inst[\vibDepth] * (part[\vib] ? 1) * (0.85 + (0.3 * dyn))]);
            };
            lastPitch = if([\d, \s].includes(how)) { n[0] };   // what the finger holds for the next note
            b = b + n[1];
        };
        add.(at.(b), [\n_set, id, \speed, 0, \force, 0, \ramp, inst[\bowChange]]);   // the bow leaves the string
        };
        };
        };
    };
    end = at.(beats) + (piece[\tail] ? (if(room == \cathedral) { 9 } { 4 }));   // let everything ring out
    add.(end - 0.01, [\g_freeAll, 0]);                      // free every node before the end
    add.(end, [\c_set, 0, 0]);
    events.sort { |p, q| (p[0] < q[0]) or: { (p[0] == q[0]) and: { p[1] < q[1] } } }
        .collect { |e| [e[0], e[2]] }
};

// ---- Playing a piece live, or rendering it ----------------------------------------------------

~sqServer = ~sqServer ?? { Server(\stringQuartet, NetAddr("127.0.0.1", 57113)) };
~sqServer.options.blockSize = 1;
~sqServer.options.memSize = 2 ** 16;          // 64 MB for delay lines: the cathedral's people need them
~sqServer.options.numInputBusChannels = 0;
~sqServer.options.numOutputBusChannels = 2;

// ~quartet.() plays the piece loaded last; ~quartet.(\edo12) the same in another tuning;
// ~quartet.(~chorale, \ji5) a named piece.
// The score is built before it starts to play: built inside the playing routine, a large score (the
// organ's, with its people) took seconds, and every event of the opening then reached the server late.
// A server booted with less memory than ~sqServer.options asks for (the setting changed since) is
// rebooted first: a running server keeps the memory it booted with.
~quartet = { |piece, tuning|
    if(piece.isKindOf(Symbol)) { tuning = piece; piece = nil };
    piece = piece ? ~sqPiece;
    ~stopQuartet.();
    if(~sqServer.serverRunning and: { ~sqBootedMem != ~sqServer.options.memSize }) {
        "rebooting the quartet server: it has % KB of real-time memory, the engine asks for %"
            .format(~sqBootedMem ? "too little", ~sqServer.options.memSize).postln;
        ~sqServer.quit(onComplete: { ~quartet.(piece, tuning) });
    } {
        ~sqServer.waitForBoot {
            var events;
            ~sqBootedMem = ~sqServer.options.memSize;
            ~mixRate = ~sqServer.sampleRate ? 44100;            // the EQ's coefficients, for this server's rate
            ~sqDefs.do { |def| def.send(~sqServer) };
            ~sqServer.sync;
            "%: % tuning".format(piece[\title], tuning ? piece[\tuning]).postln;
            events = ~quartetScore.(piece, tuning);
            ~sqRoutine = Routine {
                var last = 0;
                events.do { |e|
                    (e[0] - last).wait; last = e[0];
                    ~sqServer.sendBundle(0.2, e[1]);
                };
                "%: fine".format(piece[\title]).postln;
            }.play(SystemClock);
        };
    };
};
// Change the room while it plays: ~sqRoomSet.(\wet, 0.5, \rt60Low, 9), or its equaliser:
// ~sqRoomSet.(\eqLowGain, -2); ~sqMasterEQ.((cuts: [[710, -4, 2.1]])).
~sqMasterEQ = { |master| ~mixRate = ~sqServer.sampleRate ? ~mixRate; ~mixMasterMsgs.(3000, master).do { |m| ~sqServer.sendMsg(*m) } };
// The cathedral's people, in pieces that have them: off when the engine loads (Greg: "I'd like the
// church ambiance off by default"); ~ambience.() switches them on or off (live too, fading over 2 s);
// ~ambience.(true) or ~ambience.(false) sets it. Off, a performance has none. Renders do not read
// it: they leave the people out unless asked (see ~render).
~sqAmbience = false;
// Flams on the timpani's single strokes (Greg: "can we have a flam with the timpani on those single shots?
// make it a toggle"): off when the engine loads; ~flam.() switches them, for the next performance or render
// (a render with them has "-flam" in its name); ~flam.(true) or ~flam.(false) sets it.
~sqFlam = false;
// The stereo sway (~mixSway): on when the engine loads; ~sway.() switches it, for the next performance or render (a
// render without it has "-no-sway" in its name); ~sway.(true) or ~sway.(false) sets it. sway: 0 on a part stills
// that player, and sway: 2 doubles their depth.
~sqSway = true;
~sqSwayArgs = { |inst, part|
    var sway = inst[\sway] ?? { (rate: 4, swing: 0.6, depth: 0) };
    [\panRate, sway[\rate], \panSwing, sway[\swing], \panDepth, if(~sqSway == true) { sway[\depth] * (part[\sway] ? 1) } { 0 }]
};
~sway = { |on|
    ~sqSway = on ?? { ~sqSway.not };
    "stereo sway: % (from the next performance or render)".format(if(~sqSway) { "on" } { "off" }).postln;
    ~sqSway
};
~flam = { |on|
    ~sqFlam = on ?? { ~sqFlam.not };
    "timpani flams: % (from the next performance or render)".format(if(~sqFlam) { "on" } { "off" }).postln;
    ~sqFlam
};
~ambience = { |on|
    ~sqAmbience = on ?? { ~sqAmbience.not };
    if(~sqServer.serverRunning) { ~sqServer.sendMsg(\n_set, 3100, \on, ~sqAmbience.binaryValue) };
    "the cathedral's people: %".format(if(~sqAmbience) { "on" } { "off" }).postln;
    ~sqAmbience
};
~sqRoomSet = { |...args| ~sqServer.sendMsg(*([\n_set, 3000] ++ args)) };
~stopQuartet = {
    ~sqRoutine !? { ~sqRoutine.stop }; ~sqRoutine = nil;
    if(~sqServer.serverRunning) { ~sqServer.sendMsg(\g_freeAll, 0) };
};
// The SynthDefs as files in a fresh folder, for a render's score to load: some are larger than a score's
// message can carry (d_recv), so the score loads them from the folder (d_loadDir) instead.
~sqDefDir = {
    // The process id makes the name unique across sclang processes, not just within this one.
    var dir = PathName.tmp +/+ ("sqdefs_" ++ Date.getDate.stamp ++ "_" ++ thisProcess.pid ++ "_" ++ UniqueID.next);
    File.mkdir(dir);
    ~sqDefs.do { |def| def.writeDefFile(dir) };
    dir
};
// ~render.() writes the piece loaded last to ~/Desktop/<its file>.wav, faster than real time. The
// file is named by the piece's file: key (file: "string-quartet-2" -> string-quartet-2.wav), and a
// tuning other than the piece's own is added to it: ~render.(\hirajoshi) writes
// ~/Desktop/string-quartet-2-hirajoshi.wav. ~render.("~/mine.wav") names the file itself, and
// ~render.("~/mine.wav", \hirajoshi) both; ~render.(nil, ~chorale) renders a named piece. done, a function,
// is called with scsynth's exit status (0 when all is well) when the render has finished. A piece's people (its ambience) are left out of a render, whatever
// ~ambience says for live play (Greg: "The renders have ambiance on, set it off by default there too");
// ambience: true puts them in, and "-people" in the file's name.
~render = { |path, piece, tuning, done, ambience = false|
    var events, score, options;
    if(path.isKindOf(Symbol)) { tuning = path; path = nil };
    if(piece.isKindOf(Symbol)) { tuning = piece; piece = nil };
    piece = piece ? ~sqPiece;
    tuning = tuning ? piece[\tuning];
    path = path ? ("~/Desktop/" ++ piece[\file] ++ (if(tuning == piece[\tuning]) { "" } { "-" ++ tuning })
        ++ (if(ambience == true and: { piece[\ambience].notNil }) { "-people" } { "" })
        ++ (if(~sqFlam == true and: { piece[\parts].any { |p| p[\instrument] == \timpani } }) { "-flam" } { "" })
        ++ (if(~sqSway == false and: { piece[\parts].any { |p| ~sqInstruments[p[\instrument]][\sway].notNil } }) { "-no-sway" } { "" }) ++ ".wav");
    ~mixRate = 44100;                                       // renders are at 44.1 kHz
    events = ~quartetScore.(piece, tuning, ambience == true);
    score = Score([[0, [\d_loadDir, ~sqDefDir.()]]] ++ events);
    options = ServerOptions.new.blockSize_(1).numInputBusChannels_(0).numOutputBusChannels_(2).memSize_(2 ** 16);
    // Our own score file, named with the process id: left nil, Score names it temp_oscscore<n>, the same
    // name in every sclang process, and renders running side by side overwrite each other's.
    score.recordNRT(PathName.tmp +/+ "score_%_%.osc".format(thisProcess.pid, UniqueID.next), path.standardizePath, nil, 44100, "WAV", "int24", options,
        duration: events.last[0] + 0.1, action: { |exitCode|                // scsynth's exit status: 0 is a clean finish
            if(exitCode == 0) { "rendered %".format(path).postln }
                { "render FAILED: scsynth exited with % (139 is a crash); % may be incomplete".format(exitCode, path).error };
            done.value(exitCode) });
};

"string-engine ready".postln;
)
