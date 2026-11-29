// The passacaglia (string-quartet-3.scd) on a big church organ, with the timpani, in a cathedral.
//
// The same composition: this file loads the passacaglia and plays its notes, its tempo, its slowing
// at the end and its tuning (just hirajoshi), on physically modelled organ pipes instead of strings
// and flute. The players become an organist's hands and feet:
//   the ground (the cello's line)                    Pedal: the feet
//   the first violin's line and the flute's          Great: the main manual, the right hand
//   the second violin's line and the viola's         Swell: the second manual, the left hand
//   the timpani                                      as before, louder
//
// The organ is the cathedral's own (string-engine.scd, ~sqOrgan: a permanent installation, DMV-048);
// this piece only chooses which of its stops to draw.
// An organ has no dynamics under the fingers: it grows by drawing stops. So the registration grows
// with the variations, as organists build a passacaglia (Bach's in C minor is the famous one):
//   theme   the pedal alone, soft: Subbass 16' and Octave 8'
//   1       the viola's song on the Swell's Gedackt 8' and Flute 4': stopped and open flute pipes
//   2       the second violin joins on the same stops; the timpani enter
//   3       the first violin's tune on the Great's Principal 8'; the Swell's harmony on Gedackt
//           and Gamba (a narrow, string-toned pipe); the pedal adds its Principal 16'
//   4       Principal 8' and Octave 4' on the Great; the Swell adds its Flute 4'; Choralbass 4' in
//           the pedal
//   5       the climax: the full plenum, Principal 8', Octave 4', Superoctave 2' and a four-rank
//           Mixture on the Great; Principal 4' on the Swell; the pedal's mixture
//   6       suddenly quiet: the plucked notes detached, the Swell's on a Gedackt, the pedal's on
//           Subbass and Octave; and the flute's song on the Great's open Flute 8', the pipe alone
//   7       broad, under the climax: Principal 8' and Flute 8' on the Great, Gedackt and Gamba on the
//           Swell, the pedal's 16', 8' and 4'
//   coda    soft again: Flute 8', Gedackt 8', Subbass and Octave; the last chord held, released into
//           the cathedral
//
// The pipes (string-engine.scd, \sqPipe): the flute's physics, a jet of wind driving an air column,
// voiced as an organ's flue pipes, one pipe per note and rank, each speaking from its own rising wind
// (the big pedal pipes take more than half a second, as real ones are slow). Every stop's ranks are
// in tune with the piece's tuning, mixtures included: a mixture's ranks are harmonics of the note.
//
// The room: the cathedral, larger and wetter than the chorale's (rt60 10 s in the middle of the range,
// 3.5 s at 4 kHz). It hears only what is above 90 Hz: the 16' pedal's fundamentals stay dry, so the
// harmony does not drown in a boom, while its upper partials and everything else fill the nave.
//
// The cathedral is not empty: someone walks down a side aisle now and then, footsteps echoing off the
// stone, and in the pews people shuffle their feet, cough and sniff, and now and then hard wooden plates
// or sticks knock, flip and bounce into each other (string-engine.scd,
// ~sqAmbienceEvents). Each sound is placed in the nave and heard with its echoes off the walls and
// the vault. They are off by default: ~ambience.() switches them on (and off again), while it plays too.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return. Nothing sounds yet.
//   2. Run ~quartet.(); in the "Try it" section. It boots its own server (it may click as the
//      speakers open), then plays, about three and a half minutes and the cathedral's ring.
//      ~renderOrganPassacaglia.() writes it to ~/Desktop/organ-passacaglia.wav instead.
//   ~stopQuartet.() stops it.
//
// History
//   2026-11-04  Created (Greg: "make another version of this on a church organ. The pipe sound is almost
//               the organ sound.", "call it organ-passacaglia.scd", "Big church organ. Lots of reverb.
//               Keep timpanis make them louder.", "same composition and default tuning").
//   2026-11-05  The organ is the cathedral's own (~sqOrgan, DMV-048: "Permanent installation"); this piece
//               names divisions. The cathedral's people (Greg: "add cathedral effects. shuffling feet.
//               someone occassionally walking with footsteps eccoing", "People coughing.", "Sniffling
//               echos...", "make it a toggle so we can turn it on and off"): ~ambience.
//   2026-11-05  A general EQ on the master: +4 dB below 200 Hz, -8 dB above 2.5 kHz (Greg: "make the low's
//               louder and the high's much lower"), and on the timpani; master 0.3 for their fuller lows.
//   2026-11-05  The cathedral's people off by default (Greg: "I'd like the church ambiance off by default
//               in the next revision"), in renders too ("set it off by default there too"); ~ambience.()
//               turns them on live, ~renderOrganPassacaglia.(ambience: true) in a render.
//   2026-11-05  Bounded under brown (Greg: "brown for the organ"): cuts at 710 and 759 Hz on the master;
//               master 0.41 (the loudest performances peak near -6 dBFS).
//   2026-11-05  Wooden claps among the people (Greg: "wooden-claps might be interesting to add.", "hard
//               wooden plates or sticks banging and flipping into each other.").
//   2026-11-28  A note for the student repository: master is 0.3 in the piece below, not the 0.41 of the
//               2026-11-05 entry above; the final renders peak at -6.8 and -6.2 dBFS (VERIFY.md).
//   2026-11-29  Comments checked line by line against the code; 2 corrected (variation 6's stops, a pipe
//               per rank). The music is unchanged.

(
// The passacaglia's file, beside this one. Only its ( ... ) block is
// run (it loads the engine and defines ~passacaglia), not its "Try it" lines.
var source = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "string-quartet-3.scd" }.detect { |path| File.exists(path) };
var block = source !? { |path|
    var code = File.readAllString(path), start = code.find("\n(\n") + 1;
    code.copyRange(start, code.find("\n)\n", offset: start) + 2)
};
var notesOf, timpani, parts;
// The registration, by section: each section is 24 beats (the theme at 0, variation 1 at 24, ...,
// the coda at 192).
var great = [
    [72, [\principal8]],
    [96, [\principal8, \octave4]],
    [120, [\principal8, \octave4, \superoctave2, \mixture]],
    [144, [\flute8]],
    [168, [\principal8, \flute8]],
    [192, [\flute8]]
];
var swell = [
    [24, [\gedackt8, \flute4]],
    [72, [\gedackt8, \gamba8]],
    [96, [\gedackt8, \gamba8, \flute4]],
    [120, [\gedackt8, \gamba8, \flute4, \principal4]],
    [144, [\gedackt8]],
    [168, [\gedackt8, \gamba8]],
    [192, [\gedackt8]]
];
var pedal = [
    [0, [\subbass16, \octave8]],
    [72, [\subbass16, \principal16, \octave8]],
    [96, [\subbass16, \principal16, \octave8, \choralbass4]],
    [120, [\subbass16, \principal16, \octave8, \choralbass4, \pedalMixture]],
    [144, [\subbass16, \octave8]],
    [168, [\subbass16, \octave8, \choralbass4]],
    [192, [\subbass16, \octave8]]
];

if(block.isNil) { "string-quartet-3.scd not found beside organ-passacaglia.scd".error } { block.compile.value };

notesOf = { |name| ~passacaglia[\parts].detect { |p| p[\name] == name }[\notes] };
timpani = ~passacaglia[\parts].select { |p| p[\instrument] == \timpani };
parts = [
    (name: \pedal, instrument: \organ, division: \pedal, registration: pedal, notes: notesOf.(\vc)),
    (name: \greatTop, instrument: \organ, division: \great, registration: great, notes: notesOf.(\vn1)),
    (name: \greatDescant, instrument: \organ, division: \great, registration: great, notes: notesOf.(\fl)),
    (name: \swellTop, instrument: \organ, division: \swell, registration: swell, notes: notesOf.(\vn2)),
    (name: \swellLow, instrument: \organ, division: \swell, registration: swell, notes: notesOf.(\va))
] ++ timpani.collect { |p| p.copy.put(\fader, 6) };    // the timpani, louder

~organPassacaglia = ~passacaglia.copy.putAll((title: "The passacaglia on a church organ", file: "organ-passacaglia",
    room: \cathedral, roomSet: (wet: 1.4, rt60Low: 10, rt60High: 3.5, size: 1.3, predelay: 0.06),
    verbCut: 90, tail: 14, master: 0.3, parts: parts,
    // The cathedral's people: two walks down a side aisle, and from the pews, shuffling, coughing and
    // sniffing, so many a minute on average. Off by default; ~ambience.() switches them on.
    ambience: (walks: 2, shuffles: 4, coughs: 2, sniffles: 2.5, claps: 0.8),
    // Bounded under brown (DMV-007: -6.02 dB per octave), the organ's own color: measured with
    // tools/listen.py, only 631-794 Hz rose above the brown line through the mids (+4.3 dB beyond the
    // 3 dB allowed), where the melody's 8' pipes sit. The first cut, re-measured, needed a second.
    masterEQ: (cuts: [[710, -4.3, 2.14], [759, -2.8, 2.14]],
        // A general EQ on the whole (Greg: "make the low's louder and the high's much lower. just do a
        // general eq on the whole thing"): lows up below 200 Hz, highs well down above 2.5 kHz.
        eq3: (eqLowFreq: 200, eqLowGain: 4, eqHighFreq: 2500, eqHighGain: -8))));
~sqPiece = ~organPassacaglia;
// ~renderOrganPassacaglia.() writes it to ~/Desktop/organ-passacaglia.wav, faster than real time,
// even if another piece was loaded since; ~renderOrganPassacaglia.(\slendro) to organ-passacaglia-slendro.wav;
// ~renderOrganPassacaglia.(nil, "~/mine.wav") names the file itself. The cathedral's people are left out
// of renders; ~renderOrganPassacaglia.(ambience: true) puts them in (organ-passacaglia-people.wav).
~renderOrganPassacaglia = { |tuning, path, ambience = false| ~render.(path, ~organPassacaglia, tuning, nil, ambience) };
"organ-passacaglia ready: the passacaglia on a church organ, in %".format(~organPassacaglia[\tuning]).postln;
)

// ---- Try it: one line at a time ------------------------------------------------------

~quartet.();                                     // the organ passacaglia, live, in just hirajoshi
~ambience.();                                    // the cathedral's people on (off by default), or off again
~stopQuartet.();
~renderOrganPassacaglia.();                      // to ~/Desktop/organ-passacaglia.wav instead
~renderOrganPassacaglia.(\slendro);              // in slendro, to ~/Desktop/organ-passacaglia-slendro.wav
~renderOrganPassacaglia.(ambience: true);        // with the cathedral's people, to organ-passacaglia-people.wav
