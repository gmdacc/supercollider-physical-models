// Moonlight on the Coop: a night variation of Drama in the Coop (country-waltz.scd) (Greg: "I like it give me another variation, keep all the others as well").
// The notes come from that piece, taken by bars and rearranged. The fight is over, and it is night on Kauai. No drums and no rooster, a slow 84, and surf.
//
//   Moonrise   bars 1-4 of the piece      the steel, then the ukulele and a soft band from bar 3
//   He sings   her tune, bars 5-12        the winner sings it to her on the steel
//   She sings  bars 5-12 again            she sings it back on the twin fiddles
//   Quiet      bars 42-48                 she coos, and the steel comes to her note
//   Together   bars 49-65                 the two of them to the end, and the last chord rings
//
// The night is modelled here, and A Life in the Coop uses it too (coop-life.scd runs this file's setup block):
// surf (pink noise whose brightness rises and falls with a wave), crickets (a tone of about 4.6 kHz in
// bursts of pulses) and the coqui, the small frog heard in Hawaii, named for its two notes, a low "ko" and a high "kee". All of their numbers are assumed.
//
// A load draws new hops, as the parent does, so a hop can leave a breath at the end of a phrase.
//
// History
//   2026-11-07  Created.
//   2026-11-28  The night's comment says coop-life.scd uses it too.
//   2026-11-28  The Moonrise row names the ukulele and the soft band that enter at bar 3.

(
var source = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "country-waltz.scd" }.detect { |path| File.exists(path) };
var code = File.readAllString(source), start = code.find("\n(\n") + 1, stop = code.find("\n)\n", offset: start) + 2;
// The notes of bars from..to.
var slice = { |notes, from, to|
    var a = (from - 1) * 3, b = to * 3, out = [], at = 0;
    notes.do { |n|
        var s = at, e = at + n[1];
        at = e;
        if((e > a) and: { s < b }) {
            var len = min(e, b) - max(s, a);
            out = out.add(if(n[0] == \r) { [\r, len, nil, \r, n[4]] } { [n[0], len, n[2], n[3], n[4]] });
        };
    };
    out
};
var bars = { |n| [[\r, n * 3]] };
var named = { |parts, name| parts.detect { |p| p[\name] == name } [\notes] };
// A fiddle line for the steel: a pick on each bar's ONE, and everything else slides. Blue notes become the note they bend to.
var plain = { |t| if(t.includes($~)) { t[0].asString ++ "#" ++ t.last } { t } };
var sung = { |notes|
    var at = 0;
    notes.collect { |n, i|
        var one = (at % 3) == 0, last = i == (notes.size - 1), d = n[2].asArray[0], out;
        out = case
        { n[0] == \r } { [\r, n[1]] }
        { one } { [plain.(n[0]), n[1], 0.84, \p, (vol: [1, 0.06])] }
        { last } { [plain.(n[0]), n[1], d, \sl, (vol: [0, 1.6])] }
        { [plain.(n[0]), n[1], d, \sl] };
        at = at + n[1];
        out
    }
};
// The form, for a part: what it plays in each of the five sections.
var form = { |moonrise, heSings, sheSings, quiet, together| moonrise ++ heSings ++ sheSings ++ quiet ++ together };
var band = { |p| form.(slice.(p, 1, 4), slice.(p, 5, 12), slice.(p, 5, 12), slice.(p, 42, 48), slice.(p, 49, 65)) };
var softer = { |notes, by| notes.collect { |n| if(n[0] == \r) { n } { [n[0], n[1], n[2] * by, n[3], n[4]] } } };
var src, steelLine, night, crickets, coqui, surf, parts, spaced;

code.copyRange(start, stop).compile.value;                       // the piece, and with it the engine
src = ~countryWaltz[\parts];

~sqDefs = ~sqDefs ++ [
    SynthDef(\sqSurf, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.1), vel = \vel.ir(0.7), dur = \dur.ir(9);
        var wave = EnvGen.kr(Env([0, 1, 0.5, 0], [dur * 0.4, dur * 0.2, dur * 0.4], \sin), doneAction: Done.freeSelf);
        var sea = LPF.ar(PinkNoise.ar, 250 + (1500 * wave * wave)) + (HPF.ar(PinkNoise.ar, 3000) * 0.05 * wave);
        Out.ar(out, Pan2.ar(sea * wave * vel * level, pan));
    }),
    SynthDef(\sqCricket, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.02), vel = \vel.ir(0.7), f = \freq.ir(4600);
        var env = EnvGen.kr(Env.linen(0.005, 0.11, 0.02), doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(SinOsc.ar(f) * LFPulse.kr(34, 0, 0.5).lag(0.002) * env * vel * level, pan));
    }),
    SynthDef(\sqCoqui, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.02), vel = \vel.ir(0.7);
        var pitch = EnvGen.kr(Env([1150, 1150, 2150, 2050], [0.1, 0.02, 0.2]));
        var env = EnvGen.kr(Env([0, 1, 0.3, 1, 0], [0.01, 0.1, 0.03, 0.2], -2), doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(SinOsc.ar(pitch) * env * vel * level, pan));
    })
];
~sqInstruments[\night] = (kind: \drum, kit: true, pieces: (
    surf: (def: \sqSurf, level: 0.09), cricket: (def: \sqCricket, level: 0.016), coqui: (def: \sqCoqui, level: 0.022)));

// Events every so many beats, each with a chance and a little wander on the 16th grid.
spaced = { |what, every, count, d, chance, offset = 0|
    var out = [[\r, offset]], at = offset;
    count.do { var take = chance.coin, gap = every + ([0, 0.25, 0.5, 1].choose); out = out.add([if(take) { what } { \r }, gap, d]); at = at + gap };
    out
};
crickets = spaced.(\cricket, 2, 62, 0.7, 0.8) ;
coqui = spaced.(\coqui, 5, 26, 0.7, 0.75, 3);
surf = spaced.(\surf, 13, 11, 0.8, 1);

steelLine = form.(slice.(named.(src, \steel), 1, 4), sung.(slice.(named.(src, \fiddle), 5, 12)), bars.(8), slice.(named.(src, \steel), 42, 48), slice.(named.(src, \steel), 49, 65));

parts = [
    (name: \fiddle, instrument: \violin, pan: -0.16, fader: 5, sway: 0.3, lag: 0.03, vib: 0.5, eq: (presGain: 2),
        notes: form.(bars.(4), bars.(8), slice.(named.(src, \fiddle), 5, 12), slice.(named.(src, \fiddle), 42, 48), slice.(named.(src, \fiddle), 49, 65))),
    (name: \fiddle2, instrument: \violin, pan: 0.16, fader: 4, sway: 0.3, lag: 0.03, vib: 0.5, eq: (presGain: 2),
        notes: form.(bars.(4), bars.(8), slice.(named.(src, \fiddle2), 5, 12), slice.(named.(src, \fiddle2), 42, 48), slice.(named.(src, \fiddle2), 49, 65))),
    (name: \steel, instrument: \steel, pan: 0.3, fader: 4, notes: steelLine),
    (name: \steel2, instrument: \steel, pan: 0.42, fader: 2, notes: ~countryWaltz[\underSixth].(steelLine)),
    (name: \vn2, instrument: \violin, pan: -0.45, fader: -7, notes: band.(named.(src, \vn2))),
    (name: \va, instrument: \viola, pan: 0.45, fader: -6, notes: band.(named.(src, \va))),
    (name: \vc, instrument: \cello, pan: 0.05, fader: -2, notes: band.(named.(src, \vc))),
    (name: \uke, instrument: \uke, pan: -0.3, fader: -6, notes: softer.(band.(named.(src, \uke)), 0.75)),
    (name: \coos, instrument: \chicken, pan: 0.5, loose: 0.03, notes: form.(bars.(4), bars.(8), slice.(named.(src, \coos), 5, 12), bars.(7), slice.(named.(src, \lastWord), 49, 65))),
    (name: \crickets, instrument: \night, pan: -0.6, loose: 0.04, notes: crickets),
    (name: \coqui, instrument: \night, pan: 0.65, loose: 0.04, notes: coqui),
    (name: \surf, instrument: \night, pan: 0, notes: surf)
];

~coopMoonlight = ~countryWaltz.copy;
~coopMoonlight[\title] = "Moonlight on the Coop";
~coopMoonlight[\file] = "coop-moonlight";
~coopMoonlight[\parts] = parts;
~coopMoonlight[\bpm] = 84;
~coopMoonlight[\ritard] = (beats: 6, to: 66);
~coopMoonlight[\tail] = 10;
~coopMoonlight[\master] = 0.62;
~sqPiece = ~coopMoonlight;
"coop-moonlight ready: % parts, % beats".format(parts.size, parts.collect { |p| p[\notes].sum { |n| n[1] } }).postln;
)

// Try it, after running the block above:
~quartet.();                                     // live
~stopQuartet.();
~render.();                                      // to ~/Desktop/coop-moonlight.wav
