// Waltz no. 1: an original waltz for string quintet (violin 1, violin 2, viola,
// cello, double bass), flute and timpani, in 12-tone equal temperament.
//
// A waltz in D major, 3/4 time at 84 beats a minute. The first violin carries the
// tune, the second violin and viola fill the harmony, the cello and double bass
// play the oom-pah-pah (bowed root on beat 1, plucked fifth on beat 3), the flute
// sings a descant above, and the timpani mark downbeats and roll at bars 9, 13,
// 17 and 21 and under the final chord. The double bass, added to the quartet,
// doubles the cello an octave below (two octaves on the plucked E of bars 6, 10
// and 14) and anchors the bass line.
//
// The instruments, the physics and the expression controls are in string-engine.scd.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return.
//      Nothing sounds yet.
//   2. Run ~quartet.(~waltz); in the "Try it" section. It boots its own server (it may
//      click as the speakers open), then plays, about a minute with the hall's
//      tail. ~render.() writes it to ~/Desktop/waltz-1.wav instead, faster than
//      real time. ~stopQuartet.() stops it.
//
//   ~quartet.(~waltz);               // the waltz, live, in 12-tone equal temperament
//   ~quartet.(~waltz, \ji5);         // the same in just intonation: the chords beat less
//   ~stopQuartet.();
//   ~render.();                      // to ~/Desktop/waltz-1.wav instead

(
// The engine sits beside this file.
var engine = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "string-engine.scd" }.detect { |path| File.exists(path) };

// Tunings: the key's seven degrees in cents above D. 12-TET is the default for the
// waltz: the familiar, fretted tuning. Just intonation is offered for comparison:
// most chords ring pure, but E against B is 40/27, a fifth 22 cents narrow (bars
// 6, 14, 19 and 22), and E against G is 32/27, a minor third 22 cents narrow.
var tunings = (
    ji5:   [1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8].collect { |q| q.ratiomidi * 100 },
    edo12: [0, 200, 400, 500, 700, 900, 1100]
);

// "F#4" -> Hz in the tuning: D E F# G A B C# are degrees 0-6; C# belongs to the
// octave below D.
var pitch = { |name, cents|
    var degree = (D: 0, E: 1, F: 2, G: 3, A: 4, B: 5, C: 6)[name[0].asSymbol];
    var octave = name.last.digit - 4 - (if(degree == 6) { 1 } { 0 });
    293.66 * (2 ** ((cents[degree] / 1200) + octave))   // D4 is degree 0, octave 0
};

// ---- The piece -------------------------------------------------------------------
// Each note: [pitch, beats, dynamic 0..1, how]; see string-engine.scd for the ways
// of playing. At 84 BPM; the last 9 beats ritard to 60. 24 bars = 72 beats.

var parts = [
    // ---- Violin 1: the tune ----------------------------------------------------
    (name: \vn1, instrument: \violin, pan: -0.7, mute: 1, notes: [
        // introduction (piano)
        ["D5", 2, 0.35, \d], ["F#5", 1, 0.35, \d],   // bar 1
        ["A5", 2, 0.38, \d], ["G5", 1, 0.38, \d],   // bar 2
        ["F#5", 2, 0.36, \d], ["E5", 1, 0.36, \d],  // bar 3
        ["D5", 2, 0.35, \d], ["E5", 1, 0.35, \d],   // bar 4
        // theme A (mezzo-forte)
        ["D5", 2, 0.45, \d], ["F#5", 1, 0.45, \d],  // bar 5
        ["A5", 2, 0.48, \d], ["B5", 1, 0.48, \d],   // bar 6
        ["G5", 2, 0.46, \d], ["F#5", 1, 0.46, \d],  // bar 7
        ["E5", 2, 0.45, \d], ["D5", 1, 0.45, \d],   // bar 8
        // theme A varied (mezzo-forte)
        ["D5", 2, 0.5, \d], ["F#5", 1, 0.5, \d],    // bar 9
        ["A5", 2, 0.55, \d], ["C#6", 1, 0.55, \d],  // bar 10
        ["B5", 2, 0.52, \d], ["A5", 1, 0.52, \d],   // bar 11
        ["G5", 2, 0.5, \d], ["F#5", 1, 0.5, \d],    // bar 12
        // theme B (forte)
        ["D5", 2, 0.55, \d], ["F#5", 1, 0.55, \d],  // bar 13
        ["E5", 2, 0.58, \d], ["F#5", 1, 0.58, \d],  // bar 14
        ["G5", 2, 0.55, \d], ["A5", 1, 0.55, \d],   // bar 15
        ["B5", 2, 0.58, \d], ["C#6", 1, 0.58, \d],  // bar 16
        ["D6", 2, 0.6, \d], ["C#6", 1, 0.6, \d],    // bar 17
        ["B5", 2, 0.58, \d], ["A5", 1, 0.58, \d],   // bar 18
        ["G5", 2, 0.55, \d], ["F#5", 1, 0.55, \d],  // bar 19
        ["E5", 2, 0.5, \d], ["D5", 1, 0.5, \d],     // bar 20
        // coda (piano, slowing)
        ["D5", 2, 0.45, \d], ["F#5", 1, 0.45, \d],  // bar 21
        ["G5", 2, 0.42, \d], ["A5", 1, 0.42, \d],   // bar 22
        ["B5", 2, 0.4, \d], ["A5", 1, 0.4, \d],     // bar 23
        ["D5", 3, [0.4, 0.6, 0.3], \d]              // bar 24, final chord swells and fades
    ]),

    // ---- Violin 2: harmony a third below (fourths in bars 15-16) ---------------
    (name: \vn2, instrument: \violin, pan: -0.35, mute: 1, notes: [
        // introduction (piano)
        ["B4", 2, 0.3, \d], ["D5", 1, 0.3, \d],     // bar 1
        ["F#5", 2, 0.32, \d], ["E5", 1, 0.32, \d],  // bar 2
        ["D5", 2, 0.3, \d], ["C#5", 1, 0.3, \d],    // bar 3
        ["B4", 2, 0.3, \d], ["C#5", 1, 0.3, \d],    // bar 4
        // theme A (mezzo-forte)
        ["B4", 2, 0.38, \d], ["D5", 1, 0.38, \d],   // bar 5
        ["F#5", 2, 0.4, \d], ["G5", 1, 0.4, \d],    // bar 6
        ["E5", 2, 0.38, \d], ["D5", 1, 0.38, \d],   // bar 7
        ["C#5", 2, 0.36, \d], ["B4", 1, 0.36, \d],  // bar 8
        // theme A varied (mezzo-forte)
        ["B4", 2, 0.42, \d], ["D5", 1, 0.42, \d],   // bar 9
        ["F#5", 2, 0.45, \d], ["A5", 1, 0.45, \d],  // bar 10
        ["G5", 2, 0.42, \d], ["F#5", 1, 0.42, \d],  // bar 11
        ["E5", 2, 0.4, \d], ["D5", 1, 0.4, \d],     // bar 12
        // theme B (forte)
        ["B4", 2, 0.45, \d], ["D5", 1, 0.45, \d],   // bar 13
        ["C#5", 2, 0.48, \d], ["D5", 1, 0.48, \d],  // bar 14
        ["D5", 2, 0.45, \d], ["E5", 1, 0.45, \d],   // bar 15
        ["F#5", 2, 0.48, \d], ["G5", 1, 0.48, \d],  // bar 16
        ["B5", 2, 0.5, \d], ["A5", 1, 0.5, \d],     // bar 17
        ["G5", 2, 0.48, \d], ["F#5", 1, 0.48, \d],  // bar 18
        ["E5", 2, 0.45, \d], ["D5", 1, 0.45, \d],   // bar 19
        ["C#5", 2, 0.42, \d], ["B4", 1, 0.42, \d],  // bar 20
        // coda (piano, slowing)
        ["B4", 2, 0.38, \d], ["D5", 1, 0.38, \d],   // bar 21
        ["E5", 2, 0.36, \d], ["F#5", 1, 0.36, \d],  // bar 22
        ["G5", 2, 0.35, \d], ["F#5", 1, 0.35, \d],  // bar 23
        ["B4", 3, [0.35, 0.5, 0.25], \d]            // bar 24, final held third
    ]),

    // ---- Viola: inner harmony --------------------------------------------------
    (name: \va, instrument: \viola, pan: 0.35, mute: 1, notes: [
        // introduction (piano)
        ["A3", 2, 0.3, \d], ["D4", 1, 0.3, \d],     // bar 1
        ["D4", 2, 0.32, \d], ["C#4", 1, 0.32, \d],  // bar 2
        ["B3", 2, 0.3, \d], ["A3", 1, 0.3, \d],     // bar 3
        ["G3", 2, 0.3, \d], ["A3", 1, 0.3, \d],     // bar 4
        // theme A (mezzo-forte)
        ["A3", 2, 0.38, \d], ["D4", 1, 0.38, \d],   // bar 5
        ["D4", 2, 0.4, \d], ["E4", 1, 0.4, \d],     // bar 6
        ["C#4", 2, 0.38, \d], ["B3", 1, 0.38, \d],  // bar 7
        ["A3", 2, 0.36, \d], ["G3", 1, 0.36, \d],   // bar 8
        // theme A varied (mezzo-forte)
        ["A3", 2, 0.42, \d], ["D4", 1, 0.42, \d],   // bar 9
        ["C#4", 2, 0.45, \d], ["E4", 1, 0.45, \d],  // bar 10
        ["B3", 2, 0.42, \d], ["A3", 1, 0.42, \d],   // bar 11
        ["G3", 2, 0.4, \d], ["A3", 1, 0.4, \d],     // bar 12
        // theme B (forte)
        ["A3", 2, 0.45, \d], ["D4", 1, 0.45, \d],   // bar 13
        ["D4", 2, 0.48, \d], ["E4", 1, 0.48, \d],   // bar 14
        ["C#4", 2, 0.45, \d], ["D4", 1, 0.45, \d],  // bar 15
        ["B3", 2, 0.42, \d], ["C#4", 1, 0.42, \d],  // bar 16
        ["A3", 2, 0.45, \d], ["G3", 1, 0.45, \d],   // bar 17
        ["D4", 2, 0.42, \d], ["C#4", 1, 0.42, \d],  // bar 18
        ["B3", 2, 0.4, \d], ["A3", 1, 0.4, \d],     // bar 19
        ["G3", 2, 0.38, \d], ["F#3", 1, 0.38, \d],  // bar 20
        // coda (piano, slowing)
        ["A3", 2, 0.35, \d], ["D4", 1, 0.35, \d],   // bar 21
        ["D4", 2, 0.33, \d], ["E4", 1, 0.33, \d],   // bar 22
        ["C#4", 2, 0.32, \d], ["B3", 1, 0.32, \d],  // bar 23
        ["A3", 3, [0.3, 0.45, 0.2], \d]             // bar 24, final held fifth
    ]),

    // ---- Cello: oom-pah-pah bass -----------------------------------------------
    // Bowed root on beat 1 (2 beats), plucked fifth on beat 3 (1 beat).
    (name: \vc, instrument: \cello, pan: 0.7, notes: [
        // introduction (piano)
        ["D3", 2, 0.35, \d], ["A2", 1, 0.35, \p],   // bar 1
        ["D3", 2, 0.38, \d], ["G2", 1, 0.38, \p],   // bar 2
        ["D3", 2, 0.36, \d], ["A2", 1, 0.36, \p],   // bar 3
        ["G3", 2, 0.35, \d], ["D3", 1, 0.35, \p],   // bar 4
        // theme A (mezzo-forte)
        ["D3", 2, 0.42, \d], ["A2", 1, 0.42, \p],   // bar 5
        ["A2", 2, 0.45, \d], ["E3", 1, 0.45, \p],   // bar 6
        ["D3", 2, 0.42, \d], ["A2", 1, 0.42, \p],   // bar 7
        ["G3", 2, 0.4, \d], ["D3", 1, 0.4, \p],     // bar 8
        // theme A varied (mezzo-forte)
        ["D3", 2, 0.45, \d], ["A2", 1, 0.45, \p],   // bar 9
        ["A2", 2, 0.48, \d], ["E3", 1, 0.48, \p],   // bar 10
        ["D3", 2, 0.45, \d], ["A2", 1, 0.45, \p],   // bar 11
        ["G3", 2, 0.42, \d], ["D3", 1, 0.42, \p],   // bar 12
        // theme B (forte)
        ["D3", 2, 0.48, \d], ["A2", 1, 0.48, \p],   // bar 13
        ["A2", 2, 0.5, \d], ["E3", 1, 0.5, \p],     // bar 14
        ["D3", 2, 0.48, \d], ["A2", 1, 0.48, \p],   // bar 15
        ["G3", 2, 0.45, \d], ["D3", 1, 0.45, \p],   // bar 16
        ["D3", 2, 0.5, \d], ["A2", 1, 0.5, \p],     // bar 17
        ["G3", 2, 0.48, \d], ["D3", 1, 0.48, \p],   // bar 18
        ["D3", 2, 0.45, \d], ["A2", 1, 0.45, \p],   // bar 19
        ["G3", 2, 0.42, \d], ["D3", 1, 0.42, \p],   // bar 20
        // coda (piano, slowing)
        ["D3", 2, 0.4, \d], ["A2", 1, 0.4, \p],     // bar 21
        ["G3", 2, 0.38, \d], ["D3", 1, 0.38, \p],   // bar 22
        ["D3", 2, 0.36, \d], ["A2", 1, 0.36, \p],   // bar 23
        ["D3", 3, [0.35, 0.55, 0.25], \d]           // bar 24, final held root
    ]),

    // ---- Double bass: the cello an octave below (its E1 two octaves) -----------
    // Bowed root on beat 1 (2 beats), plucked fifth on beat 3 (1 beat).
    (name: \db, instrument: \doubleBass, pan: 0.85, notes: [
        // introduction (piano)
        ["D2", 2, 0.42, \d], ["A1", 1, 0.42, \p],   // bar 1
        ["D2", 2, 0.44, \d], ["G1", 1, 0.44, \p],   // bar 2
        ["D2", 2, 0.42, \d], ["A1", 1, 0.42, \p],   // bar 3
        ["G2", 2, 0.42, \d], ["D2", 1, 0.42, \p],   // bar 4
        // theme A (mezzo-forte)
        ["D2", 2, 0.46, \d], ["A1", 1, 0.46, \p],   // bar 5
        ["A1", 2, 0.48, \d], ["E1", 1, 0.48, \p],   // bar 6
        ["D2", 2, 0.46, \d], ["A1", 1, 0.46, \p],   // bar 7
        ["G2", 2, 0.44, \d], ["D2", 1, 0.44, \p],   // bar 8
        // theme A varied (mezzo-forte)
        ["D2", 2, 0.48, \d], ["A1", 1, 0.48, \p],   // bar 9
        ["A1", 2, 0.5, \d], ["E1", 1, 0.5, \p],     // bar 10
        ["D2", 2, 0.48, \d], ["A1", 1, 0.48, \p],   // bar 11
        ["G2", 2, 0.46, \d], ["D2", 1, 0.46, \p],   // bar 12
        // theme B (forte)
        ["D2", 2, 0.5, \d], ["A1", 1, 0.5, \p],     // bar 13
        ["A1", 2, 0.52, \d], ["E1", 1, 0.52, \p],   // bar 14
        ["D2", 2, 0.5, \d], ["A1", 1, 0.5, \p],     // bar 15
        ["G2", 2, 0.48, \d], ["D2", 1, 0.48, \p],   // bar 16
        ["D2", 2, 0.52, \d], ["A1", 1, 0.52, \p],   // bar 17
        ["G2", 2, 0.5, \d], ["D2", 1, 0.5, \p],     // bar 18
        ["D2", 2, 0.48, \d], ["A1", 1, 0.48, \p],   // bar 19
        ["G2", 2, 0.46, \d], ["D2", 1, 0.46, \p],   // bar 20
        // coda (piano, slowing)
        ["D2", 2, 0.44, \d], ["A1", 1, 0.44, \p],   // bar 21
        ["G2", 2, 0.42, \d], ["D2", 1, 0.42, \p],   // bar 22
        ["D2", 2, 0.4, \d], ["A1", 1, 0.4, \p],     // bar 23
        ["D2", 3, [0.4, 0.6, 0.3], \d]              // bar 24, final held root
    ]),

    // ---- Flute: a descant above the strings ------------------------------------
    // Enters at bar 9 with a descant above the first violin. In bars 17-20 it
    // doubles the tune in unison; on beat 3 of bars 10 and 16 it dips under it.
    (name: \fl, instrument: \flute, pan: 0.15, notes: [
        [\r, 24],                                     // bars 1-8: rest
        ["A5", 2, 0.4, \d], ["C#6", 1, 0.4, \d],     // bar 9
        ["B5", 2, 0.42, \d], ["A5", 1, 0.42, \d],    // bar 10
        ["C#6", 2, 0.45, \d], ["B5", 1, 0.45, \d],   // bar 11
        ["D6", 2, 0.48, \d], ["C#6", 1, 0.48, \d],   // bar 12
        ["A5", 2, 0.5, \d], ["C#6", 1, 0.5, \d],     // bar 13
        ["B5", 2, 0.52, \d], ["C#6", 1, 0.52, \d],   // bar 14
        ["D6", 2, 0.55, \d], ["E6", 1, 0.55, \d],    // bar 15
        ["C#6", 2, 0.52, \d], ["B5", 1, 0.52, \d],   // bar 16
        ["D6", 2, 0.5, \d], ["C#6", 1, 0.5, \d],     // bar 17
        ["B5", 2, 0.48, \d], ["A5", 1, 0.48, \d],    // bar 18
        ["G5", 2, 0.45, \d], ["F#5", 1, 0.45, \d],   // bar 19
        ["E5", 2, 0.42, \d], ["D5", 1, 0.42, \d],    // bar 20
        ["A5", 2, 0.4, \d], ["C#6", 1, 0.4, \d],     // bar 21
        ["B5", 2, 0.38, \d], ["A5", 1, 0.38, \d],    // bar 22
        ["C#6", 2, 0.36, \d], ["D6", 1, 0.36, \d],   // bar 23
        ["A5", 3, [0.4, 0.6, 0.3], \d]               // bar 24, final held fifth
    ]),

    // ---- Timpani D: downbeats and rolls -----------------------------------------
    (name: \timpD, instrument: \timpani, pan: -0.1, notes: [
        ["D2", 3, 0.3, \h],          // bar 1: downbeat
        [\r, 9],                     // bars 2-4: rest
        ["D2", 3, 0.35, \h],         // bar 5: downbeat
        [\r, 9],                     // bars 6-8: rest
        ["D2", 3, 0.4, \roll],       // bar 9: roll at theme A varied
        [\r, 9],                     // bars 10-12: rest
        ["D2", 3, 0.45, \roll],      // bar 13: roll at theme B
        [\r, 9],                     // bars 14-16: rest
        ["D2", 3, 0.5, \roll],       // bar 17: roll at climax
        [\r, 9],                     // bars 18-20: rest
        ["D2", 3, 0.55, \roll],      // bar 21: roll at coda
        [\r, 6],                     // bars 22-23: rest
        ["D2", 3, 0.6, \roll]        // bar 24: final roll
    ]),

    // ---- Timpani A: downbeats on the dominant -----------------------------------
    (name: \timpA, instrument: \timpani, pan: -0.25, notes: [
        [\r, 9],                     // bars 1-3: rest
        ["A2", 3, 0.3, \h],          // bar 4: downbeat on A
        [\r, 9],                     // bars 5-7: rest
        ["A2", 3, 0.35, \h],         // bar 8: downbeat on A
        [\r, 9],                     // bars 9-11: rest
        ["A2", 3, 0.4, \h],          // bar 12: downbeat on A
        [\r, 9],                     // bars 13-15: rest
        ["A2", 3, 0.45, \h],         // bar 16: downbeat on A
        [\r, 9],                     // bars 17-19: rest
        ["A2", 3, 0.5, \h],          // bar 20: downbeat on A
        [\r, 12]                     // bars 21-24: rest (D drum has the finale)
    ])
];

if(engine.isNil) { "string-engine.scd not found beside this file".error } { engine.load };

// ---- The double bass -------------------------------------------------------------
// Added to the quartet: a larger, deeper string than the cello. Scaled from the
// violin body (the cello is 0.42; the bass is 0.3), with heavier strings, a slower
// bow change, and a lower bridge resonance. It doubles the cello an octave below
// (two octaves on the E of bars 6, 10 and 14), anchoring the waltz's oom-pah-pah.
~sqInstruments[\doubleBass] = (
    z: 1.4, t60Low: 3.5, t60High: 0.4, force: 1.2, muS: 0.8, muD: 0.3, v0: 0.1, grit: 0.02,
    vibRate: 4.5, vibDepth: 0.004, bowChange: 0.28, pluckAmp: 3.5, pluckWidth: 0.0012, level: 0.0006,
    // Violin body modes scaled by 0.3 (the bass is about 3.3x the violin's size)
    body: [
        [275 * 0.3, 0.12 / 0.3, 1.0], [405 * 0.3, 0.08 / 0.3, 0.5], [460 * 0.3, 0.10 / 0.3, 0.9], [540 * 0.3, 0.10 / 0.3, 1.0],
        [650 * 0.3, 0.06 / 0.3, 0.5], [800 * 0.3, 0.05 / 0.3, 0.45], [950 * 0.3, 0.05 / 0.3, 0.4], [1120 * 0.3, 0.04 / 0.3, 0.45], [1350 * 0.3, 0.04 / 0.3, 0.5],
        [1600 * 0.3, 0.035 / 0.3, 0.6], [1900 * 0.3, 0.03 / 0.3, 0.75], [2250 * 0.3, 0.03 / 0.3, 0.9], [2600 * 0.3, 0.025 / 0.3, 0.9], [3000 * 0.3, 0.02 / 0.3, 0.7],
        [3600 * 0.3, 0.015 / 0.3, 0.45], [4500 * 0.3, 0.012 / 0.3, 0.3], [5600 * 0.3, 0.01 / 0.3, 0.18]
    ],
    bridge: (freq: 800, q: 2, mass: 0.008), muteMass: 0.008,
    eq: (lowCut: 40, mudFreq: 200, mudGain: -3, mudQ: 1.2, presFreq: 1500, presGain: 0));

~waltz = (title: "Waltz no. 1, D major", file: "waltz-1", bpm: 84,
    ritard: (beats: 9, to: 60), room: \hall, master: 0.7, tunings: tunings,
    tuning: \edo12, pitch: pitch, parts: parts,
    // A general EQ on the whole: lows up below 200 Hz, highs well down above 2.5 kHz.
    masterEQ: (eq3: (eqLowFreq: 200, eqLowGain: 4, eqHighFreq: 2500, eqHighGain: -8)));
~sqPiece = ~waltz;
"waltz-1 ready: a waltz in D major, 12-TET, 84 bpm (% beats)".format(parts.collect { |p| p[\notes].sum { |n| n[1] } }.maxItem).postln;
)

// ---- Try it: one line at a time ------------------------------------------------------

~quartet.(~waltz);                                     // the waltz, live, in 12-tone equal temperament
~quartet.(~waltz, \ji5);                               // the same in just intonation: the chords beat less
~stopQuartet.();
~render.();                                    // to ~/Desktop/waltz-1.wav instead