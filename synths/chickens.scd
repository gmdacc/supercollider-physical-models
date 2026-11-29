// Chickens, both kinds (Greg: "sounds like chickens go with that. we need more chickens"). string-engine.scd loads this file. Both play like
// the kit: a note is [\cluck, beats, dynamic].
//
// \chicken: the birds. A syrinx buzzes at a pitch that glides, and a short throat shapes it, as the people's coughs in the cathedral are
// shaped: a buzz through two resonances, and a little breath. \cluck and \bok are short, \bawk is the long rising squawk, \coo a low purr,
// \flap a burst of wings, and \crow1-4 a rooster's four syllables. A contented bird is low and soft, and pitch rises with stress (University
// of Maryland Extension, FS-1177, which also names the purr, the cackle and the gakel). Its purr rate and the wing rate are assumed. Hawaii is known for its wild chickens, Kauai above all. ~chickens.() switches the birds off and on.
//
// \pick: chicken pickin', the country guitarist's cluck. A plucked steel string (Karplus and Strong), palm-muted so it dies at once, picked
// hard and bright through a small amplifier. \x is a dead note: the fingers rest on the string and only the pop speaks. The piece fills in
// the pitched notes in its own tuning.
//
// Assumed, not measured here (DMV-045 asks that this be said): every pitch, formant and decay here.
//
// History
//   2026-11-06  Created for the Hawaiian country waltz.
//   2026-11-29  Comments checked line by line against the code; 1 corrected (the dead note's control). The sound is unchanged.

(
~sqDefs = ~sqDefs ++ [
    SynthDef(\sqCluck, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.3), vel = \vel.ir(0.7);
        var f0 = \f0.ir(560), rise = \rise.ir(1), dur = \dur.ir(0.08), f1 = \f1.ir(1150), f2 = \f2.ir(2500);
        var env = EnvGen.ar(Env([0, 1, 0.7, 0], [0.004, dur, dur * 0.5], [2, -1, -4]), doneAction: Done.freeSelf);
        var pitch = f0 * EnvGen.kr(Env([1, rise], [dur * 1.2], \sin)) * (1 + (0.02 * LFNoise1.kr(60)));
        var purr = 1 - (\purr.ir(0) * 0.8 * LFPulse.kr(14.5, 0, 0.45));              // a contented bird's flutter
        var buzz = ((Pulse.ar(pitch, 0.32) * 0.8) + (PinkNoise.ar * 0.12)) * purr;
        var throat = BPF.ar(buzz, f1, 0.22) + (BPF.ar(buzz, f2, 0.18) * 0.7);
        Out.ar(out, Pan2.ar(HPF.ar(throat, 300) * env * vel * level, pan));
    }),
    // Wings beating in a scuffle: bursts of air, about a dozen a second, and feathers.
    SynthDef(\sqFlap, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.3), vel = \vel.ir(0.7);
        var env = EnvGen.ar(Env([0, 1, 0.8, 0], [0.02, 0.4, 0.25], [1, 0, -3]), doneAction: Done.freeSelf);
        var beat = LFPulse.ar(11.5 * Rand(0.9, 1.1), 0, 0.4).lag(0.008);
        var air = BPF.ar(PinkNoise.ar, 900, 0.9) + (HPF.ar(WhiteNoise.ar, 3000) * 0.08);
        Out.ar(out, Pan2.ar(air * beat * env * vel * level, pan));
    }),
    // A palm-muted, hard-picked string. A dead note (dead 1) has almost no pitch left, only the pop.
    SynthDef(\sqPick, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.3), vel = \vel.ir(0.7);
        var f = \freq.ir(440), muted = \dead.ir(0), ring = \ring.ir(0.16) * (1 - (0.8 * muted));
        var pick = EnvGen.ar(Env.perc(0.0002, 0.002));
        var string = Pluck.ar(WhiteNoise.ar(vel), Impulse.ar(0), 0.05, 1 / f, ring, 0.1 + (0.5 * muted));
        var snap = BPF.ar(pick * WhiteNoise.ar, 2600, 0.8) * vel * 0.4;
        var amp = ((string + snap) * 3).tanh * 0.5;
        Line.kr(0, 0, 0.5, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(HPF.ar(LeakDC.ar(amp), 170) * level, pan));
    })
];

~sqInstruments[\chicken] = (kind: \drum, kit: true, pieces: (
    cluck: (def: \sqCluck, level: 0.5, args: [\f0, 560, \rise, 0.9, \dur, 0.075]),
    bok:   (def: \sqCluck, level: 0.5, args: [\f0, 470, \rise, 0.85, \dur, 0.05, \f1, 950]),
    coo:   (def: \sqCluck, level: 0.5, args: [\f0, 330, \rise, 1.12, \dur, 0.34, \f1, 720, \f2, 1500, \purr, 1]),
    flap:  (def: \sqFlap, level: 0.5),
    bawk:  (def: \sqCluck, level: 0.6, args: [\f0, 640, \rise, 1.6, \dur, 0.3, \f1, 1400, \f2, 2900]),
    crow1: (def: \sqCluck, level: 0.6, args: [\f0, 620, \rise, 1.05, \dur, 0.1, \f1, 1300, \f2, 2800]),
    crow2: (def: \sqCluck, level: 0.6, args: [\f0, 790, \rise, 1.1, \dur, 0.09, \f1, 1400, \f2, 2900]),
    crow3: (def: \sqCluck, level: 0.6, args: [\f0, 960, \rise, 1.04, \dur, 0.16, \f1, 1500, \f2, 3000]),
    crow4: (def: \sqCluck, level: 0.65, args: [\f0, 980, \rise, 0.66, \dur, 0.62, \f1, 1400, \f2, 2900]),
    // A younger bird: higher and thinner, and his long note cracks upward where the old bird's falls.
    rival1: (def: \sqCluck, level: 0.55, args: [\f0, 790, \rise, 1.05, \dur, 0.09, \f1, 1700, \f2, 3400]),
    rival2: (def: \sqCluck, level: 0.55, args: [\f0, 1010, \rise, 1.1, \dur, 0.08, \f1, 1800, \f2, 3500]),
    rival3: (def: \sqCluck, level: 0.55, args: [\f0, 1220, \rise, 1.04, \dur, 0.14, \f1, 1900, \f2, 3600]),
    rival4: (def: \sqCluck, level: 0.6, args: [\f0, 1240, \rise, 1.45, \dur, 0.42, \f1, 1900, \f2, 3600])
));
~sqInstruments[\pick] = (kind: \drum, kit: true, pieces: (x: (def: \sqPick, level: 0.3, args: [\dead, 1, \freq, 165])));

// The birds: on when the engine loads; ~chickens.() switches them for the next performance or render; ~chickens.(true) or (false) sets it.
~chickens = { |on|
    var now = on ?? { ~sqInstruments[\chicken][\off] == true };
    ~sqInstruments[\chicken][\off] = now.not;
    "the chickens: %".format(if(now) { "on" } { "off" }).postln;
    now
};
)
