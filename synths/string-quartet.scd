// String quartet no. 1: an original chorale in D, for physically modelled strings, with a flute
// and timpani.
//
// Slow and sustained: just intonation (so almost every chord is beatless), a cathedral around it, the
// violins in thirds over pizzicato in the middle, and a last chord that swells and fades. A
// physically modelled flute plays a descant over the second phrase, the middle and the reprise.
// The instruments, the physics and the expression controls are in string-engine.scd.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return. Nothing sounds yet.
//   2. Run ~quartet.(); in the "Try it" section. It boots its own server (it may click as the
//      speakers open), then plays, about 80 seconds with the cathedral's tail.
//      ~render.() writes it to ~/Desktop/string-quartet.wav instead, faster than real time.
//   ~stopQuartet.() stops it.
//
// History
//   2026-11-04  Created; see string-engine.scd for the instruments' history.
//   2026-11-04  The engine moved to string-engine.scd; this file is the piece.
//   2026-11-04  A flute descant (Greg: "let's simulate a flute and add it to the chorale").
//   2026-11-04  Timpani on D and A (Greg: "next add physically modeled timpani").
//   2026-11-04  master 0.63 (4 dB down), for headroom (Greg: "the timpanis don't have enough head room").
//   2026-11-04  Mix pass: wider seating, violin 1 +2 dB, EQ (string-engine.scd, mix.scd), master 0.75.
//   2026-11-04  Con sordino: the violins and viola play muted, the cello open (Greg: "sounds better. add
//               con sordino", after "The high strings are kind of strident").
//   2026-11-05  Bounded under brown (Greg: "on string instruments should be under brown as well"): two
//               small cuts on the master, 794 and 501 Hz; master 0.78 for the loudness they took.
//   2026-11-05  A general EQ on the master, lows up and highs down (Greg: "make the low's louder and the
//               high's much lower", "yes, and the timpanis").
//   2026-11-06  The new string bodies (string-engine.scd) lift the top, so: the master's high shelf -4 dB, not -8
//               (Greg: "could we add brilliance?"), one more cut at 551 Hz, and the master 0.66 for the peaks.
//   2026-11-29  Comments checked line by line against the code; 2 corrected (how long the ritard lasts, where the
//               A roll falls). The music is unchanged.
//   2026-11-29  The tuning comments say almost every chord is pure: two passing intervals are 22 cents off.

(
// The engine sits beside this file.
var engine = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "string-engine.scd" }.detect { |path| File.exists(path) };
// Tunings: the key's seven degrees in cents above D. Just intonation is the default: most chords
// ring pure, but with one fixed table E against G (beat 33) and against B (beat 41) is 22 cents off.
var tunings = (
    ji5:   [1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8].collect { |q| q.ratiomidi * 100 },
    edo12: [0, 200, 400, 500, 700, 900, 1100],
    edo19: [0, 3, 6, 8, 11, 14, 17] * (1200 / 19),
    edo31: [0, 5, 10, 13, 18, 23, 28] * (1200 / 31)
);

// "F#4" -> Hz in the tuning: D E F# G A B C# are degrees 0-6; C# belongs to the octave below D.
var pitch = { |name, cents|
    var degree = (D: 0, E: 1, F: 2, G: 3, A: 4, B: 5, C: 6)[name[0].asSymbol];
    var octave = name.last.digit - 4 - (if(degree == 6) { 1 } { 0 });
    293.66 * (2 ** ((cents[degree] / 1200) + octave))   // D4 is degree 0, octave 0
};

// ---- The piece ------------------------------------------------------------------------
// Each note: [pitch, beats, dynamic 0..1, how]; see string-engine.scd for the ways of playing.
// At 60 BPM; the last 7.5 beats (the last chord and the low D after it) slow to 40 BPM.

var parts = [
    (name: \vn1, instrument: \violin, pan: -0.7, fader: 2, mute: 1, notes: [
        // chorale, first phrase (piano)
        ["D5", 2, 0.35, \d], ["F#5", 2, 0.4, \d], ["E5", 2, 0.42, \d], ["D5", 2, 0.4, \d],
        ["B4", 2, 0.38, \d], ["D5", 2, 0.42, \d], ["C#5", 4, [0.4, 0.5, 0.4], \d],
        // second phrase (mezzo-forte)
        ["D5", 2, 0.5, \d], ["A5", 2, 0.6, \d], ["G5", 2, 0.58, \d], ["F#5", 2, 0.55, \d],
        ["E5", 1, 0.55, \d], ["F#5", 1, 0.58, \s], ["E5", 2, 0.5, \s], ["D5", 4, [0.5, 0.55, 0.4], \d],
        // middle: the violins in thirds over pizzicato
        ["A5", 1, 0.5, \d], ["G5", 1, 0.5, \s], ["F#5", 2, 0.5, \d],
        ["G5", 2, 0.52, \d], ["E5", 2, 0.5, \d],
        ["F#5", 1, 0.5, \d], ["E5", 1, 0.48, \s], ["D5", 2, 0.48, \d],
        ["E5", 4, [0.45, 0.6, 0.5], \d],
        // reprise, growing, then the last chord swells and fades
        ["D5", 2, 0.55, \d], ["A5", 2, 0.7, \d], ["G5", 2, 0.75, \d], ["F#5", 2, 0.7, \d],
        ["E5", 1, 0.65, \d], ["F#5", 1, 0.68, \s], ["E5", 2, 0.6, \s], ["D5", 6, [0.5, 0.8, 0.2], \d]
    ]),
    (name: \vn2, instrument: \violin, pan: -0.35, mute: 1, notes: [
        ["F#4", 2, 0.35, \d], ["A4", 2, 0.38, \d], ["A4", 2, 0.4, \d], ["F#4", 2, 0.38, \d],
        ["G4", 2, 0.36, \d], ["A4", 2, 0.4, \d], ["A4", 4, [0.38, 0.45, 0.38], \d],
        ["A4", 2, 0.45, \d], ["C#5", 2, 0.55, \d], ["B4", 2, 0.52, \d], ["A4", 2, 0.5, \d],
        ["A4", 4, 0.48, \d], ["F#4", 4, [0.45, 0.5, 0.38], \d],
        ["F#5", 1, 0.48, \d], ["E5", 1, 0.48, \s], ["D5", 2, 0.48, \d],
        ["B4", 2, 0.5, \d], ["C#5", 2, 0.48, \d],
        ["D5", 1, 0.48, \d], ["C#5", 1, 0.46, \s], ["B4", 2, 0.46, \d],
        ["C#5", 4, [0.43, 0.56, 0.48], \d],
        ["A4", 2, 0.5, \d], ["C#5", 2, 0.65, \d], ["B4", 2, 0.7, \d], ["A4", 2, 0.65, \d],
        ["A4", 4, 0.6, \d], ["F#4", 6, [0.45, 0.75, 0.2], \d]
    ]),
    (name: \va, instrument: \viola, pan: 0.35, mute: 1, notes: [
        ["A3", 2, 0.35, \d], ["D4", 2, 0.38, \d], ["C#4", 2, 0.4, \d], ["B3", 2, 0.38, \d],
        ["D4", 2, 0.36, \d], ["D4", 2, 0.4, \d], ["E4", 4, [0.38, 0.45, 0.38], \d],
        ["F#4", 2, 0.45, \d], ["F#4", 2, 0.55, \d], ["D4", 2, 0.52, \d], ["D4", 2, 0.5, \d],
        ["C#4", 4, 0.48, \d], ["D4", 4, [0.45, 0.5, 0.38], \d],
        // middle: pizzicato on the off-beats
        [\r, 1], ["F#4", 1, 0.5, \p], [\r, 1], ["A3", 1, 0.45, \p],
        [\r, 1], ["B3", 1, 0.5, \p], [\r, 1], ["C#4", 1, 0.45, \p],
        [\r, 1], ["D4", 1, 0.5, \p], [\r, 1], ["B3", 1, 0.45, \p],
        [\r, 1], ["C#4", 1, 0.5, \p], [\r, 2],
        ["F#4", 2, 0.5, \d], ["F#4", 2, 0.65, \d], ["D4", 2, 0.7, \d], ["D4", 2, 0.65, \d],
        ["C#4", 4, 0.6, \d], ["D4", 6, [0.45, 0.75, 0.2], \d]
    ]),
    (name: \vc, instrument: \cello, pan: 0.7, notes: [
        ["D3", 4, [0.35, 0.4, 0.38], \d], ["A2", 2, 0.4, \d], ["B2", 2, 0.38, \d],
        ["G2", 2, 0.38, \d], ["F#2", 2, 0.4, \d], ["A2", 4, [0.4, 0.48, 0.4], \d],
        ["D3", 2, 0.48, \d], ["A2", 2, 0.55, \d], ["B2", 2, 0.52, \d], ["D3", 2, 0.5, \d],
        ["A2", 4, 0.5, \d], ["D3", 4, [0.48, 0.5, 0.4], \d],
        // middle: a walking pizzicato bass
        ["D3", 1, 0.6, \p], ["A2", 1, 0.5, \p], ["D3", 1, 0.55, \p], ["A2", 1, 0.5, \p],
        ["G2", 1, 0.6, \p], ["D3", 1, 0.5, \p], ["A2", 1, 0.55, \p], ["E3", 1, 0.5, \p],
        ["B2", 1, 0.6, \p], ["F#3", 1, 0.5, \p], ["G2", 1, 0.55, \p], ["D3", 1, 0.5, \p],
        ["A2", 1, 0.6, \p], ["E3", 1, 0.5, \p], ["A2", 2, 0.55, \p],
        ["D3", 2, 0.55, \d], ["A2", 2, 0.7, \d], ["B2", 2, 0.75, \d], ["D3", 2, 0.7, \d],
        ["A2", 4, 0.65, \d], ["D3", 6, [0.5, 0.8, 0.2], \d],
        // and after the chord has gone, one low D
        [\r, 0.5], ["D2", 1, 0.7, \p]
    ]),
    // The flute: a descant above the violins. It waits through the first phrase, and in the last
    // chord takes the A, the fifth the strings leave out.
    (name: \fl, instrument: \flute, pan: 0.15, notes: [
        [\r, 16],
        ["A5", 2, 0.5, \d], ["C#6", 2, 0.55, \d], ["B5", 2, 0.55, \d], ["A5", 2, 0.5, \d],
        ["C#6", 1, 0.55, \d], ["B5", 1, 0.52, \s], ["A5", 2, 0.5, \s], ["D6", 4, [0.5, 0.6, 0.45], \d],
        // over the pizzicato
        ["D6", 4, [0.45, 0.55, 0.45], \d], ["D6", 2, 0.5, \d], ["C#6", 2, 0.5, \d],
        ["B5", 2, 0.5, \d], ["D6", 2, 0.52, \d], ["C#6", 4, [0.5, 0.6, 0.5], \d],
        // the reprise, and the last chord's fifth
        ["A5", 2, 0.55, \d], ["C#6", 2, 0.65, \d], ["B5", 2, 0.7, \d], ["A5", 2, 0.65, \d],
        ["C#6", 1, 0.65, \d], ["B5", 1, 0.62, \s], ["A5", 2, 0.6, \s], ["A5", 6, [0.5, 0.75, 0.2], \d]
    ]),
    // Timpani, two drums tuned to D and A: soft rolls at the cadences, a roll swelling under the last
    // chord, and one last D with the cello's pizzicato.
    (name: \timpD, instrument: \timpani, pan: -0.1, notes: [
        [\r, 28], ["D2", 4, [0.15, 0.35, 0.2], \roll],         // closing the second phrase
        ["D2", 4, 0.35, \h], [\r, 24],                          // one soft stroke into the middle
        ["D2", 6, [0.3, 0.75, 0.15], \roll],                    // under the last chord
        [\r, 0.5], ["D2", 1, 0.45, \h, (mallet: \soft)]          // with the cello's last pizzicato
    ]),
    (name: \timpA, instrument: \timpani, pan: -0.25, notes: [
        [\r, 24], ["A2", 4, [0.15, 0.3, 0.2], \roll],          // the dominant, as the second phrase closes
        [\r, 16], ["A2", 2, 0.35, \h], ["A2", 2, 0.3, \h],       // under the pizzicato's last bar
        [\r, 8], ["A2", 4, [0.3, 0.55, 0.5], \roll]             // into the last chord
    ])
];

if(engine.isNil) { "string-engine.scd not found beside this file".error } { engine.load };

~chorale = (title: "String quartet no. 1, a chorale", file: "string-quartet", bpm: 60, ritard: (beats: 7.5, to: 40),
    room: \cathedral, master: 0.66, tunings: tunings, tuning: \ji5, pitch: pitch, parts: parts,
    // Bounded under brown (DMV-007), measured with tools/listen.py: 501 and 794 Hz rose just above it.
    masterEQ: (cuts: [[794, -3.2, 4.32], [501, -0.9, 4.32], [551, -1.0, 2.14]],          // 794 re-measured and deepened
        // A general EQ on the whole (Greg: "make the low's louder and the high's much lower"): lows up
        // below 200 Hz, highs down above 2.5 kHz, less than the organ's since the new string bodies.
        eq3: (eqLowFreq: 200, eqLowGain: 4, eqHighFreq: 2500, eqHighGain: -4)));
~sqPiece = ~chorale;
"string-quartet ready: the chorale".postln;
)
// ---- Try it: one line at a time ------------------------------------------------------

~quartet.();                                     // the chorale, live, in just intonation
~quartet.(\edo12);                               // the same in equal temperament: the chords beat
~stopQuartet.();
~render.();                                      // to ~/Desktop/string-quartet.wav instead

// The bow, per instrument (then play again):
~sqInstruments[\violin][\grit] = 0.08;           // coarser rosin: more bow noise
~sqInstruments[\violin][\muS] = 1.0;             // stickier rosin: a stronger grip
~sqInstruments[\violin][\force] = 0.05;          // too light: surface sound, the octave flickers
~sqInstruments[\violin][\force] = 0.25;          // back to the default
~sqInstruments[\cello][\vibDepth] = 0.006;       // a wider vibrato
