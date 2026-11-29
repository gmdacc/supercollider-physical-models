// The true banjo alone, for listening: forward rolls in D in just intonation, the thumb dropping back to the high fifth string. Then the same rolls on banjo-synth,
// so the two can be compared. Greg: "build the true banjo", "keep this as banjo-synth". Rolls after Deering's guide: index, middle, then the thumb on the fifth string.
// In 3/4, six eighths to the bar, as the waltz would have them. Then four bars of 4/4, eight to the bar, the banjo's home.
//
// History
//   2026-11-07  Created.
//   2026-11-29  Comments checked line by line against the code; 1 corrected (roll4's finger order). The music is unchanged.

(
var engine = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "string-engine.scd" }.detect { |path| File.exists(path) };
var tunings = (ji5: [1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8].collect { |q| q.ratiomidi * 100 });
var pitch = { |name, cents|
    var degree = (D: 0, E: 1, F: 2, G: 3, A: 4, B: 5, C: 6)[name[0].asSymbol];
    var octave = name.last.digit - 4 - (if(degree == 6) { 1 } { 0 });
    293.66 * (2 ** ((cents[degree] / 1200) + octave))
};
// The chord under the left hand, on strings 4, 3, 2 and 1. The fifth string is A4 throughout, the drone (open D tuning).
var shapes = (D: ["D3", "A3", "D4", "F#4"], G: ["D3", "G3", "B3", "D4"], A: ["C#3", "A3", "C#4", "E4"]);
var drone = "A4";
var seconds = [\D, \D, \G, \D, \A, \D, \G, \D];
var names = shapes.values.flatten.asSet.asArray ++ [drone];
var roll3 = { |c|                                                 // thumb, index, middle, drone, index, middle
    var s = shapes[c];
    [[s[1], 0.5, 0.95], [s[2], 0.5, 0.6], [s[3], 0.5, 0.7], [drone, 0.5, 0.75], [s[2], 0.5, 0.56], [s[3], 0.5, 0.62]]
};
var roll4 = { |c|                                                 // forward: thumb, index, middle, drone, index, middle, drone, middle
    var s = shapes[c];
    [[s[1], 0.5, 0.95], [s[2], 0.5, 0.6], [s[3], 0.5, 0.7], [drone, 0.5, 0.78], [s[2], 0.5, 0.6], [s[3], 0.5, 0.68], [drone, 0.5, 0.78], [s[3], 0.5, 0.62]]
};
var line = seconds.collect(roll3).flatten(1) ++ seconds.keep(4).collect(roll4).flatten(1);
var synthLine = line.collect { |n| [n[0].asSymbol, n[1], n[2]] };
var rest = line.sum { |n| n[1] } + 2;
if(engine.isNil) { "string-engine.scd not found beside this file".error } { engine.load };
~sqBanjoNotes.(names, pitch, tunings[\ji5]);
names.do { |n| ~sqInstruments[\banjoSynth][\pieces][n.asSymbol] = (def: \sqBanjoSynth, level: 0.32, args: [\freq, pitch.(n, tunings[\ji5])]) };
~banjoRoll = (title: "The true banjo, then banjo-synth", file: "banjo-true-vs-synth", bpm: 116, room: \hall, master: 0.7, tail: 3, tunings: tunings, tuning: \ji5, pitch: pitch,
    parts: [
        (name: \banjo, instrument: \banjo, pan: 0, notes: line.collect { |n| [n[0].asSymbol, n[1], n[2]] }),
        (name: \synth, instrument: \banjoSynth, pan: 0, notes: [[\r, rest]] ++ synthLine)
    ]);
~sqPiece = ~banjoRoll;
)

// Try it, after running the block above:
~render.();
