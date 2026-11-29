// Mix: the equaliser every piece here shares, one per instrument, like a mixing desk's channel strip
// (the kit, the steel, the ukulele, the banjos, the chickens, the coop bell and the night sounds have
// none; the organ, ~mixEQ3 alone).
//
// It works on an instrument's finished sound, after the physical model and before the pan
// (slendro-bars.scd applies it to each panned pair): it shapes how the instrument sits beside the
// others, and changes nothing in how it is made. Each piece keeps its instruments' settings beside
// their places in the stereo field.
//
//   lowCut              Hz: a high-pass (12 dB per octave) just under the instrument's lowest
//                       note, so nothing rumbles beneath it
//   mudFreq, mudGain,   a dip (dB, negative) where the instrument piles up against the others,
//   mudQ                usually 200-500 Hz: the "mud" of a mix is several instruments' low mids
//                       ringing on top of one another
//   presFreq, presGain  a lift (dB) where the instrument speaks: a violin's bridge hill near
//                       3 kHz, a bar's bright partials
//   airFreq, airGain    a shelf (dB) above airFreq
//   eqLowFreq ... eqHighGain   the general 3-way equaliser below (~mixEQ3); after it come the
//                       parametric ~mixEQ8 (eq1Type ... eq8Q) and the compressor ~mixComp, last
//
// The rooms take a lowCut too, on what goes into the reverb only: low notes ringing for seconds
// in a reverberant room are the other half of a muddy mix. The direct sound keeps its low end.
//
// Every setting at its default leaves the sound as it was (the high-pass at 20 Hz).
// How a piece uses it: call ~mixEQ.(sig) once inside a SynthDef; that gives the SynthDef these
// controls, and the piece passes an instrument's settings when it plays it: ~mixArgs.(eq).
//
// History
//   2026-11-04  Created (Greg: "Do a mix pass on all our pieces. Make sure things are panned in
//               stereo and each instrument is EQ'ed so the frequency spectrum isn't muddy").
//   2026-11-05  ~mixEQ8, a parametric equaliser like a DAW's, and ~mixComp, a compressor; both end every
//               strip and sit on the masters (Greg: "we should also have compression tools for the mix as
//               well as a general EQ like ableton has", "we should have shelves, boosts/cuts with Q",
//               "we need a general compressor, see what supercollider provides for us").
//   2026-11-05  Every instrument's strip ends in ~mixEQ3 (Greg: "each instrument can have it's own
//               general EQ").
//   2026-11-06  ~mixSway, a swung sine on a part's place in the stereo field (Greg: "we should add some stereo effects").
//   2026-11-05  ~mixEQ3, a general 3-way equaliser, and ~mixCuts, cuts bounding a mix under a color
//               (Greg: "we also need a general 3-way Equalizer tool", "filter a spectrum into brown or
//               pink noise to control the spectrum so it's bounded ... a series of filters to lower
//               the spectrum").
//   2026-11-29  Comments checked line by line against the code and corrected where they disagreed
//               (which instruments have a strip, its order, the biquads a band). The sound is unchanged.
//   2026-11-29  The list of instruments with no strip names the coop bell and the night sounds too.

(
~mixEQ = { |sig|
    var lowCut = \lowCut.kr(20), mudFreq = \mudFreq.kr(300), mudGain = \mudGain.kr(0), mudQ = \mudQ.kr(1);
    var presFreq = \presFreq.kr(3000), presGain = \presGain.kr(0), airFreq = \airFreq.kr(8000), airGain = \airGain.kr(0);
    sig = HPF.ar(sig, lowCut);
    sig = BPeakEQ.ar(sig, mudFreq, mudQ.reciprocal, mudGain);
    sig = BPeakEQ.ar(sig, presFreq, 1, presGain);
    ~mixComp.(~mixEQ8.(~mixEQ3.(BHiShelf.ar(sig, airFreq, 1, airGain))))
};
// An instrument's settings, (lowCut: 180, mudGain: -3, eq1Type: \bell, eq1Freq: 900, eq1Gain: -3), as
// arguments for Synth, s_new or an Event.
// EQ8 bands given as eq1Type, eq1Freq, eq1Gain, eq1Q (any of them; the others take their defaults) become
// the band's coefficients, worked out for the sample rate sr (~mixRate if not given).
~mixArgs = { |eq, sr|
    var e = (eq ? ()).copy, out = [];
    8.do { |i|
        var n = i + 1, key = { |name| ("eq" ++ n ++ name).asSymbol };
        if([\Type, \Freq, \Gain, \Q].any { |nm| e[key.(nm)].notNil }) {
            var cs = ~mixEQ8Coefs.(e[key.(\Type)] ? \off, e[key.(\Freq)] ? ~mixEQ8Freqs[i], e[key.(\Gain)] ? 0,
                e[key.(\Q)] ? 0.71, sr ? ~mixRate);
            [\Type, \Freq, \Gain, \Q].do { |nm| e.removeAt(key.(nm)) };
            5.do { |k| out = out ++ [key.("a" ++ k), cs[0][k], key.("b" ++ k), cs[1][k]] };
        };
    };
    e.asPairs ++ out
};

// A general 3-way equaliser, for a master or anything else: a low shelf, a peak or dip in the middle,
// and a high shelf (the RBJ cookbook filters BLowShelf, BPeakEQ and BHiShelf). Every gain at 0 dB
// leaves the sound as it was.
//   eqLowFreq, eqLowGain             the low shelf's corner (Hz) and its gain below it (dB)
//   eqMidFreq, eqMidGain, eqMidQ     a peak (or a dip, with a negative gain) around eqMidFreq
//   eqHighFreq, eqHighGain           the high shelf's corner and its gain above it
~mixEQ3 = { |sig|
    var lowF = \eqLowFreq.kr(250), lowG = \eqLowGain.kr(0);
    var midF = \eqMidFreq.kr(1000), midG = \eqMidGain.kr(0), midQ = \eqMidQ.kr(0.7);
    var highF = \eqHighFreq.kr(4000), highG = \eqHighGain.kr(0);
    sig = BLowShelf.ar(sig, lowF, 1, lowG);
    sig = BPeakEQ.ar(sig, midF, midQ.reciprocal, midG);
    BHiShelf.ar(sig, highF, 1, highG)
};

// A parametric equaliser like a DAW's (Ableton's EQ Eight): eight bands, each with a type, a frequency
// (Hz), a gain (dB) and a Q. Types: \off; \lowCut and \highCut (12 dB per octave), \lowCut24 and
// \highCut24 (24: two stages, Linkwitz-Riley at Q 0.71); \lowShelf and \highShelf (gain beyond the corner,
// Q its steepness: 0.71 a smooth shelf, higher a bump at the corner); \bell (a boost or cut around the
// frequency, Q its narrowness); \notch (a narrow removal). Set as eq1Type, eq1Freq, eq1Gain, eq1Q ...
// eq8Q; every band starts \off.
// The language works out each band's RBJ cookbook coefficients (~mixEQ8Coefs) and the synth only
// filters, two biquads (SOS) a band, the second flat but for the 24 dB cuts: so it costs little even
// on the strings' one-sample blocks, where any arithmetic in the synth runs at the sample rate. So
// settings go through ~mixArgs (or ~sqMasterEQ live), which converts them. A change while it plays
// takes effect at once (a glide on each coefficient doubled the strings' render time). ~mixRate: the
// sample rate they are worked out for (renders 44100; live play sets the server's).
~mixRate = ~mixRate ? 44100;
~mixEQ8Freqs = [80, 200, 500, 1000, 2000, 4000, 8000, 12000];
~mixEQ8Coefs = { |type, f, gain, q, sr|
    var w0 = 2pi * f.clip(10, sr * 0.45) / sr, cw = cos(w0), sw = sin(w0);
    var alpha = sw / (2 * q.max(0.05)), a = 10 ** (gain / 40), sa = a.sqrt;
    var c = switch(type,
        \lowCut, { [(1 + cw) / 2, (1 + cw).neg, (1 + cw) / 2, 1 + alpha, -2 * cw, 1 - alpha] },
        \lowCut24, { [(1 + cw) / 2, (1 + cw).neg, (1 + cw) / 2, 1 + alpha, -2 * cw, 1 - alpha] },
        \highCut, { [(1 - cw) / 2, 1 - cw, (1 - cw) / 2, 1 + alpha, -2 * cw, 1 - alpha] },
        \highCut24, { [(1 - cw) / 2, 1 - cw, (1 - cw) / 2, 1 + alpha, -2 * cw, 1 - alpha] },
        \lowShelf, { [a * ((a + 1) - ((a - 1) * cw) + (2 * sa * alpha)), 2 * a * ((a - 1) - ((a + 1) * cw)),
            a * ((a + 1) - ((a - 1) * cw) - (2 * sa * alpha)), (a + 1) + ((a - 1) * cw) + (2 * sa * alpha),
            -2 * ((a - 1) + ((a + 1) * cw)), (a + 1) + ((a - 1) * cw) - (2 * sa * alpha)] },
        \highShelf, { [a * ((a + 1) + ((a - 1) * cw) + (2 * sa * alpha)), -2 * a * ((a - 1) + ((a + 1) * cw)),
            a * ((a + 1) + ((a - 1) * cw) - (2 * sa * alpha)), (a + 1) - ((a - 1) * cw) + (2 * sa * alpha),
            2 * ((a - 1) - ((a + 1) * cw)), (a + 1) - ((a - 1) * cw) - (2 * sa * alpha)] },
        \bell, { [1 + (alpha * a), -2 * cw, 1 - (alpha * a), 1 + (alpha / a), -2 * cw, 1 - (alpha / a)] },
        \notch, { [1, -2 * cw, 1, 1 + alpha, -2 * cw, 1 - alpha] },
        { [1, 0, 0, 1, 0, 0] });
    var sos = [c[0] / c[3], c[1] / c[3], c[2] / c[3], c[4].neg / c[3], c[5].neg / c[3]];    // SOS: a0 a1 a2 b1 b2
    [sos, if([\lowCut24, \highCut24].includes(type)) { sos } { [1, 0, 0, 0, 0] }]
};
~mixEQ8 = { |sig|
    8.do { |i|
        var n = i + 1;
        var c1 = 5.collect { |k| NamedControl.kr(("eq" ++ n ++ "a" ++ k).asSymbol, [1, 0, 0, 0, 0][k]) };
        var c2 = 5.collect { |k| NamedControl.kr(("eq" ++ n ++ "b" ++ k).asSymbol, [1, 0, 0, 0, 0][k]) };
        sig = SOS.ar(SOS.ar(sig, *c1), *c2);
    };
    sig
};

// A compressor, built from the parts SuperCollider gives (its own Compander has a hard knee and no
// makeup or RMS): the level is measured over the channels together (stereo-linked), as RMS over 10 ms
// (compRMS 1) or as the peak (compRMS 0); above compThresh (dB) it is turned down to a slope of
// 1 / compRatio, easing in over a soft knee compKnee dB wide (Giannoulis, Massberg and Reiss, 2012); the
// gain reduction falls with the time constant compAttack (s) and recovers with compRelease; compMakeup
// (dB) turns it back up; compMix blends it with the dry sound (parallel compression). At compRatio 1
// (as it starts) it leaves the sound alone. For a master, compRatio 2, compThresh -18, compAttack
// 0.03, compRelease 0.3 is a gentle glue.
~mixComp = { |sig|
    var thresh = \compThresh.kr(0), ratio = \compRatio.kr(1), attack = \compAttack.kr(0.01);
    var release = \compRelease.kr(0.15), knee = \compKnee.kr(6).max(0.01), makeup = \compMakeup.kr(0);
    var mix = \compMix.kr(1), rms = \compRMS.kr(1);
    var chans = sig.asArray;
    var peak = chans.collect(_.abs).reduce(\max);
    var meanSq = chans.collect { |c| RunningSum.ar(c.squared, 441) / 441 }.sum / chans.size;
    var level = Select.ar(rms, [peak, meanSq.max(0).sqrt]).max(1e-6).ampdb;
    var over = level - thresh, slope = ratio.max(1).reciprocal - 1;
    var gr = Select.ar((over > (knee / -2)) + (over > (knee / 2)),
        [DC.ar(0), slope * (over + (knee / 2)).squared / (2 * knee), slope * over]);
    var smooth = LagUD.ar(gr, release * 6.91, attack * 6.91);    // Lag's times are to -60 dB: 6.91 time constants
    (sig * (1 - mix)) + (sig * (smooth + makeup).dbamp * mix)
};

// Cuts that bound a mix's spectrum under a color (DMV-007: the slope of the energy density in dB per
// octave; pink -3.01, brown -6.02). tools/listen.py measures a render against the color, drawn through
// its mids, and suggests the cuts that would bring the bands above it down. Up to eight peaking filters,
// cutFreqs, cutGains (dB) and cutQs; a slot at 0 dB leaves the sound alone.
~mixCuts = { |sig|
    var freqs = \cutFreqs.kr(1000 ! 8), gains = \cutGains.kr(0 ! 8), qs = \cutQs.kr(1 ! 8);
    8.do { |i| sig = BPeakEQ.ar(sig, freqs[i], qs[i].reciprocal, gains[i]) };
    sig
};
// A master's settings as messages for its node: (eq3: (eqLowGain: -2, eqHighGain: 1.5),
// cuts: [[710, -4.3, 2.1], ...], eq8: (eq1Type: \lowShelf, eq1Freq: 120, eq1Gain: -2),
// comp: (compRatio: 2, compThresh: -18)), the cuts as listen.py prints them.
// Stereo sway (Greg: "a quick back and forth pan on a sine wave", "perhaps a swung sine wave", "perhaps it's own
// unique contribution"): how far to move a part's place in the stereo field, on a sine swung like a rhythm. The first
// half of each cycle takes `swing` of its length: 0.5 is even, 0.62 lingers on one side and hurries back. Rate in Hz,
// depth in pan units either way. Each synth draws its own rate (within 6%) and phase, and the rate wanders a little,
// so no two parts move together. In a SynthDef: Pan2.ar(sig, (pan + ~mixSway.(rate, swing, depth)).clip(-1, 1)).
~mixSway = { |rate, swing, depth|
    var phase = LFSaw.kr(rate * Rand(0.94, 1.06) * (1 + (0.06 * LFNoise2.kr(0.9))), Rand(0, 2)).range(0, 1);
    var first = phase < swing;
    var warped = (first * (phase / (2 * swing))) + ((1 - first) * (0.5 + ((phase - swing) / (2 * (1 - swing)))));
    depth * (sin(2pi * warped) - ((4 * swing - 2) / pi))      // less its mean, so the part stays in its seat
};

~mixMasterMsgs = { |node, master|
    var cuts = (master[\cuts] ? []).keep(8), pad = { |list, fill| list ++ (fill ! (8 - list.size)) };
    var msgs = [];
    [\eq3, \eq8, \comp].do { |k| master[k] !? { |e| msgs = msgs.add([\n_set, node] ++ ~mixArgs.(e)) } };
    if(cuts.notEmpty) {
        msgs = msgs ++ [
            [\n_setn, node, \cutFreqs, 8] ++ pad.(cuts.collect(_[0]), 1000),
            [\n_setn, node, \cutGains, 8] ++ pad.(cuts.collect(_[1]), 0),
            [\n_setn, node, \cutQs, 8] ++ pad.(cuts.collect(_[2]), 1)
        ];
    };
    msgs
};
"mix ready".postln;
)
