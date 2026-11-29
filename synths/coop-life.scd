// A Life in the Coop: what came after Drama in the Coop (Greg: "so continue the story. they get married have a honeymoon, then the kids come. then the career. he's too
// busy. Then the grandchildren. And finally a slow peaceful death surrounded by loved ones.", "he's too busy, they grow apart, then come back together. and enjoy their
// golden years", "surrounded by loved ones"). The hen is still the twin fiddles and the winner still the steel, and her tune from country-waltz.scd runs through it all.
//
//   Bars     bpm     scene
//   1-16     80      The wedding: the organ, her tune, his tune with it, bells.
//   17-28    84      The honeymoon: he sings it to her in the moonlight, and she sings it back.
//   29-40    132     The kids: peeping chicks, the true banjo, her tune plucked small and fast.
//   41-56    150     The career: he is too busy. The steel ticks along even and rigid, with no ONE, the thing this waltz was written against. She calls, he does not answer, and his chords grind harder, in tune.
//   57-64    70      Apart: the two far apart in the stereo field, her tune in B minor, the gaps wide, his notes off the beat.
//   65-72    76      Back together: the ticking stops. Silence. He finds her note, and the third comes back, pure.
//   73-88    88      The golden years: the waltz again, slower and warm, on the porch with the crickets.
//   89-100   132     The grandchildren: the kids' music again, bigger, with two banjos, and one last hop.
//   101-117  60, slowing to 40   The end: his heart slows. The family comes in around him, one by one, on all sides. He fades; she lets go.
//                    Then quiet, and far off a young rooster crows at a new morning, and his heart beats once more, faintly.
//
// It renders in a few minutes; ~render.() writes ~/Desktop/coop-life.wav. A load draws new hops in her tune, as the parent does.
//
// History
//   2026-11-07  Dissonant chords in the career, in the piece's own tuning (Greg: "we shouldn't just go out of tune. use dissonant chords in the tuning"), replacing a first try with notes outside the scale. A second cello under them (Greg: "yes bring up the bass"), resting on the A and B bars, which the cello's body already carries.
//   2026-11-07  The double bass (Greg: "can we add a double bass?"), the new instrument in string-engine.scd: it doubles the cello an octave down all through, and takes over the second cello's job.
//   2026-11-07  Chords under the career (Greg: "there is an arpegio that never changes chord for a few bars. I think we could use some harmonic variation there").
//   2026-11-07  The banjo up on the porch (Greg: "i missed it rais the porch level").
//   2026-11-07  The true banjo (Greg: "add the banjo"): the kids' rolls, the end of the golden years, and with banjo-synth for the grandchildren.
//   2026-11-07  Fewer slides on the steel, and quicker (Greg: "rein in some of those slides"). His slide to her note at bar 67 stays.
//   2026-11-07  Created.
//   2026-11-29  Comments checked line by line against the code; 3 corrected (the end runs to bar 117, what ones and put do). The music is unchanged.

(
var source = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "coop-moonlight.scd" }.detect { |path| File.exists(path) };
var code = File.readAllString(source), start = code.find("\n(\n") + 1, stop = code.find("\n)\n", offset: start) + 2;
var lines = (), cursor = ();
// Lay notes into a part from the start of a bar, or from where the part has got to if that is later. Rests fill the gaps.
var put = { |name, bar, notes|
    var at = cursor[name] ? 0, beat = (bar - 1) * 3;
    if(beat > at) { lines[name] = (lines[name] ? []) ++ [[\r, beat - at]]; at = beat };
    lines[name] = (lines[name] ? []) ++ notes;
    cursor[name] = at + notes.sum { |n| n[1] };
};
var slice = { |notes, from, to|
    var a = (from - 1) * 3, b = to * 3, out = [], at = 0;
    notes.do { |n|
        var s = at, e = at + n[1];
        at = e;
        if((e > a) and: { s < b }) {
            var len = min(e, b) - max(s, a);
            out = out.add(if(n[0] == \r) { [\r, len] } { [n[0], len, n[2], n[3], n[4]] });
        };
    };
    out
};
var plain = { |t| if(t.includes($~)) { t[0].asString ++ "#" ++ t.last } { t } };
// Her tune on the steel: every note picked, and only the last note of every other bar slid into, quickly (Greg: "rein in some of those slides").
var quickSlide = { |tok, len, d| if(len > 0.25) { [[tok, 0.25, d, \sl], [tok, len - 0.25, d, \hold]] } { [[tok, len, d, \sl]] } };
var sung = { |notes, d = 0.8|
    var at = 0;
    notes.collect { |n, i|
        var one = (at % 3) == 0, bar = (at / 3).floor.asInteger, tok, end, out;
        end = at + n[1];
        out = case
        { n[0] == \r } { [[\r, n[1]]] }
        { one } { [[plain.(n[0]), n[1], d, \p, (vol: [1, 0.08])]] }
        { bar.odd and: { (end % 3) == 0 } } { quickSlide.(plain.(n[0]), n[1], n[2].asArray[0] * 0.95) }
        { [[plain.(n[0]), n[1], n[2].asArray[0] * 0.95, \p]] };
        at = end;
        out
    }.flatten(1)
};
var scale = { |notes, by| notes.collect { |n| if(n[0] == \r) { n } { [n[0], n[1], n[2] * by, n[3], n[4]] } } };
// Plucked small: every note a pizzicato.
var pecked = { |notes| notes.collect { |n| if(n[0] == \r) { n } { [n[0], n[1], n[2].asArray[0].min(0.8), \p] } } };
var bass = (D: ["D2", "A2"], G: ["G2", "D3"], A: ["A2", "E3"], B: ["B2", "F#3"]);
var pad = (D: ["F#4", "D4"], G: ["G4", "B3"], A: ["E4", "C#4"], B: ["F#4", "D4"]);
var rollTones = (D: ["D4", "F#4", "A4", "D5"], G: ["D4", "G4", "B4", "D5"], A: ["C#4", "E4", "A4", "C#5"], B: ["D4", "F#4", "B4", "D5"]);
var organTones = (D: ["D2", "A4", "F#4"], G: ["G2", "B4", "G4"], A: ["A2", "C#5", "E4"], B: ["B2", "B4", "F#4"]);
var tuneChords = [\D, \A, \D, \A, \D, \A, \G, \A];
var band = { |chords, bar, d = 1, walk = true|            // cello and ukulele from `bar`, a chord to the bar: the ONE, then the lift
    chords.do { |c, i|
        var u = (c.asString ++ "u").asSymbol, b = bass[c];
        put.(\vc, bar + i, [[b[0], 1.25, 0.9 * d, \p], [b[1], 0.75, 0.5 * d, \p], [b[0], 1, 0.44 * d, \p]]);
        put.(\uke, bar + i, [[c, 1.25, 0.86 * d], [u, 0.75, 0.46 * d], [c, 0.5, 0.56 * d], [u, 0.5, 0.42 * d]]);
    };
};
var pads = { |chords, bar, d = 0.5|
    chords.do { |c, i|
        put.(\vn2, bar + i, [[pad[c][0], 3, [d * 0.8, d, d * 0.8], \d]]);
        put.(\va, bar + i, [[pad[c][1], 3, [d * 0.8, d, d * 0.8], \d]]);
    };
};
var organ = { |chords, bar, d = 0.6, each = 3|
    chords.do { |c, i|
        var t = organTones[c];
        put.(\organPedal, bar + (i * (each / 3)), [[t[0], each, d, \d]]);
        put.(\organHigh, bar + (i * (each / 3)), [[t[1], each, d, \s]]);
        put.(\organLow, bar + (i * (each / 3)), [[t[2], each, d, \s]]);
    };
};
var banjoBars = { |chords, bar, d = 1, who = \banjo|                // a forward roll, six eighths to the bar, the thumb dropping to the high drone
    chords.do { |c, i|
        var t = rollTones[c].collect(_.asSymbol);
        put.(who, bar + i, [[t[0], 0.5, 0.92 * d], [t[1], 0.5, 0.58 * d], [t[3], 0.5, 0.68 * d], [\A4, 0.5, 0.72 * d], [t[2], 0.5, 0.56 * d], [t[3], 0.5, 0.6 * d]]);
    };
};
var ones = { |name, bar, count, what, d, also|                    // a drum on each ONE, held for the bar (also is not used)
    count.do { |i| put.(name, bar + i, [[what, 3, d]]) };
};
var brushes = { |bar, count, d = 0.6|
    count.do { |i| put.(\hand, bar + i, [[\r, 1.25], [\brush, 0.75, d], [\brush, 0.5, d * 0.7], [\r, 0.5]]) };
};
// Scattered sounds: from bar, for so many beats, about every so many beats, with a chance.
var scatter = { |name, bar, beats, every, what, d, chance = 0.8|
    var notes = [], at = 0;
    while { at < beats } {
        var gap = every + [0, 0.25, 0.5, 0.75].choose;
        notes = notes.add([if(chance.coin) { what } { \r }, gap, d]);
        at = at + gap;
    };
    put.(name, bar, notes);
};
var named = { |parts, name| parts.detect { |p| p[\name] == name } [\notes] };
var src, her, her2, his, hisLow, longs, parts;

code.copyRange(start, stop).compile.value;                       // moonlight, the country waltz, and the engine
src = ~countryWaltz[\parts];

~sqDefs = ~sqDefs ++ [
    // A church bell: its partials, with the hum and the minor third that make a bell a bell.
    SynthDef(\sqBell, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.05), vel = \vel.ir(0.7), f = \freq.ir(587);
        var strike = EnvGen.ar(Env.perc(0.001, 0.008)) * BrownNoise.ar * vel;
        var ring = Klank.ar(`[[0.5, 1, 1.2, 1.5, 2, 2.51, 3.01], [0.6, 1, 0.6, 0.3, 0.5, 0.25, 0.15], [5, 3.6, 2.6, 2, 1.6, 1.1, 0.8]], strike, f);
        Line.kr(0, 0, 5.5, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(ring) * level, pan));
    })
];
~sqInstruments[\bell] = (kind: \drum, kit: true, pieces: ());
[\D5, \A4, \F5, \B4].do { |n, i|
    var token = ["D5", "A4", "F#5", "B4"][i];
    ~sqInstruments[\bell][\pieces][n] = (def: \sqBell, level: 0.05, args: [\freq, ~countryWaltz[\pitch].(token, ~countryWaltz[\tunings][\ji5])]);
};
~sqInstruments[\chicken][\pieces][\peep] = (def: \sqCluck, level: 0.3, args: [\f0, 2900, \rise, 1.25, \dur, 0.05, \f1, 3100, \f2, 4800]);
(rollTones.values.flatten.asSet.asArray ++ ["A4"]).do { |n|
    ~sqInstruments[\banjoSynth][\pieces][n.asSymbol] = (def: \sqBanjoSynth, level: 0.32, args: [\freq, ~countryWaltz[\pitch].(n, ~countryWaltz[\tunings][\ji5])]);
};
~sqBanjoNotes.(rollTones.values.flatten.asSet.asArray ++ ["A4"], ~countryWaltz[\pitch], ~countryWaltz[\tunings][\ji5]);

her = slice.(named.(src, \fiddle), 5, 12);
her2 = slice.(named.(src, \fiddle2), 5, 12);
his = sung.(her);
hisLow = ~countryWaltz[\underSixth].(his);
longs = ["F#5", "E5", "F#5", "E5", "D5", "A5", "G5", "E5"];        // her tune, reduced to one note a bar

// ---- 1-16 The wedding ------------------------------------------------------------------------------
organ.(tuneChords ++ tuneChords, 1, 0.6);
put.(\fiddle, 1, her);
put.(\fiddle2, 1, her2);
put.(\fiddle, 9, her);
put.(\fiddle2, 9, her2);
put.(\steel, 9, his);
put.(\steel2, 9, hisLow);
pads.(tuneChords, 9, 0.5);
put.(\bells, 13, [[\D5, 1, 0.8], [\A4, 1, 0.7], [\F5, 1, 0.75], [\B4, 1, 0.7], [\D5, 1, 0.85], [\A4, 1, 0.7], [\D5, 2, 0.9], [\F5, 1, 0.75], [\A4, 1, 0.7], [\B4, 1, 0.75], [\D5, 2, 0.95]]);

// ---- 17-28 The honeymoon ---------------------------------------------------------------------------
put.(\steel, 17, his);
put.(\steel2, 17, hisLow);
put.(\steel, 25, [[\r, 12, nil, \r, (vol: [0, 2])]]);
put.(\steel2, 25, [[\r, 12, nil, \r, (vol: [0, 2])]]);
put.(\fiddle, 21, scale.(her, 0.8));
put.(\fiddle2, 21, scale.(her2, 0.8));
band.(tuneChords ++ [\D, \A, \G, \A], 17, 0.5);
put.(\surf, 17, [[\surf, 13, 0.8], [\surf, 13, 0.8], [\surf, 12, 0.7]]);
scatter.(\crickets, 17, 36, 2, \cricket, 0.7);
scatter.(\coqui, 19, 30, 6, \coqui, 0.7);
scatter.(\hens, 17, 36, 7, \coo, 0.7);

// ---- 29-40 The kids --------------------------------------------------------------------------------
put.(\fiddle, 29, pecked.(her) ++ pecked.(slice.(her, 1, 4)));
put.(\fiddle2, 29, pecked.(her2) ++ pecked.(slice.(her2, 1, 4)));
banjoBars.(tuneChords ++ [\D, \A, \G, \A], 29);
band.(tuneChords ++ [\D, \A, \G, \A], 29, 0.8);
ones.(\kick, 29, 12, \kick, 0.8);
brushes.(29, 12, 0.6);
scatter.(\peeps, 29, 36, 0.75, \peep, 0.7, 0.75);
scatter.(\peeps2, 30, 33, 1, \peep, 0.65, 0.7);
scatter.(\hens, 29, 36, 2.5, \cluck, 0.6, 0.7);

// ---- 41-56 The career: even, rigid, no ONE ---------------------------------------------------------
// The chords move under him and grind harder as he gets busier (Greg: "there is an arpegio that never changes chord for a few bars. I think we could use some harmonic
// variation there", "use dissonant chords in the tuning"). The rhythm stays even, with no ONE. Every note is in the piece's own scale, so nothing is out of tune: the
// dissonance is its true semitones (C#-D, F#-G, 16/15), sevenths and the tritone G-C# (45/32), and more of them pile up as the scene goes on. E never sounds with G or B,
// the scale's only sour pairs. The chords quicken at bar 47, and her notes rub against his: her F# on his G, her last D on his C#. Then the bass walks down the
// scale, G, F#, E, D, C#, to the B of the next scene, and the last chord's semitones and tritone close onto B minor.
//   [cello, second violins, violas, the steel's four notes]
[
    ["D3", ["A4", "D5"], ["D4", "A3"], ["D5", "E5", "F#5", "A5"]],           // 41  D
    ["D3", ["A4", "C#5"], ["D4", "A3"], ["C#5", "E5", "F#5", "A5"]],         // 42  D major 7: the first semitone
    ["G2", ["G4", "D5"], ["D4", "B3"], ["D5", "F#5", "G5", "B5"]],           // 43  G major 7
    ["G2", ["G4", "D5"], ["D4", "B3"], ["D5", "F#5", "G5", "B5"]],           // 44  she calls
    ["A2", ["G4", "C#5"], ["C#4", "A3"], ["C#5", "G5", "A5", "B5"]],         // 45  A9: the first tritone
    ["A2", ["G4", "C#5"], ["C#4", "A3"], ["C#5", "G5", "A5", "B5"]],         // 46
    ["B2", ["F#4", "D5"], ["D4", "B3"], ["C#5", "D5", "F#5", "B5"]],         // 47  B minor with C#
    ["G2", ["G4", "C#5"], ["D4", "B3"], ["C#5", "D5", "G5", "A5"]],          // 48  G with C#, A and her F#: both semitones and the tritone
    ["F#2", ["A4", "C#5"], ["C#4", "A3"], ["C#5", "D5", "F#5", "A5"]],      // 49  D major 7 over F#, and her E: C#, D, E together
    ["A2", ["G4", "C#5"], ["C#4", "A3"], ["C#5", "D5", "G5", "A5"]],         // 50  A with D, G and C#
    ["B2", ["F#4", "D5"], ["D4", "B3"], ["C#5", "D5", "G5", "B5"]],          // 51  B minor with C# and G
    ["G3", ["F#4", "C#5"], ["D4", "B3"], ["C#5", "D5", "F#5", "G5"]],        // 52  G major 7 with C#, the bass walks down
    ["F#3", ["A4", "C#5"], ["C#4", "A3"], ["C#5", "F#5", "G5", "A5"]],      // 53  F# with G on top of it
    ["E3", ["A4", "C#5"], ["D4", "A3"], ["C#5", "E5", "F#5", "A5"]],         // 54  her last D, between his C# and E
    ["D3", ["G4", "C#5"], ["D4", "A3"], ["C#5", "F#5", "G5", "A5"]],         // 55  D with C#, F#, G
    ["C#3", ["G4", "B4"], ["D4", "B3"], ["C#5", "F#5", "G5", "B5"]]         // 56  the worst of it, over C#, and her D
].do { |row, i|
    var root = row[0], high = row[1], low = row[2], busy = row[3], heavy = if(i < 11) { 0.7 } { 0.85 };
    put.(\hand, 41 + i, [[\cross, 1, 0.56], [\cross, 1, 0.56], [\cross, 1, 0.56]]);
    put.(\vc, 41 + i, 3.collect { [root, 1, heavy, \p] });
    put.(\vn2, 41 + i, 6.collect { |k| [if(k.even) { high[0] } { high[1] }, 0.5, 0.42, \st] });
    put.(\va, 41 + i, 6.collect { |k| [if(k.even) { low[0] } { low[1] }, 0.5, 0.4, \st] });
    put.(\busy, 41 + i, 12.collect { |k| [busy.wrapAt(k + (i * 3)), 0.25, 0.42 + (i * 0.018), \p] }.collect { |n, k| if(k == 0) { n ++ [(vol: [0.9, 0.05])] } { n } });
};
put.(\alone, 44, [["A5", 6, [0.5, 0.7, 0.4], \d], [\r, 6], ["F#5", 3, 0.6, \d], ["E5", 3, 0.56, \d], [\r, 12], ["D5", 9, [0.5, 0.62, 0.3], \d]]);    // she calls

// ---- 57-64 Apart -----------------------------------------------------------------------------------
put.(\alone, 57, [["B4", 3, 0.5, \d], ["A4", 3, 0.46, \d], ["F#4", 6, [0.46, 0.5, 0.3], \d], [\r, 6], ["D5", 3, 0.44, \d], ["B4", 3, 0.42, \d]]);
put.(\busy, 57, [[\r, 1.5], ["D5", 1.5, 0.5, \p, (vol: [0.5, 0.2])], [\r, 7.5], ["A4", 1.5, 0.42, \p], [\r, 7.5], ["D5", 1.5, 0.36, \p, (vol: [0, 2])]]);
put.(\vc, 57, [["B2", 12, 0.4, \p], ["B2", 12, 0.36, \p]]);
put.(\va, 57, [["D4", 12, [0.26, 0.34, 0.26], \d], ["D4", 12, [0.26, 0.3, 0.2], \d]]);
4.do { |i| put.(\hand, 57 + (i * 2), [[\r, 2], [\cross, 1, 0.3 - (i * 0.05)], [\r, 3]]) };

// ---- 65-72 Back together ---------------------------------------------------------------------------
put.(\alone, 66, [["A5", 9, [0.4, 0.5, 0.42], \d]]);                                         // she holds her note
put.(\steel, 66, [[\r, 1.5], ["A4", 1.5, 0.75, \p, (vol: [1, 0.3])], ["A5", 3, 0.7, \sl], ["A5", 3, 0.7, \hold]]);       // and he finds it: one note
put.(\steel2, 67, [["F#5", 0.25, 0.1, \p, (vol: [0.6, 1.5])], ["F#5", 2.75, 0.6, \hold], ["F#5", 3, 0.7, \hold]]);        // and the third comes back, pure
put.(\fiddle, 69, slice.(her, 1, 4));
put.(\fiddle2, 69, slice.(her2, 1, 4));
put.(\steel, 69, [["A5", 3, 0.7, \hold], ["G5", 3, 0.7, \sl], ["A5", 3, 0.7, \sl], ["E5", 3, 0.7, \sl]]);
put.(\steel2, 69, [["F#5", 3, 0.7, \hold], ["E5", 3, 0.7, \sl], ["F#5", 3, 0.7, \sl], ["C#5", 3, 0.7, \sl]]);
pads.([\D, \A, \D, \A], 69, 0.5);

// ---- 73-88 The golden years ------------------------------------------------------------------------
put.(\fiddle, 73, scale.(her, 0.9) ++ scale.(her, 0.92));
put.(\fiddle2, 73, scale.(her2, 0.9) ++ scale.(her2, 0.92));
(longs ++ longs).do { |n, i|
    var line = if(i % 4 == 3) { quickSlide.(n, 3, 0.7) } { [[n, 3, 0.7, \p] ++ (if(i == 0) { [(vol: [1, 0.1])] } { [] })] };
    put.(\steel, 73 + i, line);
    put.(\steel2, 73 + i, ~countryWaltz[\underSixth].(line));
};
band.(tuneChords ++ tuneChords, 73, 0.72);
ones.(\kick, 73, 16, \kick, 0.56);
brushes.(73, 16, 0.42);
pads.(tuneChords, 81, 0.4);
banjoBars.(tuneChords, 81, 1.25);                                                             // on the porch
scatter.(\crickets, 73, 48, 2.5, \cricket, 0.6);
scatter.(\hens, 73, 48, 8, \coo, 0.7);

// ---- 89-100 The grandchildren ----------------------------------------------------------------------
put.(\steel, 89, [["A5", 36, 0.5, \hold, (vol: [0, 3])]]);
put.(\steel2, 89, [["F#5", 36, 0.5, \hold, (vol: [0, 3])]]);
put.(\fiddle, 89, pecked.(her) ++ pecked.(slice.(her, 1, 4)));
put.(\fiddle2, 89, pecked.(her2) ++ pecked.(slice.(her2, 1, 4)));
banjoBars.(tuneChords ++ [\D, \A, \G, \A], 89, 1.05);
banjoBars.(tuneChords ++ [\D, \A, \G, \A], 89, 0.95, \synth);                                // both banjos: the family has grown
band.(tuneChords ++ [\D, \A, \G, \A], 89, 0.9);
ones.(\kick, 89, 7, \kick, 0.9);
put.(\kick, 96, [[\kick, 1, 0.5], [\r, 2]]);                                                  // the crouch, and the air
put.(\kick, 97, [[\kick, 3, 1]]);                                                             // one last hop
ones.(\kick, 98, 3, \kick, 0.9);
brushes.(89, 12, 0.7);
put.(\crash, 97, [[\crash, 3, 0.85]]);
scatter.(\peeps, 89, 36, 0.5, \peep, 0.75, 0.8);
scatter.(\peeps2, 89, 36, 0.75, \peep, 0.7, 0.8);
scatter.(\hens, 89, 36, 2, \cluck, 0.65, 0.75);

// ---- 101-117 The end -------------------------------------------------------------------------------
// Her tune, one long note to the bar, and his beside it, with the organ very soft and his heart.
longs.do { |n, i|
    put.(\fiddle, 101 + i, [[n, 3, [0.4, 0.5, 0.36], \d]]);
    put.(\fiddle2, 101 + i, ~countryWaltz[\underSixth].([[n, 3, [0.36, 0.44, 0.32], \d]]));
    put.(\steel, 101 + i, [[n, 0.25, 0.6, \sl, if(i == 0) { (vol: [0.7, 3]) }], [n, 2.75, 0.6, \hold]]);
};
organ.(tuneChords, 101, 0.3);
// The family comes in around him, one at a time, on every side.
put.(\family1, 102, [[\coo, 9, 0.6], [\coo, 15, 0.6], [\coo, 12, 0.55]]);
put.(\family2, 103, [[\peep, 8, 0.5], [\peep, 7, 0.45], [\peep, 11, 0.4], [\peep, 9, 0.35]]);
put.(\family3, 104, [[\coo, 10, 0.6], [\coo, 14, 0.55]]);
put.(\family4, 105, [[\peep, 7, 0.45], [\peep, 9, 0.42], [\peep, 10, 0.35]]);
put.(\family5, 106, [[\coo, 11, 0.55], [\coo, 12, 0.5]]);
put.(\va, 105, [["D4", 12, [0.2, 0.34, 0.3], \d], ["D4", 12, [0.3, 0.32, 0.2], \d], ["D4", 9, [0.2, 0.2, 0.06], \d]]);
put.(\vn2, 107, [["F#4", 12, [0.2, 0.3, 0.28], \d], ["F#4", 15, [0.28, 0.24, 0.06], \d]]);
put.(\vc, 109, [["D2", 9, 0.5, \p], ["A2", 9, 0.4, \p], ["D2", 9, 0.3, \p]]);
// She holds his last note with him. He fades. She lets go.
put.(\fiddle, 109, [["A5", 9, [0.42, 0.46, 0.34], \d], ["A5", 12, [0.34, 0.3, 0.05], \d]]);
put.(\fiddle2, 109, [["F#5", 9, [0.38, 0.42, 0.32], \d], ["F#5", 12, [0.32, 0.26, 0.04], \d]]);
put.(\steel, 109, [["A5", 0.75, 0.6, \sl], ["A5", 17.25, 0.6, \hold, (vol: [0, 26])]]);
// His heart, slower and softer, and then not.
put.(\kick, 101, [[\kick, 3, 0.36], [\kick, 3, 0.34], [\kick, 3, 0.34], [\kick, 3, 0.32], [\kick, 3, 0.32], [\kick, 4, 0.3], [\kick, 4, 0.3], [\kick, 4, 0.28],
    [\kick, 5, 0.26], [\kick, 5, 0.24], [\kick, 6, 0.2], [\kick, 7, 0.16], [\kick, 1, 0.12]]);
// A new morning, far away.
put.(\surf, 110, [[\surf, 13, 0.5]]);
put.(\farRooster, 116, [[\r, 2], [\rival1, 0.25, 0.3], [\rival2, 0.25, 0.3], [\rival3, 0.25, 0.32], [\rival4, 2, 0.34]]);

// The double bass doubles the cello an octave down, as it has in the orchestra since the Classical era (Greg: "can we add a double bass?"). A note under its open E stays where
// it is. So the walk that ends the career lands on its low B, which the cello cannot reach.
lines[\doubleBass] = lines[\vc].collect { |n|
    var low = if(n[0] == \r) { nil } { n[0].drop(-1) ++ (n[0].last.digit - 1) };
    case { low.isNil } { n } { ~countryWaltz[\pitch].(low, ~countryWaltz[\tunings][\ji5]) < 41 } { n } { [low] ++ n.drop(1) }
};

parts = [
    (name: \fiddle, instrument: \violin, pan: -0.14, fader: 6, sway: 0.3, lag: 0.03, vib: 0.5, eq: (presGain: 2), notes: lines[\fiddle]),
    (name: \fiddle2, instrument: \violin, pan: 0.14, fader: 5, sway: 0.3, lag: 0.03, vib: 0.5, eq: (presGain: 2), notes: lines[\fiddle2]),
    (name: \steel, instrument: \steel, pan: 0.26, fader: 3, notes: lines[\steel]),
    (name: \steel2, instrument: \steel, pan: 0.38, fader: 1, notes: lines[\steel2]),
    (name: \alone, instrument: \violin, pan: -0.82, fader: 5, vib: 0.7, notes: lines[\alone]),                 // her, alone, far to one side
    (name: \busy, instrument: \steel, pan: 0.85, fader: 2, notes: lines[\busy]),                               // him, busy, far to the other
    (name: \vn2, instrument: \violin, pan: -0.45, fader: -4, notes: lines[\vn2]),
    (name: \va, instrument: \viola, pan: 0.45, fader: -3, notes: lines[\va]),
    (name: \vc, instrument: \cello, pan: 0.05, notes: lines[\vc]),
    (name: \uke, instrument: \uke, pan: -0.3, fader: -3, notes: lines[\uke]),
    (name: \banjo, instrument: \banjo, pan: 0.5, fader: 4, notes: lines[\banjo]),
    (name: \synth, instrument: \banjoSynth, pan: -0.5, notes: lines[\synth]),
    (name: \kick, instrument: \kit, pan: 0, fader: -3, notes: lines[\kick]),
    (name: \hand, instrument: \kit, pan: 0.05, fader: -5, notes: lines[\hand]),
    (name: \crash, instrument: \kit, pan: 0.2, fader: -9, notes: lines[\crash]),
    (name: \bells, instrument: \bell, pan: 0.2, notes: lines[\bells]),
    (name: \hens, instrument: \chicken, pan: 0.6, loose: 0.03, notes: lines[\hens]),
    (name: \peeps, instrument: \chicken, pan: -0.6, loose: 0.04, notes: lines[\peeps]),
    (name: \peeps2, instrument: \chicken, pan: 0.7, loose: 0.04, notes: lines[\peeps2]),
    (name: \family1, instrument: \chicken, pan: -0.8, loose: 0.03, notes: lines[\family1]),
    (name: \family2, instrument: \chicken, pan: 0.8, loose: 0.03, notes: lines[\family2]),
    (name: \family3, instrument: \chicken, pan: -0.4, loose: 0.03, notes: lines[\family3]),
    (name: \family4, instrument: \chicken, pan: 0.45, loose: 0.03, notes: lines[\family4]),
    (name: \family5, instrument: \chicken, pan: 0.05, loose: 0.03, notes: lines[\family5]),
    (name: \farRooster, instrument: \chicken, pan: -0.55, notes: lines[\farRooster]),
    (name: \crickets, instrument: \night, pan: -0.6, loose: 0.04, notes: lines[\crickets]),
    (name: \coqui, instrument: \night, pan: 0.65, loose: 0.04, notes: lines[\coqui]),
    (name: \surf, instrument: \night, pan: 0, notes: lines[\surf]),
    (name: \organPedal, instrument: \organ, division: \pedal, registration: [[0, [\subbass16, \octave8]]], notes: lines[\organPedal]),
    (name: \organHigh, instrument: \organ, division: \swell, registration: [[0, [\gedackt8, \flute4]]], notes: lines[\organHigh]),
    (name: \organLow, instrument: \organ, division: \swell, registration: [[0, [\gedackt8, \flute4]]], notes: lines[\organLow]),
    (name: \doubleBass, instrument: \doubleBass, pan: 0, fader: -4, sway: 0.5, notes: lines[\doubleBass])       // the floor, under the cello
];

~coopLife = ~countryWaltz.copy;
~coopLife[\title] = "A Life in the Coop";
~coopLife[\file] = "coop-life";
~coopLife[\parts] = parts;
~coopLife[\ritard] = nil;
~coopLife[\tail] = 12;
~coopLife[\master] = 0.5;
~coopLife[\tempoMap] = { |x|
    var bar = (x / 3) + 1;
    case
    { bar < 17 } { 80 } { bar < 29 } { 84 } { bar < 41 } { 132 } { bar < 57 } { 150 } { bar < 65 } { 70 } { bar < 73 } { 76 } { bar < 89 } { 88 } { bar < 101 } { 132 }
    { 60 - (20 * ((bar - 101) / 16).min(1)) }
};
~sqPiece = ~coopLife;
"coop-life ready: % parts, longest % beats".format(parts.size, parts.collect { |p| p[\notes].sum { |n| n[1] } }.maxItem).postln;
)

// Try it, after running the block above:
~render.();                                      // to ~/Desktop/coop-life.wav
