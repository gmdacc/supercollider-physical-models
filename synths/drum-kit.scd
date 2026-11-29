// A drum kit for country music, from the physics up (Greg: "we need a drum kit for country music"). string-engine.scd
// loads this file; a piece uses it as instrument \kit, one part per limb. A note is [\kick, beats, dynamic], or [\r, beats].
//
// Pieces: \kick, \snare (sticks), \brush, \cross (cross-stick), \hat (closed), \openHat, \foot (hi-hat by the foot), \crash.
// The kit follows Drumeo's guide to country: a large bass drum and a deep snare "generally tuned low", and large, "washy"
// cymbals. Cross-stick and brushes are the sounds of its ballads and verses.
//
// Every piece is a struck thing, as the timpani are: a contact force, a smooth pulse (Env.sine, a raised cosine) as long as the stick stays on, rings the
// instrument's modes. On the kick and snare a harder stroke has a shorter contact, so it reaches higher modes; the cross-stick,
// hats and crash keep one contact time, so a harder stroke only plays them louder.
//   Heads      the ideal circular membrane's modes (Bessel zeros), as on the timpani; the kick, struck at the centre, favours (0,n),
//              and the snare's modes simply fall off with frequency.
//   Snare      the wires rattle only while the head moves them: noise, its level following the head's motion.
//   Brush      not one contact but many: hundreds of wires landing over about 30 ms, so the strike is a burst of tiny impulses.
//   Cross      the stick, a free beam, cracks against the rim, and only a little reaches the head.
//   Cymbals    a thin plate has modes about evenly dense at all frequencies, far too many to list. These are drawn at random (seed),
//              spaced evenly in log frequency, about 11 an octave on the hats and 18 on the crash, so they thin out toward the top,
//              with mixed signs and long decays. Closing the hats shortens every decay.
//
// Assumed, not measured here (DMV-045 asks that this be said): every tuning, decay, level and mode gain below, and the
// plates' statistics. Not modelled: a cymbal's slow energy rise into its highs.
//
// History
//   2026-11-06  Created for the country waltz. Each piece's pitch and decay measured from a test render.
//   2026-11-28  Comments: the pulse is Env.sine's raised cosine, not a half sine. The 0.6366 below is a half
//               sine's area; the raised cosine's is 0.5, so a stroke carries about 21% less momentum than vel
//               says. That is a level only, and each part's level is set by ear; the sound is unchanged.
//   2026-11-29  Comments checked line by line against the code; 3 corrected (which strokes shorten their
//               contact, the heads' modes, the cymbals' spacing). The sound is unchanged.
//   2026-11-29  The hats' open hold is 0.45, as openHat plays it.

(
var ratios = [1, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.5];                  // a membrane's modes over its lowest
var push = { |contact, vel|                                                        // a stick's momentum, as a pulse
    EnvGen.ar(Env.sine(1), 1, timeScale: contact) / (contact * SampleRate.ir * 0.6366) * vel };
var plateModes = { |count, low, high, t60Low, t60High, rise, seed|
    var saved = thisThread.randData, modes;
    thisThread.randSeed = seed;
    modes = (0..count - 1).collect { |i|
        var x = i / (count - 1), f = low * ((high / low) ** x) * rrand(0.97, 1.03);
        [f, t60Low * ((t60High / t60Low) ** x), rrand(0.6, 1.2) * [-1, 1].choose * (1 + (rise * x * x))]
    };
    thisThread.randData = saved;
    modes
};
var hatModes = plateModes.(56, 420, 13500, 1.6, 0.5, 26, 5);
var crashModes = plateModes.(110, 210, 14000, 3.4, 1.0, 9, 9);
var klank = { |m, x, scale = 1|
    Klank.ar(`[m.collect(_[0]), m.collect(_[2]), m.collect(_[1])], x, decayscale: scale) };

~sqDefs = ~sqDefs ++ [
    // A 22-inch bass drum, a felt beater, a pillow inside: low and short.
    SynthDef(\sqKick, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.2), vel = \vel.ir(0.7), f0 = \f0.ir(54);
        var force = push.(0.0075 - (0.0045 * vel), vel);
        var tension = 1 + (0.2 * vel * EnvGen.kr(Env.perc(0, 0.08, 1, -4)));      // a hard stroke stretches the head
        var head = DynKlank.ar(`[ratios[[0, 1, 3, 4, 7]], [1, 0.2, 0.45, 0.1, 0.16], [0.34, 0.13, 0.16, 0.09, 0.07]],
            force, f0 * tension);
        var shell = Klank.ar(`[[170, 310, 490, 780], [0.3, 0.26, 0.16, 0.1], [0.07, 0.06, 0.04, 0.03]], force);
        var beater = BPF.ar(force, 2400, 1.1) * 3;                                 // the felt on the head
        Line.kr(0, 0, 0.8, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(head + shell + beater) * level, pan));
    }),
    // A deep 14-inch snare, tuned low. brush 1: a wire brush's burst of tiny contacts in place of the stick.
    SynthDef(\sqSnare, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.2), vel = \vel.ir(0.7), f0 = \f0.ir(172);
        var brush = \brush.ir(0), wires = \wires.ir(1);
        var stick = push.(0.0016 - (0.0009 * vel), vel);
        var bristles = Dust2.ar(9000) * EnvGen.ar(Env.perc(0.004, 0.032, 1, -3)) * 0.05 * vel;
        var force = (stick * (1 - brush)) + (bristles * brush);
        var head = Klank.ar(`[ratios, [1, 0.8, 0.6, 0.5, 0.45, 0.35, 0.3, 0.25],
            [0.24, 0.17, 0.13, 0.12, 0.1, 0.08, 0.07, 0.06]], force, f0);
        var moving = Amplitude.ar(head, 0.0006, 0.055);
        var rattle = BPF.ar(WhiteNoise.ar, 4200, 1.3) + (HPF.ar(WhiteNoise.ar, 6500) * 0.4);
        var shell = Klank.ar(`[[440, 880, 1320], [0.22, 0.14, 0.08], [0.05, 0.04, 0.03]], force);
        Line.kr(0, 0, 0.7, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(head + shell + (rattle * moving * wires * 0.9)) * level, pan));
    }),
    // A cross-stick: the stick's beam modes and the metal rim, a very short crack, and a touch of the head.
    SynthDef(\sqCross, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.2), vel = \vel.ir(0.7);
        var force = push.(0.0005, vel);
        var beam = Klank.ar(`[[1040, 2870, 5620], [1, 0.5, 0.2], [0.035, 0.022, 0.012]], force);
        var rim = Klank.ar(`[[1900, 3350, 4700, 6400], [0.6, 0.5, 0.35, 0.2], [0.05, 0.04, 0.03, 0.02]], force);
        var head = Klank.ar(`[[172, 274], [0.5, 0.3], [0.07, 0.05]], force);
        Line.kr(0, 0, 0.3, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(beam + rim + head) * level, pan));
    }),
    // Hi-hats: two plates. hold: how open they are, as a scale on every decay (0.03 closed, 0.45 open). A foot's close is
    // the same plates clapping together, softer and lower.
    SynthDef(\sqHat, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.2), vel = \vel.ir(0.7);
        var hold = \hold.ir(0.03), contact = \contact.ir(0.0004), cut = \cut.ir(14000);
        var sound = klank.(hatModes, push.(contact, vel), hold);
        Line.kr(0, 0, (hold * 2.4) + 0.05, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(LPF.ar(HPF.ar(sound, \low.ir(1000)), cut)) * level, pan));
    }),
    // A large, thin crash: washy.
    SynthDef(\sqCrash, {
        var out = \out.ir(0), pan = \pan.ir(0), level = \level.ir(0.2), vel = \vel.ir(0.7);
        var sound = klank.(crashModes, push.(0.0007, vel));
        Line.kr(0, 0, 3.6, doneAction: Done.freeSelf);
        Out.ar(out, Pan2.ar(LeakDC.ar(sound) * level, pan));
    })
];

~sqInstruments[\kit] = (kind: \drum, kit: true, pieces: (
    kick:    (def: \sqKick, level: 1.0),
    snare:   (def: \sqSnare, level: 0.4),
    brush:   (def: \sqSnare, level: 1.0, args: [\brush, 1]),
    cross:   (def: \sqCross, level: 0.8),
    hat:     (def: \sqHat, level: 0.2, args: [\hold, 0.03, \low, 3500]),
    openHat: (def: \sqHat, level: 0.09, args: [\hold, 0.45, \low, 2800]),
    foot:    (def: \sqHat, level: 2.5, args: [\hold, 0.02, \contact, 0.003, \cut, 5000, \low, 200]),
    crash:   (def: \sqCrash, level: 0.06)
));

// One limb: each stroke its own synth, a few milliseconds off the grid, as a drummer is.
~sqKitPart = { |part, inst, at, add, verbBus, nodeBase|
    var b = 0, node = nodeBase;
    part[\notes].do { |n|
        if((n[0] != \r) and: { inst[\off] != true }) {
            var piece = inst[\pieces][n[0]];
            piece ?? { "kit: no piece called %".format(n[0]).warn };
            piece !? {
                add.(at.(b) + rrand(0, part[\loose] ? 0.005), [\s_new, piece[\def], node, 0, 100, \out, verbBus, \pan, part[\pan] ? 0,
                    \level, piece[\level] * (part[\fader] ? 0).dbamp, \vel, n[2]] ++ (piece[\args] ? []));
                node = node + 1;
            };
        };
        b = b + n[1];
    };
};
)
