// The double bass alone, for listening (Greg: "can we add a double bass?"). Plucked in the waltz's rhythm, the ONE and then the lift; then the walk down the scale that ends the
// career in A Life in the Coop, G F# E D C# B; then the four open strings bowed, E1, A1, D2, G2; then the same waltz on the cello, for comparison.
//
// History
//   2026-11-07  Created.

(
var engine = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "string-engine.scd" }.detect { |path| File.exists(path) };
var tunings = (ji5: [1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8].collect { |q| q.ratiomidi * 100 });
var pitch = { |name, cents|
    var degree = (D: 0, E: 1, F: 2, G: 3, A: 4, B: 5, C: 6)[name[0].asSymbol];
    var octave = name.last.digit - 4 - (if(degree == 6) { 1 } { 0 });
    293.66 * (2 ** ((cents[degree] / 1200) + octave))
};
var waltz = { |roots| roots.collect { |r| [[r[0], 1.25, 0.9, \p], [r[1], 0.75, 0.5, \p], [r[0], 1, 0.44, \p]] }.flatten(1) };
var low = [["D2", "A1"], ["G1", "D2"], ["A1", "E2"], ["D2", "A1"], ["B1", "F#2"], ["G1", "D2"], ["A1", "E2"], ["D2", "A1"]];
var walk = ["G2", "F#2", "E2", "D2", "C#2", "B1"].collect { |n| [[n, 1, 0.8, \p], [n, 1, 0.8, \p], [n, 1, 0.8, \p]] }.flatten(1);
var bowed = ["E1", "A1", "D2", "G2"].collect { |n| [[n, 5, [0.3, 0.7, 0.4], \d], [\r, 1]] }.flatten(1);
var up = { |n| n.drop(-1) ++ (n.last.digit + 1) };                   // the cello plays the same notes an octave higher
var bass = waltz.(low) ++ walk ++ [[\r, 3]] ++ bowed ++ [[\r, 3]];
if(engine.isNil) { "string-engine.scd not found beside this file".error } { engine.load };
~doubleBass = (title: "The double bass, then the cello", file: "double-bass", bpm: 112, room: \hall, master: 0.7, tail: 3, tunings: tunings, tuning: \ji5, pitch: pitch,
    parts: [
        (name: \bass, instrument: \doubleBass, pan: 0, notes: bass),
        (name: \vc, instrument: \cello, pan: 0, notes: [[\r, bass.sum { |n| n[1] }]] ++ waltz.(low.collect { |r| r.collect(up) }))
    ]);
~sqPiece = ~doubleBass;
)

// Try it, after running the block above:
~render.();
