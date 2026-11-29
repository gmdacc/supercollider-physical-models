// The Coop Symphony: Drama in the Coop (country-waltz.scd) for full forces, in four movements played without a break (Greg: "Make it a symphony. Add what
// you want for emblishment. It's sounding great. Give me another variation"). The notes come from country-waltz.scd, so the two pieces stay together; a new
// load draws new hops. Each movement has its own tempo, so the fight is at last the scherzo he asked about.
//
//   I.   Adagio     bars 1-12    72 bpm   dawn and the hen; a flute sings the birds awake
//   II.  Andante    bars 13-23   100 bpm  Old Red and the rival; a banjo rolls behind them
//   III. Scherzo    bars 24-40   168 bpm  the fight, with timpani, and a roll into the knockout
//   IV.  Finale     bars 41-65   63, then 116 bpm  the aftermath, then together (the banjo rolls again from bar 49); the organ comes in under them for the hen's last call
//
// What it adds: desks of strings (the fiddles doubled, the second violins and violas tripled, the cellos doubled, each player a shade behind the last and to
// the side), timpani, a flute, a banjo (the piece had been hinting at one: Greg: "am i hearing a banjo? that sounds great"; first the banjo-synth,
// now the true banjo by default, see below) and the church organ.
//
// It is a large score, so render it: ~render.() writes ~/Desktop/coop-symphony.wav. It has not been tried live.
//
// History
//   2026-11-06  Created.
//   2026-11-28  The true banjo is the default banjo (Greg: "I like both banjo's the true banjo should be default");
//               ~symphonyBanjo = \banjoSynth brings back the earlier banjo-synth, at the same loudness.
//   2026-11-28  The movements list says the banjo rolls in IV too, from bar 49, as the code has it.

(
var source = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "country-waltz.scd" }.detect { |path| File.exists(path) };
var code = File.readAllString(source), start = code.find("\n(\n") + 1, stop = code.find("\n)\n", offset: start) + 2;
var beatOf = { |bar, beat = 0| ((bar - 1) * 3) + beat };
var tempo = { |x|
    var bar = (x / 3) + 1;
    case { bar < 13 } { 72 } { bar < 24 } { 100 } { bar < 41 } { 168 } { bar < 48 } { 63 }
        { bar < 49 } { 63 + (53 * (bar - 48)) } { 116 }                                      // bar 48 quickens into the finale
};
// One more player on a part: a shade later, and to the side.
var desk = { |part, i, side|
    var c = part.copy;
    c[\name] = (part[\name].asString ++ "_" ++ i).asSymbol;
    c[\pan] = (part[\pan] + side).clip(-1, 1);
    c[\fader] = (part[\fader] ? 0) - 1.5;
    c[\lag] = (part[\lag] ? 0) + (0.011 * i);
    c
};
var sections = (fiddle: [[1, -0.14]], fiddle2: [[1, 0.14]], vn2: [[1, -0.16], [2, 0.12]], va: [[1, 0.16], [2, -0.1]], vc: [[1, 0.2]]);
// Timed from beats: [beat, note, length, dynamic, how, options]. Rests are worked out.
var timed = { |events|
    var out = [], at = 0;
    events.do { |e|
        if(e[0] > at) { out = out.add([\r, e[0] - at]); at = e[0] };
        out = out.add([e[1], e[2], e[3], e[4], e[5]]); at = at + e[2];
    };
    out
};
var chords, parts, banjoTones, roll, timp, flute, banjo, pedal, swellHigh, swellLow;
// The banjo: the true banjo by default (Greg: "I like both banjo's the true banjo should be default"). To hear
// the earlier banjo-synth instead, run ~symphonyBanjo = \banjoSynth; before this block. The faders, in dB, set
// the two to the same loudness in this piece. Measured on the banjo part rendered alone, its RMS while sounding:
// true banjo -33.9 dBFS at +6 dB, banjo-synth -43.0 dBFS at +2 dB; so the true banjo goes to -3 dB (worked out
// as -42.9 dBFS, not rendered again). Its plucked attacks still peak higher than the synth's.
var banjoKind = ~symphonyBanjo ? \banjo, banjoFader = (banjo: -3, banjoSynth: 2);

code.copyRange(start, stop).compile.value;                       // the piece, and with it the engine
chords = ~countryWaltz[\chords];
~mixRate = ~mixRate ? 44100;

banjoTones = (D: ["D4", "F#4", "A4", "D5"], G: ["D4", "G4", "B4", "D5"], A: ["C#4", "E4", "A4", "C#5"], B: ["D4", "F#4", "B4", "D5"]);
banjoTones.do { |t| t.do { |n|
    ~sqInstruments[\banjoSynth][\pieces][n.asSymbol] = (def: \sqBanjoSynth, level: 0.32, args: [\freq, ~countryWaltz[\pitch].(n, ~countryWaltz[\tunings][\ji5])]);
} };
~sqBanjoNotes.(banjoTones.values.flatten.asSet.asArray, ~countryWaltz[\pitch], ~countryWaltz[\tunings][\ji5]);   // the true banjo's notes
// A forward roll: six eighths to the bar, thumb and fingers, leaning on the ONE.
roll = { |bar|
    var t = banjoTones[chords[bar - 1]].collect(_.asSymbol);
    [[t[0], 0.5, 0.92], [t[1], 0.5, 0.5], [t[3], 0.5, 0.6], [t[0], 0.5, 0.48], [t[2], 0.5, 0.56], [t[3], 0.5, 0.5]]
};
banjo = [[\r, 36]] ++ (13..23).collect(roll).flatten(1) ++ [[\r, 75]] ++ (49..63).collect(roll).flatten(1);

timp = timed.([[beatOf.(1), "A2", 6, [0.08, 0.2, 0.06], \roll, (mallet: \soft)], [beatOf.(13), "D2", 3, 0.6, \h, (flam: true)], [beatOf.(20), "D2", 3, 0.66, \h, (flam: true)],
    [beatOf.(24), "D2", 3, 0.72, \h], [beatOf.(26), "A2", 3, 0.74, \h], [beatOf.(29), "D2", 1, 0.8, \h], [beatOf.(30), "A2", 1, 0.8, \h], [beatOf.(31), "D2", 1, 0.84, \h],
    [beatOf.(32), "A2", 1, 0.84, \h], [beatOf.(33), "D2", 1, 0.95, \h, (flam: true)], [beatOf.(35), "A2", 1, 0.95, \h, (flam: true)],
    [beatOf.(37), "A2", 12, [0.45, 0.75, 1], \roll], [beatOf.(41), "D2", 3, 1, \h, (flam: true)], [beatOf.(57), "D2", 3, 0.7, \h, (flam: true)],
    [beatOf.(61), "A2", 9, [0.3, 0.5, 0.8], \roll], [beatOf.(64), "D2", 6, [0.95, 0.5, 0.2], \roll]]);

flute = timed.([[beatOf.(1, 1), "D6", 0.5, 0.42, \d], [beatOf.(1, 1.5), "F#6", 0.5, 0.44, \d], [beatOf.(2), "A6", 1.5, 0.48, \d], [beatOf.(3, 1), "G6", 0.5, 0.42, \d],
    [beatOf.(3, 1.5), "A6", 1.5, 0.46, \d], [beatOf.(42, 1), "A5", 2, 0.4, \d], [beatOf.(44, 1), "D6", 2, 0.4, \d], [beatOf.(47), "F#6", 3, 0.42, \d],
    [beatOf.(64), "F#6", 6, [0.5, 0.6, 0.2], \d]]);

// The organ, entering under the hen's last call, in the chords of the bars.
pedal = (57..63).collect { |bar| [[(D: "D2", G: "G2", A: "A2", B: "B2")[chords[bar - 1]], 3, 0.7, \d]] }.flatten(1) ++ [["D2", 6, 0.8, \d]];
swellHigh = (57..63).collect { |bar| [[(D: "A4", G: "B4", A: "C#5", B: "B4")[chords[bar - 1]], 3, 0.6, \s]] }.flatten(1) ++ [["A4", 6, 0.7, \d]];
swellLow = (57..63).collect { |bar| [[(D: "F#4", G: "G4", A: "E4", B: "F#4")[chords[bar - 1]], 3, 0.6, \s]] }.flatten(1) ++ [["F#4", 6, 0.7, \d]];

parts = ~countryWaltz[\parts].collect { |p| [p] ++ (sections[p[\name]] ? []).collect { |s| desk.(p, s[0], s[1]) } }.flatten(1);
parts = parts ++ [
    (name: \flute, instrument: \flute, pan: 0.5, notes: flute),
    (name: \banjo, instrument: banjoKind, pan: 0.5, fader: banjoFader[banjoKind], notes: banjo),
    (name: \timp, instrument: \timpani, pan: -0.1, fader: 3, notes: timp),
    (name: \organPedal, instrument: \organ, division: \pedal, registration: [[0, [\subbass16, \octave8]]], notes: [[\r, beatOf.(57)]] ++ pedal),
    (name: \organHigh, instrument: \organ, division: \swell, registration: [[0, [\gedackt8, \flute4]]], notes: [[\r, beatOf.(57)]] ++ swellHigh),
    (name: \organLow, instrument: \organ, division: \swell, registration: [[0, [\gedackt8, \flute4]]], notes: [[\r, beatOf.(57)]] ++ swellLow)
];

~coopSymphony = ~countryWaltz.copy;
~coopSymphony[\title] = "The Coop Symphony";
~coopSymphony[\file] = "coop-symphony";
~coopSymphony[\parts] = parts;
~coopSymphony[\tempoMap] = tempo;
~coopSymphony[\master] = 0.46;
~coopSymphony[\tail] = 8;
~sqPiece = ~coopSymphony;
"coop-symphony ready: % parts".format(parts.size).postln;
)

// Try it, after running the block above:
~render.();                                      // to ~/Desktop/coop-symphony.wav
~chickens.();                                    // the birds off, or on again
