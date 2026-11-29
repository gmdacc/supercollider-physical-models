// A true banjo, modelled (Greg: "build the true banjo"). string-engine.scd loads this file; a piece uses it as instrument \banjo, played like the kit, a note being
// [\D4, beats, dynamic], after asking ~sqBanjoNotes for the notes it needs in its own tuning. The earlier, cleaner sound he liked lives on as \banjoSynth, in ukulele.scd.
//
// The acoustics are Woodhouse, Politzer and Mansour, "Acoustics of the banjo", Acta Acustica 5 (2021). A banjo is a steel string on a bridge standing on a drum head:
//   The head    a membrane, not a plate: its modes crowd together as frequency rises, about 50 Hz apart at 1 kHz and 10 Hz at 5 kHz, where a guitar top's stay about 60 Hz.
//               A bare banjo head weighs 18 g against a guitar top's 200 g. Its material damping is very low, and its Q rises with frequency.
//   Formants    the bridge's mass (1.5 g) and stiffness shape those modes: a broad peak around 500-800 Hz, a dip near 2.4 kHz and a second peak around 3.5 kHz. This is the twang.
//   The bark    the head's admittance is far higher than a guitar's, so the string gives up its energy fast, and far more of it becomes sound: loud and short.
//   The pluck   metal picks near the bridge. The string starts as a triangle peaked close to one end, which is the shape loaded into the delay line (VarSaw), so pluck
//               position is modelled, with its comb of missing harmonics.
//
// As with the string bodies, the head's modes are drawn at random from those statistics (seed) with mixed signs, and thinned where they overlap: the paper's density
// needs about 360 modes to 6 kHz, far too many for one note, and the ear cannot hear them apart once they overlap.
//
// Assumed, not measured here (DMV-045 asks that this be said): the formants' exact heights, the Q curve's numbers, the ring times and the pick position.
//
// History
//   2026-11-07  Created.
//   2026-11-28  The Formants comment describes the table below (a dip near 2.4 kHz, a peak around 3.5 kHz).

(
var modes = {
    var saved = thisThread.randData, list = [], f = 280;
    // Formants: [Hz, dB].
    var shape = [[280, -10], [500, -1], [650, 0], [800, -2], [1500, -9], [2400, -13], [3000, -9], [3500, -5], [4500, -13], [7000, -24]];
    var dbAt = Env(shape.flop[1], shape.flop[0].log2.differentiate.drop(1));
    thisThread.randSeed = 41;
    while { f < 7000 } {
        var q = 22 + (f / 70);                                    // Q rises with frequency
        var spacing = max(50000 / f, f / (q * 0.9));              // the membrane's density, thinned where modes overlap
        var hz = f + (spacing * 0.4.rand2), t60 = 2.2 * q / hz;
        list = list.add([hz, t60, dbAt.at(hz.log2 - shape[0][0].log2).dbamp * (spacing / t60).sqrt * rrand(0.7, 1.3) * [-1, 1].choose]);
        f = f + spacing;
    };
    thisThread.randData = saved;
    list
}.value;

~sqDefs = ~sqDefs ++ [
    SynthDef(\sqBanjo, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.3), vel = \vel.ir(0.7), f = \freq.ir(294), near = \near.ir(0.11);
        var ring = \ring.ir(1) * (0.22 + (46 / f));                                            // the head takes the energy fast, the high strings soonest
        var shape = VarSaw.ar(f, 0, near) * vel;                                               // the string at the moment the pick lets go
        var string = Pluck.ar(shape, Impulse.ar(0), 0.05, 1 / f, ring, 0.05);
        var click = BPF.ar(EnvGen.ar(Env.perc(0.0002, 0.0015)) * WhiteNoise.ar, 3400, 0.7) * vel * 0.35;   // the metal pick
        var force = (string - Delay1.ar(string)) * 5;                                          // the head feels the string's slope at the bridge, not its place
        var head = Klank.ar(`[modes.collect(_[0]), modes.collect(_[2]), modes.collect(_[1])], force + click);
        Line.kr(0, 0, ring + 0.5, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(HPF.ar(LeakDC.ar(head), 150) * level, pan));
    })
];
~sqInstruments[\banjo] = (kind: \drum, kit: true, pieces: ());

// Make the notes a piece needs, each a piece of the instrument named after its note. pitch and cents: the piece's own.
~sqBanjoNotes = { |names, pitch, cents|
    names.do { |n| ~sqInstruments[\banjo][\pieces][n.asSymbol] = (def: \sqBanjo, level: 0.0005, args: [\freq, pitch.(n, cents)]) };
};
)
