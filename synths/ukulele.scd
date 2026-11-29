// A ukulele, modelled (Greg: "A hawaiian feel is developing. let's run with it."). string-engine.scd loads this file; a piece uses it as
// instrument \uke, playing it like the kit: a note is [\D, beats, dynamic], and the piece fills in `pieces`, one per chord, with
// the four strings' frequencies in its own tuning. \Du is the same chord strummed upward.
//
// Four nylon strings, each a plucked string (Karplus and Strong, the built-in Pluck UGen): a burst of noise circulating in a delay as
// long as the period, losing its highs at each pass. Nylon rings briefly and darkly. A strum reaches the strings one after another,
// about gap seconds apart (closer for a harder strum), top to bottom on the way down. The strings then ring a small hollow box.
//
// Assumed, not measured here (DMV-045 asks that this be said): the decay, the darkness, the gap and the box.
//
// History
//   2026-11-06  Created for the country waltz.
//   2026-11-29  Comments checked line by line against the code; 1 corrected (the strum's spacing). The sound is unchanged.

(
~sqDefs = ~sqDefs ++ [
    SynthDef(\sqUke, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.3), vel = \vel.ir(0.7);
        var freqs = [\f1.ir(440), \f2.ir(294), \f3.ir(370), \f4.ir(440)], up = \up.ir(0), gap = \gap.ir(0.011) * (1.4 - (0.6 * vel));
        var strings = freqs.collect { |f, i|
            var order = (i * (1 - up)) + ((3 - i) * up);                         // up 1 strums the other way
            var pick = TDelay.ar(Impulse.ar(0), 0.001 + (order * gap));
            Pluck.ar(LPF.ar(WhiteNoise.ar(vel), 1800 + (3000 * vel)), pick, 0.05, 1 / f, 1.5, 0.42);
        };
        var sum = strings.sum;
        var box = Klank.ar(`[[410, 760, 1350], [0.05, 0.03, 0.015], [0.03, 0.02, 0.012]], sum);
        Line.kr(0, 0, 1.8, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(sum + box) * level, pan));
    })
];

~sqInstruments[\uke] = (kind: \drum, kit: true, pieces: ());

// banjo-synth: first meant as a banjo, it came out clean and bright, more a synthesizer, and Greg kept it ("it doesn't sound like a banjo. but I like it", "keep this as
// banjo-synth"). A piece fills in the notes it needs. The true banjo is banjo.scd.
~sqDefs = ~sqDefs ++ [
    SynthDef(\sqBanjoSynth, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.3), vel = \vel.ir(0.7), f = \freq.ir(440);
        var string = Pluck.ar(WhiteNoise.ar(vel), Impulse.ar(0), 0.05, 1 / f, 1.1, 0.16);
        var head = Klank.ar(`[[340, 780, 1320, 2150], [0.05, 0.04, 0.03, 0.02], [0.05, 0.04, 0.03, 0.02]], string);
        Line.kr(0, 0, 1.3, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(HPF.ar(LeakDC.ar((string * 0.6) + head), 160) * level, pan));
    })
];
~sqInstruments[\banjoSynth] = (kind: \drum, kit: true, pieces: ());
)
