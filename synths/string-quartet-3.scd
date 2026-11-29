// String quartet no. 3: a passacaglia, an original piece for physically modelled strings, a flute and
// timpani.
//
// A passacaglia is a set of variations over a bass line that never changes, the ground. Here the
// ground is eight bars of slow three-four in the cello: it falls an octave, D to D, through the
// scale, then rests two bars on A, which leads back to D each time round. Above it the other players
// enter one at a time (the timpani with the second violin); the music grows to a climax, falls
// suddenly quiet, rises once more, and a last statement of the ground ends on D instead of A.
//
// The form, at 66 beats a minute, eight bars (about 22 seconds) each time round:
//   theme   the cello alone: the ground
//   1       the viola joins with a slow song
//   2       the second violin flows in quarter notes; the viola holds the harmony; the timpani touch
//           D and roll softly on A
//   3       the first violin's tune; the second violin and the viola hold the harmony
//   4       the flute enters high; the first violin runs in arpeggios, six notes to the bar; all grow
//   5       the climax: the tune again, the flute above it, tremolo, timpani rolls
//   6       suddenly quiet: the strings pluck, and the flute sings alone
//   7       broad and full, but under the climax: the first violin's slow tune, the flute holding
//           long notes above it
//   coda    the ground once more, softly, ending on D; a last chord swells and fades
//
// The harmony is the same each time round, a chord to a bar, from hirajoshi's notes (D E F A Bb):
// D minor, B-flat major, A with a suspended D, D minor over F, a tense E under B-flat, D minor, then
// A with D and A open. Each voice keeps its own register: cello D2-D3, viola A3-Bb4, second violin
// D4-D5, first violin D5-Bb5, flute A5-D6 above it (lower, A4-Bb5, in variation 6, while the first
// violin rests, and E5-A5 in the coda), timpani on D and A.
//
// Tuning: just hirajoshi on D (1/1 9/8 6/5 3/2 8/5), minor-sounding, which suits a passacaglia's
// gravity. The toccata's other five-note tunings play it too: ~quartet.(\slendro).
// Notation: as in string-quartet-2.scd, cipher numbers 1 2 3 5 6 for the five notes (1 is D4), "-"
// an octave down and "+" an octave up. The instruments, the physics and the ways of playing are in
// string-engine.scd.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return. Nothing sounds yet.
//   2. Run ~quartet.(); in the "Try it" section. It boots its own server (it may click as the
//      speakers open), then plays, about three and a half minutes.
//      ~render.() writes it to ~/Desktop/string-quartet-3.wav instead, faster than real time.
//   ~stopQuartet.() stops it.
//
// History
//   2026-11-04  Created (Greg: "Let's try a Passacaglia", then "I've never heard one before. make one up").
//   2026-11-06  The new string bodies (string-engine.scd) lift the top, so the master's high shelf is -4 dB, not -8
//               (Greg: "could we add brilliance?").
//   2026-11-29  Comments checked line by line against the code; 2 corrected (the flute's range in the coda, who
//               enters with whom). The music is unchanged.

(
// The engine sits beside this file.
var engine = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "string-engine.scd" }.detect { |path| File.exists(path) };

// Five-note tunings, in cents above 1 (as in the toccata). Just hirajoshi is the default.
var tunings = (
    hirajoshi:  [1, 9/8, 6/5, 3/2, 8/5].collect { |q| q.ratiomidi * 100 },      // just hirajoshi
    slendro:    [0, 240, 480, 720, 960],                                        // five equal steps
    septimal:   [1, 8/7, 21/16, 3/2, 12/7].collect { |q| q.ratiomidi * 100 },   // a just slendro
    pelog:      [0, 120, 270, 670, 785],                       // pelog's five-tone set, approximate
    thai:       [0, 1, 2, 4, 5] * (1200 / 7),                  // five of seven equal steps
    harmonic:   [8, 9, 10, 12, 14].collect { |h| (h / 8).ratiomidi * 100 },     // 7/4 at the top
    pentatonic: [1, 9/8, 5/4, 3/2, 5/3].collect { |q| q.ratiomidi * 100 },      // just major pentatonic
    edo12:      [0, 200, 400, 700, 900]                                         // the piano's
);
// A note is a step: octave * 5 + degree. Cipher digits 1 2 3 5 6 are degrees 0-4.
var degreeOf = [nil, 0, 1, 2, nil, 3, 4];
var stepOf = { |tok| (5 * (tok.count { |c| c == $+ } - tok.count { |c| c == $- })) + degreeOf[tok[0].digit] };
var pitch = { |tok, cents|
    var step = stepOf.(tok), degree = step % 5;
    293.66 * (2 ** ((cents[degree] / 1200) + (step - degree).div(5)))
};

// ---- Writing it down ------------------------------------------------------------------------
// Each note: [pitch, beats, dynamic 0..1, how, options]; see string-engine.scd for the ways of playing.
// A dynamic given here as a function is asked for each bar: { |bar| ... } (bars 0-7).
var dynAt = { |dyn, i| if(dyn.isKindOf(Function)) { dyn.(i) } { dyn } };
var swell = { |d| [d * 0.88, d * 1.1, d * 0.92] };    // a long note's breath: up a little, then back
// A tune as bars of [pitch, beats] (or [pitch, beats, dynamic]), one bow per bar: a new stroke on the
// bar's first note, the rest slurred to it.
var phrase = { |bars, dyn, opts|
    bars.collect { |notes, i|
        notes.collect { |n, j| [n[0], n[1], n[2] ? dynAt.(dyn, i), if(j == 0) { \d } { \s }] ++ (opts !? { [opts] } ? []) }
    }.flatten(1)
};
// One note a bar, held: the harmony, or the ground.
var held = { |tokens, dyn, how = \d, opts| tokens.collect { |t, i| [t, 3, dynAt.(dyn, i), how] ++ (opts !? { [opts] } ? []) } };
// One plucked note a bar, on beat 1, 2 or 3.
var plucked = { |tokens, beat, dyn|
    tokens.collect { |t| [[\r, beat - 1], [t, 1, dyn, \p], [\r, 3 - beat]].reject { |n| n[1] == 0 } }.flatten(1)
};
var rest = { |beats| [[\r, beats]] };
// Each section is eight bars of three beats; say so if one is not.
var section = { |name, notes, beats = 24|
    var sum = notes.sum { |n| n[1] };
    if(sum != beats) { "passacaglia: % has % beats, not %".format(name, sum, beats).warn };
    notes
};

// ---- The material ---------------------------------------------------------------------------

// The ground: D3, then down the scale an octave to D2, then two bars on A2.
var ground = ["1-", "6--", "5--", "3--", "2--", "1--", "5--", "5--"];
// The harmony above it, one note a bar for each of the middle voices and the first violin:
// D minor, B-flat, A with a suspended D, D minor over F, E under B-flat, D minor, A with D, A open.
var vaChord  = ["5-", "6-", "5-", "5-", "6-", "5-", "5-", "5-"];     // A3 Bb3 A3 A3 Bb3 A3 A3 A3
var vn2Chord = ["3", "3", "1", "1", "1", "3", "2", "2"];               // F4 F4 D4 D4 D4 F4 E4 E4
var vn1Chord = ["1+", "1+", "2+", "3+", "2+", "1+", "1+", "2+"];       // D5 D5 E5 F5 E5 D5 D5 E5

// Variation 1: the viola's song, a short note and a long one to the bar, as in a sarabande.
var violaSong = [
    [["5-", 1], ["1", 2]], [["1", 1], ["3", 2]], [["2", 2], ["1", 1]], [["3", 1], ["5", 2]],
    [["6", 2], ["5", 1]], [["3", 2], ["2", 1]], [["1", 2], ["2", 1]], [["5-", 3]]
];
// Variation 2: the second violin's flowing quarters.
var flowing = [
    [["1", 1], ["3", 1], ["5", 1]], [["6", 1], ["5", 1], ["3", 1]], [["2", 1], ["1", 1], ["2", 1]],
    [["3", 1], ["5", 1], ["1+", 1]], [["6", 1], ["5", 1], ["2", 1]], [["3", 1], ["2", 1], ["1", 1]],
    [["2", 1], ["3", 1], ["2", 1]], [["1", 1], ["2", 2]]
];
// Variations 3 and 5: the first violin's tune.
var tune = [
    [["5+", 1.5], ["3+", 0.5], ["1+", 1]], [["3+", 0.5], ["2+", 0.5], ["1+", 1], ["3+", 1]],
    [["2+", 2], ["1+", 0.5], ["2+", 0.5]], [["3+", 0.5], ["5+", 0.5], ["6+", 1], ["5+", 1]],
    [["6+", 1.5], ["5+", 0.5], ["2+", 1]], [["3+", 1], ["2+", 0.5], ["1+", 0.5], ["3+", 1]],
    [["2+", 1.5], ["1+", 0.5], ["2+", 1]], [["5+", 3]]
];
// Variation 4: the first violin's arpeggios, six to the bar, three to a bow.
var arpeggios = [
    ["1+", "3+", "5+", "3+", "1+", "3+"], ["1+", "3+", "6+", "3+", "1+", "3+"],
    ["1+", "2+", "5+", "2+", "1+", "2+"], ["3+", "5+", "3+", "1+", "3+", "5+"],
    ["2+", "6+", "5+", "2+", "1+", "2+"], ["1+", "3+", "5+", "3+", "1+", "3+"],
    ["2+", "5+", "2+", "1+", "2+", "5+"], ["5+", "2+", "5+", "2+", "5+", "2+"]
].collect { |bar| bar.clump(3).collect { |three| three.collect { |tok| [tok, 0.5] } } }.flatten(1);
// Variation 7: a slow tune, a short note and a long one to the bar.
var broad = [
    [["1+", 1], ["5+", 2]], [["6+", 1], ["3+", 2]], [["2+", 1], ["5+", 2]], [["5+", 1], ["3+", 2]],
    [["6+", 1], ["5+", 2]], [["3+", 1], ["1+", 2]], [["2+", 1], ["1+", 2]], [["2+", 3]]
];
// The flute: long notes high over the arpeggios in variation 4; louder at the climax; a song of its
// own, lower, while the strings pluck in variation 6. It stays at or below D6: the model's flute
// barely speaks above it (measured: E6 and F6 15-20 dB under D6).
var descant = [
    [["1++", 6, [0.5, 0.65, 0.55]]], [["5+", 3]], [["5+", 2], ["1++", 1]], [["6+", 3]],
    [["1++", 2], ["5+", 1]], [["6+", 2], ["5+", 1]], [["5+", 3, [0.55, 0.7, 0.65]]]
];
var climax = [
    [["5+", 1], ["1++", 2]], [["1++", 3]], [["6+", 1], ["5+", 2]], [["1++", 3]],
    [["6+", 3]], [["1++", 2], ["5+", 1]], [["6+", 1.5], ["5+", 1.5]], [["5+", 3, [0.8, 0.75, 0.5]]]
];
var fluteSong = [
    [["1+", 2], ["3+", 1]], [["3+", 1.5], ["2+", 0.5], ["1+", 1]], [["2+", 3, [0.38, 0.45, 0.38]]],
    [["5+", 2], ["3+", 1]], [["6+", 1.5], ["5+", 0.5], ["2+", 1]], [["3+", 2], ["2+", 1]],
    [["1+", 1.5], ["2+", 1.5]], [["5", 3, [0.38, 0.42, 0.3]]]
];
// Variation 7: the flute's long notes above the first violin's tune, one a bar.
var halo = ["1++", "1++", "5+", "1++", "6+", "5+", "5+", "5+"];          // D6 D6 A5 D6 Bb5 A5 A5 A5
var growing = { |from, to| { |bar| from + ((to - from) * bar / 7) } };    // a crescendo over the eight bars

// The coda: the ground's first seven bars, then D instead of A, held for three bars while it slows.
var codaGround = ground[0..6];

var parts = [
    (name: \vn1, instrument: \violin, pan: -0.7, fader: 2, mute: 1, notes:
        section.(\theme_to_2, rest.(72), 72)
        ++ section.(\vn1_3, phrase.(tune, 0.62))
        ++ section.(\vn1_4, phrase.(arpeggios, { |bow| growing.(0.5, 0.68).(bow.div(2)) }))   // two bows a bar
        ++ section.(\vn1_5, phrase.(tune, 0.85))
        ++ section.(\vn1_6, rest.(24))
        ++ section.(\vn1_7, phrase.(broad, 0.68))
        ++ section.(\vn1_coda, held.(vn1Chord[0..6], 0.36) ++ [["1+", 9, [0.36, 0.48, 0.08], \d]], 30)),
    (name: \vn2, instrument: \violin, pan: -0.35, mute: 1, notes:
        section.(\theme_to_1, rest.(48), 48)
        ++ section.(\vn2_2, phrase.(flowing, 0.62))
        ++ section.(\vn2_3, held.(vn2Chord, 0.45))
        ++ section.(\vn2_4, held.(vn2Chord, growing.(0.5, 0.62)))
        ++ section.(\vn2_5, held.(vn2Chord, [0.8, 0.95, 0.85], \tr))
        ++ section.(\vn2_6, plucked.(vn2Chord, 3, 0.6))
        ++ section.(\vn2_7, held.(vn2Chord, swell.(0.55)))
        ++ section.(\vn2_coda, held.(vn2Chord[0..6], 0.38) ++ [["3", 9, [0.38, 0.5, 0.08], \d]], 30)),
    (name: \va, instrument: \viola, pan: 0.35, fader: -5, mute: 1, notes:
        section.(\theme, rest.(24))
        ++ section.(\va_1, phrase.(violaSong, 0.6))
        ++ section.(\va_2, held.(vaChord, 0.3))
        ++ section.(\va_3, held.(vaChord, 0.32))
        ++ section.(\va_4, vaChord.collect { |t, i| [t, t, t].collect { |u| [u, 1, growing.(0.35, 0.48).(i), \d] } }.flatten(1))
        ++ section.(\va_5, held.(vaChord, [0.7, 0.85, 0.75], \tr))
        ++ section.(\va_6, plucked.(vaChord, 2, 0.55))
        ++ section.(\va_7, held.(vaChord, swell.(0.35)))
        ++ section.(\va_coda, held.(vaChord[0..6], 0.3) ++ [["5-", 9, [0.3, 0.42, 0.08], \d]], 30)),
    (name: \vc, instrument: \cello, pan: 0.7, notes:
        section.(\theme, held.(ground, swell.(0.4)))
        ++ section.(\vc_1, held.(ground, swell.(0.36)))
        ++ section.(\vc_2, held.(ground, swell.(0.4)))
        ++ section.(\vc_3, held.(ground, swell.(0.42)))
        ++ section.(\vc_4, held.(ground, { |bar| swell.(growing.(0.45, 0.62).(bar)) }))
        ++ section.(\vc_5, held.(ground, swell.(0.74)))
        ++ section.(\vc_6, plucked.(ground, 1, 0.6))
        ++ section.(\vc_7, held.(ground, swell.(0.5)))
        ++ section.(\vc_coda, held.(codaGround, swell.(0.36)) ++ [["1--", 9, [0.36, 0.5, 0.08], \d]], 30)),
    // Its own EQ bounds the piece under brown (DMV-007): measured from the stems, the flute's strong low
    // notes carry 60-90% of the 800 Hz-1.3 kHz bands that rose above the brown line (tools/listen.py).
    (name: \fl, instrument: \flute, pan: 0.15, eq: (eq1Type: \bell, eq1Freq: 850, eq1Gain: -6, eq1Q: 0.9), notes:
        section.(\theme_to_3, rest.(96), 96)
        ++ section.(\fl_4, phrase.(descant, 0.6))
        ++ section.(\fl_5, phrase.(climax, 0.85))
        ++ section.(\fl_6, phrase.(fluteSong, 0.36))
        ++ section.(\fl_7, held.(halo, swell.(0.4)))                // long notes above the first violin
        ++ section.(\fl_coda, rest.(12) ++ held.(["5+", "3+", "2+"], 0.34) ++ [["5+", 9, [0.3, 0.42, 0.08], \d]], 30)),
    // Timpani, two drums on D and A: a touch at the start of variation 2 and a soft roll on its A;
    // strokes where the ground reaches D (bars 1 and 6) and A (bars 3 and 7); rolls into and at the
    // climax; silence while the strings pluck; a roll under the last chord.
    (name: \timpD, instrument: \timpani, pan: -0.1, notes:
        section.(\theme_to_1, rest.(48), 48)
        ++ section.(\timpD_2, [["1--", 1, 0.3, \h], [\r, 23]])
        ++ section.(\timpD_3, [["1--", 1, 0.4, \h], [\r, 14], ["1--", 1, 0.38, \h], [\r, 8]])
        ++ section.(\timpD_4, [["1--", 1, 0.5, \h], [\r, 14], ["1--", 1, 0.55, \h], [\r, 8]])
        ++ section.(\timpD_5, [["1--", 6, [0.55, 0.95, 0.75], \roll], [\r, 9], ["1--", 1, 0.85, \h], [\r, 8]])
        ++ section.(\timpD_6, rest.(24))
        ++ section.(\timpD_7, [["1--", 1, 0.55, \h], [\r, 14], ["1--", 1, 0.55, \h], [\r, 8]])
        ++ section.(\timpD_coda, [[\r, 21], ["1--", 9, [0.2, 0.45, 0.08], \roll]], 30)),
    (name: \timpA, instrument: \timpani, pan: -0.25, notes:
        section.(\theme_to_1, rest.(48), 48)
        ++ section.(\timpA_2, [[\r, 18], ["5--", 6, [0.15, 0.35, 0.2], \roll]])
        ++ section.(\timpA_3, [[\r, 6], ["5--", 1, 0.4, \h], [\r, 11], ["5--", 1, 0.4, \h], [\r, 5]])
        ++ section.(\timpA_4, [[\r, 6], ["5--", 1, 0.5, \h], [\r, 11], ["5--", 1, 0.55, \h], [\r, 2],
            ["5--", 3, [0.4, 0.6, 0.75], \roll]])
        ++ section.(\timpA_5, [[\r, 6], ["5--", 1, 0.85, \h], [\r, 11], ["5--", 6, [0.6, 0.95, 0.45], \roll]])
        ++ section.(\timpA_6, rest.(24))
        ++ section.(\timpA_7, [[\r, 6], ["5--", 1, 0.55, \h], [\r, 11], ["5--", 1, 0.55, \h], [\r, 2],
            ["5--", 3, [0.35, 0.5, 0.25], \roll]])
        ++ section.(\timpA_coda, [[\r, 18], ["5--", 3, 0.3, \h], [\r, 9]], 30))
];

// Every part runs the whole piece: say so if one does not.
var lengths = parts.collect { |p| p[\notes].sum { |n| n[1] } };
if(lengths.asSet.size > 1) { "passacaglia: the parts' lengths differ: %".format(lengths).warn };

if(engine.isNil) { "string-engine.scd not found beside this file".error } { engine.load };

~passacaglia = (title: "String quartet no. 3, a passacaglia", file: "string-quartet-3", bpm: 66,
    ritard: (beats: 12, to: 42), room: \hall, master: 0.61, tunings: tunings, tuning: \hirajoshi,
    pitch: pitch, parts: parts,
    // A general EQ on the whole (Greg: "make the low's louder and the high's much lower"): lows up
    // below 200 Hz, highs down above 2.5 kHz, less than the organ's since the new string bodies.
    masterEQ: (eq3: (eqLowFreq: 200, eqLowGain: 4, eqHighFreq: 2500, eqHighGain: -4)));
~sqPiece = ~passacaglia;
"string-quartet-3 ready: a passacaglia in hirajoshi (% beats)".format(lengths.maxItem).postln;
)

// ---- Try it: one line at a time ------------------------------------------------------

~quartet.();                                     // the passacaglia, live, in just hirajoshi
~quartet.(\slendro);                             // in equal slendro -- GREG: sounds bad
~quartet.(\pelog);                               // pelog's five tones
~quartet.(\pentatonic);                          // the just major pentatonic: the same piece, brighter
~stopQuartet.();
~render.();                                      // to ~/Desktop/string-quartet-3.wav instead
~render.(\slendro);                              // in slendro, to ~/Desktop/string-quartet-3-slendro.wav
