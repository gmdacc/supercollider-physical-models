// String quartet no. 2: "Slendro toccata", an original piece for physically modelled strings, a
// flute and timpani.
//
// The opposite of the chorale (string-quartet.scd): fast instead of slow, rhythm instead of
// sustained chords, slendro instead of just-intonation D major, a dry hall instead of a cathedral,
// and the techniques the chorale never uses:
//   spiccato    short strokes the bow bounces off
//   tremolo     fast bow changes, here sul ponticello (bowed right by the bridge: glassy)
//   glissando   the finger sliding along the string, here sul tasto (over the fingerboard: soft)
//   col legno   the string struck with the wood of the bow
// The instruments, the physics and the expression controls are in string-engine.scd.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return. Nothing sounds yet.
//   2. Run ~quartet.(); in the "Try it" section. It boots its own server (it may click as the
//      speakers open), then plays, about 40 seconds.
//      ~render.(\hirajoshi) writes it in hirajoshi to ~/Desktop/string-quartet-2-hirajoshi.wav
//      instead, faster than real time (~render.() in slendro, to string-quartet-2.wav).
//   ~stopQuartet.() stops it.
//
// The form, at 120 BPM:
//   opening (8 beats)   the cello alone, a pizzicato ostinato
//   A (32 beats)        the viola's pizzicato interlocks on the off-beats; the first violin plays a
//                       spiccato melody and the second answers it in canon, two beats later and
//                       two slendro steps lower
//   B (16 beats)        the upper three hold two slendro chords in tremolo sul ponticello, the second
//                       a step below the first, swelling and fading; under them the cello slides sul
//                       tasto from a low 1 up to 5 and back
//   C (20 beats)        the ostinato again with the violins tapping col legno; then all four play
//                       one figure in unison across four octaves, the loudest of the piece; then a
//                       struck unison, and a last chord: the strings plucking an octave lower, the
//                       flute, and the timpani's soft open fifth
//
// Notation: slendro's five notes in cipher, 1 2 3 5 6 (1 is D4). "-" is an octave down and "+" an
// octave up; "--" and "++" two. Equal slendro (five steps of 240 cents) transposes exactly, so the
// second violin's canon is the first violin's line moved down two steps by the code.
//
// History
//   2026-11-04  Created, after Greg: "give me another string quartet scd file and a different piece
//               to contrast with the first one."
//   2026-11-04  Timpani on 1 and 5, with a pedal glissando (Greg: "next add physically modeled timpani").
//   2026-11-04  A flute, like a suling over the ensemble (Greg: "add the flute to the tocatta").
//   2026-11-04  More tunings: pelog, thai, harmonic, hirajoshi, pentatonic, edo12 (Greg: "give me a
//               few other tuning options").
//   2026-11-04  master 0.5 (6 dB down), for headroom (Greg: "the timpanis don't have enough head room.
//               I'm hearing some distortion"): the climax had reached -0.1 dBFS.
//   2026-11-04  Mix pass: wider seating, viola -5 dB and violins +2 dB, EQ (string-engine.scd, mix.scd),
//               master 0.65.
//   2026-11-04  Con sordino: the violins and viola play muted, the cello open (Greg: "sounds better. add
//               con sordino", after "The high strings are kind of strident").
//   2026-11-04  The last timpani roll on general sticks, not hard (Greg: "The final roll on the timpanis comes
//               through as clicks"): hard sticks put 24 dB more above 1 kHz into it, a tick on every stroke;
//               the fortissimo stroke after it keeps the hard stick.
//   2026-11-04  Rendered in hirajoshi (Greg: "set string-quartet-2.scd to render using \hirajoshi"):
//               ~render.(\hirajoshi), to string-quartet-2-hirajoshi.wav.
//   2026-11-05  Bounded under brown (Greg: "on string instruments should be under brown as well"): a broad
//               cut on the master around 590 Hz, and a second after re-measuring; master 0.8 for the
//               loudness they took.
//   2026-11-05  A general EQ on the master, lows up and highs down (Greg: "make the low's louder and the
//               high's much lower", "yes, and the timpanis"); master 0.58 for the timpani's fuller lows.
//   2026-11-06  The new string bodies (string-engine.scd) lift the top, so: the master's high shelf -4 dB, not -8
//               (Greg: "could we add brilliance?"), and four small cuts to stay near brown.
//   2026-11-29  Comments checked line by line against the code; 5 corrected (the form's sections B and C, the
//               flute's entry, the timpani's beats, a cut's label). The music is unchanged.

(
// The engine sits beside this file.
var engine = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "string-engine.scd" }.detect { |path| File.exists(path) };

// Five-note tunings, in cents above 1. Equal slendro is the default. In the uneven ones the second
// violin's canon (the melody two steps lower) is no longer an exact copy but a modal echo: the same
// contour on different intervals.
var tunings = (
    slendro:    [0, 240, 480, 720, 960],                                        // five equal steps
    septimal:   [1, 8/7, 21/16, 3/2, 12/7].collect { |q| q.ratiomidi * 100 },   // a just slendro
    pelog:      [0, 120, 270, 670, 785],                       // pelog's five-tone set, approximate
    thai:       [0, 1, 2, 4, 5] * (1200 / 7),                  // five of seven equal steps
    harmonic:   [8, 9, 10, 12, 14].collect { |h| (h / 8).ratiomidi * 100 },     // 7/4 at the top
    hirajoshi:  [1, 9/8, 6/5, 3/2, 8/5].collect { |q| q.ratiomidi * 100 },      // just hirajoshi
    pentatonic: [1, 9/8, 5/4, 3/2, 5/3].collect { |q| q.ratiomidi * 100 },      // just major pentatonic
    edo12:      [0, 200, 400, 700, 900]                                         // the piano's
);
// A note is a step: octave * 5 + degree. Cipher digits 1 2 3 5 6 are degrees 0-4.
var degreeOf = [nil, 0, 1, 2, nil, 3, 4];
var stepOf = { |tok| (5 * (tok.count { |c| c == $+ } - tok.count { |c| c == $- })) + degreeOf[tok[0].digit] };
var tokenOf = { |step|
    var degree = step % 5, octave = (step - degree).div(5);
    "12356"[degree].asString ++ (if(octave > 0) { "+".dup(octave).join } { "-".dup(octave.neg).join })
};
var pitch = { |tok, cents|
    var step = stepOf.(tok), degree = step % 5;
    293.66 * (2 ** ((cents[degree] / 1200) + (step - degree).div(5)))
};
// Move a line by k slendro steps (rests stay rests).
var shift = { |notes, k| notes.collect { |n| if(n[0] == \r) { n } { [tokenOf.(stepOf.(n[0]) + k)] ++ n[1..] } } };
// The first `beats` beats of a line, ending in a rest if a note would run over.
var first = { |notes, beats|
    var out = [], total = 0;
    notes.do { |n| if(total + n[1] <= beats) { out = out.add(n); total = total + n[1] } };
    if(total < beats) { out = out.add([\r, beats - total]) };
    out
};

// ---- The material ---------------------------------------------------------------------
// Each note: [pitch, beats, dynamic 0..1, how, options]; see string-engine.scd for the ways of playing.

// The cello's ostinato, one bar: low 1, 5, 1, 6, plucked.
var ostinato = [["1-", 1, 0.75, \p], ["5--", 1, 0.55, \p], ["1-", 1, 0.65, \p], ["6--", 1, 0.55, \p]];
// The viola's answer, on the off-beats of the same bar.
var offbeats = [[\r, 0.5], ["3-", 0.5, 0.55, \p], [\r, 0.5], ["2-", 0.5, 0.5, \p],
                [\r, 0.5], ["5-", 0.5, 0.55, \p], [\r, 0.5], ["3-", 0.5, 0.5, \p]];
// The first violin's melody: spiccato eighths, détaché quarters and longer notes, 32 beats.
var tune = [
    ["5", 0.5, 0.55, \st], ["6", 0.5, 0.6, \st], ["1+", 1, 0.65, \d], ["6", 0.5, 0.55, \st], ["5", 0.5, 0.5, \st], ["3", 1, 0.55, \d],
    ["2", 0.5, 0.5, \st], ["3", 0.5, 0.55, \st], ["5", 0.5, 0.6, \st], ["6", 0.5, 0.6, \st], ["5", 1, 0.6, \d], [\r, 1],
    ["6", 0.5, 0.6, \st], ["1+", 0.5, 0.65, \st], ["2+", 1, 0.7, \d], ["1+", 0.5, 0.6, \st], ["6", 0.5, 0.55, \st], ["5", 1, 0.6, \d],
    ["3", 0.5, 0.55, \st], ["5", 0.5, 0.55, \st], ["3", 0.5, 0.5, \st], ["2", 0.5, 0.5, \st], ["1", 1.5, 0.55, \d], [\r, 0.5],
    ["1+", 0.5, 0.65, \st], ["2+", 0.5, 0.7, \st], ["3+", 1, 0.75, \d], ["2+", 0.5, 0.65, \st], ["1+", 0.5, 0.6, \st], ["6", 1, 0.65, \d],
    ["5", 0.5, 0.6, \st], ["6", 0.5, 0.62, \st], ["1+", 0.5, 0.65, \st], ["6", 0.5, 0.6, \st], ["5", 1, 0.6, \d], [\r, 1],
    ["3", 0.5, 0.55, \st], ["5", 0.5, 0.58, \st], ["6", 1, 0.62, \d], ["5", 0.5, 0.55, \st], ["3", 0.5, 0.52, \st], ["2", 1, 0.55, \d],
    ["1", 0.5, 0.55, \st], ["2", 0.5, 0.55, \st], ["3", 0.5, 0.55, \st], ["2", 0.5, 0.52, \st], ["1", 2, [0.5, 0.6, 0.45], \d]
];
// The unison figure of the last section, 8 beats, growing to the loudest of the piece: eighths
// spiccato, quarters full détaché strokes.
var figure = [["6", 0.5], ["1+", 0.5], ["2+", 1], ["1+", 0.5], ["6", 0.5], ["5", 1],
              ["3", 0.5], ["5", 0.5], ["6", 0.5], ["5", 0.5], ["3", 1], ["2", 1]]
    .collect { |n, i| [n[0], n[1], 0.7 + (0.3 * i / 11), if(n[1] < 1) { \st } { \d }] };
// Two violins tapping col legno, interlocking: the first on the off-beats, the second on the beats.
var tapsOff = [[\r, 0.5], ["1+", 0.5, 0.6, \cl], [\r, 0.5], ["6", 0.5, 0.55, \cl]];
var tapsOn = [["3", 0.5, 0.55, \cl], [\r, 0.5], ["5", 0.5, 0.55, \cl], [\r, 0.5]];
// The last bar: a struck unison, then everyone plucks.
var ending = { |tok| [[tok, 0.5, 1.0, \st], [\r, 1.5], [tokenOf.(stepOf.(tok) - 5), 1, 1.0, \p], [\r, 1]] };
var pont = (pos: 0.04), tasto = (pos: 0.2);

var parts = [
    (name: \vn1, instrument: \violin, pan: -0.7, fader: 2, mute: 1, notes:
        [[\r, 8]] ++ tune
        ++ [["2+", 8, [0.3, 0.7, 0.4], \tr, pont], ["1+", 8, [0.4, 0.6, 0.15], \tr, pont]]
        ++ tapsOff.dup(4).flatten(1)
        ++ shift.(figure, 5)
        ++ ending.("1++")),
    (name: \vn2, instrument: \violin, pan: -0.35, fader: 2, mute: 1, notes:
        [[\r, 8], [\r, 2]] ++ first.(shift.(tune, -2), 30)
        ++ [["6", 8, [0.3, 0.65, 0.4], \tr, pont], ["5", 8, [0.4, 0.55, 0.15], \tr, pont]]
        ++ tapsOn.dup(4).flatten(1)
        ++ figure
        ++ ending.("1+")),
    (name: \va, instrument: \viola, pan: 0.35, fader: -5, mute: 1, notes:
        [[\r, 8]] ++ offbeats.dup(8).flatten(1)
        ++ [["3", 8, [0.3, 0.6, 0.4], \tr, pont], ["2", 8, [0.4, 0.55, 0.15], \tr, pont]]
        ++ offbeats.dup(2).flatten(1)
        ++ shift.(figure, -5)
        ++ ending.("1")),
    // The flute, like a gamelan's suling: long, ornamented notes floating over the ensemble.
    (name: \fl, instrument: \flute, pan: 0.15, notes:
        [[\r, 8], [\r, 16]]                                                 // the opening and the canon's first half
        ++ [["5+", 3, [0.4, 0.55, 0.45], \d], ["6+", 0.5, 0.5, \s], ["5+", 0.5, 0.5, \s],
            ["3+", 2, 0.5, \d], ["2+", 2, [0.5, 0.55, 0.45], \s],
            ["1+", 3, [0.45, 0.6, 0.5], \d], ["2+", 0.5, 0.5, \s], ["1+", 0.5, 0.5, \s],
            ["6", 4, [0.5, 0.6, 0.35], \d]]
        ++ [["2++", 6, [0.3, 0.6, 0.45], \d], ["1++", 1, 0.5, \s], ["6+", 1, 0.5, \s],   // over the tremolo
            ["5+", 8, [0.45, 0.6, 0.2], \d]]
        ++ [["1+", 0.5, 0.65, \st], [\r, 1.5]].dup(4).flatten(1)              // accents with the taps
        ++ shift.(figure, 5)                                                  // the unison, with violin 1
        ++ [["1++", 0.5, 1.0, \st], [\r, 1.5], ["1+", 1, 0.9, \d], [\r, 1]]),
    (name: \vc, instrument: \cello, pan: 0.7, notes:
        ostinato.dup(10).flatten(1)
        ++ [["1--", 2, 0.5, \d, tasto], ["5-", 6, 0.6, \gl, tasto], ["1--", 8, [0.6, 0.5, 0.25], \gl, tasto]]
        ++ ostinato.dup(2).flatten(1)
        ++ shift.(figure, -10)
        ++ ending.("1-")),
    // Timpani, two drums on 1 and 5: hard-stick accents trading bars, a pedal glissando roll that follows
    // the cello up to 5 and back, strokes on the beats with the second violin's taps (the drums taking
    // turns), a roll into the climax, a stroke damped by hand, and a soft open fifth to end.
    (name: \timp1, instrument: \timpani, pan: -0.1, notes:
        [[\r, 8]] ++ [["1--", 1, 0.55, \h, (mallet: \hard)], [\r, 7]].dup(4).flatten(1)
        ++ [["1--", 2, [0.35, 0.5, 0.45], \roll], ["5--", 6, [0.45, 0.8, 0.7], \glroll], ["1--", 8, [0.7, 0.6, 0.25], \glroll]]
        ++ [["1--", 1, 0.6, \h, (mallet: \hard)], [\r, 1]].dup(4).flatten(1)
        ++ [["1--", 8, [0.35, 0.9, 0.9], \roll]]                          // rolled on general sticks: hard ones click
        ++ [["1--", 1, 1.0, \h, (mallet: \hard)], ["1--", 1, 0, \damp], ["1--", 2, 0.5, \h]]),
    (name: \timp5, instrument: \timpani, pan: -0.25, notes:
        [[\r, 8], [\r, 4]] ++ [["5--", 1, 0.5, \h, (mallet: \hard)], [\r, 7]].dup(3).flatten(1)
        ++ [["5--", 1, 0.5, \h, (mallet: \hard)], [\r, 3]]
        ++ [[\r, 16]]
        ++ [[\r, 1], ["5--", 1, 0.55, \h, (mallet: \hard)]].dup(4).flatten(1)
        ++ [[\r, 8], [\r, 2], ["5--", 2, 0.5, \h]])
];

if(engine.isNil) { "string-engine.scd not found beside this file".error } { engine.load };

~toccata = (title: "String quartet no. 2, slendro toccata", file: "string-quartet-2", bpm: 120, ritard: nil,
    room: \hall, master: 0.58, tunings: tunings, tuning: \slendro, pitch: pitch, parts: parts,
    // Bounded under brown (DMV-007), measured with tools/listen.py: 400 Hz-1.3 kHz rose above it.
    masterEQ: (cuts: [[592, -3.7, 0.67], [517, -1.5, 1.41], [582, -1.7, 2.14], [200, -2.1, 4.32], [1000, -0.7, 4.32],
        [126, -0.7, 4.32]],
        // A general EQ on the whole (Greg: "make the low's louder and the high's much lower"): lows up
        // below 200 Hz, highs down above 2.5 kHz, less than the organ's since the new string bodies.
        eq3: (eqLowFreq: 200, eqLowGain: 4, eqHighFreq: 2500, eqHighGain: -4)));
~sqPiece = ~toccata;
"string-quartet-2 ready: the slendro toccata (% beats per part)".format(parts.collect { |p| p[\notes].sum(_[1]) }).postln;
)

// ---- Try it: one line at a time ------------------------------------------------------

~quartet.();                                     // the toccata, live, in equal slendro
~quartet.(\septimal);                            // in a just slendro: 1/1 8/7 21/16 3/2 12/7
~quartet.(\pelog);                               // pelog's five tones: narrow steps, then a wide gap
~quartet.(\thai);                                // five of seven equal steps (171 cents each)
~quartet.(\harmonic);                            // harmonics 8, 9, 10, 12, 14: bright, with a 7/4
~quartet.(\hirajoshi);                           // the Japanese hirajoshi scale, in just ratios
~quartet.(\pentatonic);                          // the just major pentatonic
~quartet.(\edo12);                               // the piano's pentatonic, for reference
~stopQuartet.();
~render.(\hirajoshi);                            // to ~/Desktop/string-quartet-2-hirajoshi.wav instead
~render.();                                      // in slendro, to ~/Desktop/string-quartet-2.wav

~quartet.(~chorale);                             // the chorale (after running string-quartet.scd)
