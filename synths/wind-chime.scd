// Wind chime: aluminium tubes hung in a ring, struck by a clapper that the wind swings about.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return.
//      It boots the server if needed and posts the set: each tube's pitch, its length, and
//      where to hang it. The Post window should end with "wind-chime ready".
//   2. Run ~wind.(\breeze); in the "Try it" section. ~calm.() lets the wind die down.
//   Cmd-. (Cmd-period) stops all sound and the wind; the reverb comes back on its own.
//
// The physics (DMV-045: simulate the physics of the sound as much as possible):
//   - A tube is a free-free beam. Its modes are at (beta_n L)^2 over the first:
//     1, 2.756, 5.404, 8.933, 13.34, 18.64, the same partials as the bars in bells.scd.
//   - Each mode is two sines a hair apart: a real tube is never perfectly round, so its two
//     bending planes ring at slightly different frequencies and the mode shimmers.
//   - The clapper hangs at one height and the tubes' tops line up, so it meets each tube at
//     a different fraction of its length. Each mode rings in proportion to its shape at that
//     point: a strike near one of a mode's nodes leaves that mode quiet.
//   - A harder strike is a shorter contact, and a shorter force pulse reaches higher modes:
//     each mode is weighted by a half-sine pulse's spectrum at its frequency.
//   - Tubes are hung at the fundamental's node, 22.4% from the top, so they ring longest.
//   - The wind is a speed that wanders toward a set strength, with gusts (an Ornstein-
//     Uhlenbeck process). It strikes more often and harder as it rises (rate ~ speed^2), and
//     it swings the clapper around the ring, so neighbouring tubes tend to sound in turn.
//   Assumed, not modelled or measured: how fast the modes die (decay time ~ frequency^-0.8,
//   the fundamental ringing ~9 s at D4), the click of the contact, and the size of the split.
//   Lengths are for 25.4 mm aluminium tube with a 1.65 mm wall.
//
// Partials at or above 0.45 x the sample rate are muted (DMV-026), so nothing aliases.
//
// History
//   2026-11-04  Created.
//   2026-11-04  Slendro is the default tuning (Greg: "I really like slendro").
//   2026-11-04  Mix pass (Greg: "Do a mix pass on all our pieces..."): six tubes in six places
//               (the ring had put them on three, each hiding the one behind it), a high-pass
//               under the longest tube (mix.scd), and the reverb fed only above 250 Hz.

(
// The mixing desk's equaliser (mix.scd), beside this file or in the repo's synths folder.
var mixFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "mix.scd" }.detect { |path| File.exists(path) };
var roots = [4.730041, 7.853205, 10.995608, 14.137165, 17.278760, 20.420352];   // beta_n L
var modeRatios = (roots / roots[0]).squared;
// The shape of free-free mode n at fraction u along the tube (it is +-2 at the ends).
var shape = { |n, u|
    var b = roots[n], a = b * u;
    var sigma = (cosh(b) - cos(b)) / (sinh(b) - sin(b));
    cosh(a) + cos(a) - (sigma * (sinh(a) + sin(a)))
};
// The spectrum of a half-sine force pulse lasting tc seconds, at f Hz, scaled to 1 at 0 Hz.
var pulse = { |f, tc|
    var x = 2 * f * tc;
    if((x - 1).abs < 1e-6) { pi / 4 } { (cos(pi * f * tc) / (1 - x.squared)).abs }
};
// Aluminium tube: speed sqrt(E / rho) in m/s, and the radius of gyration of its cross-section.
var barSpeed = (69e9 / 2700).sqrt;
var gyration = ((0.0254.squared + (0.0254 - (2 * 0.00165)).squared) / 16).sqrt;

if(mixFile.isNil) { "mix.scd not found beside wind-chime.scd".error } { mixFile.load };

// Tunings: the tubes in cents above the longest, the form a MIDI Tuning Standard retuning
// table takes. Add your own: ~chimeTunings[\mine] = [0, 150, 350, 700, 850, 1200]; ~hang.(\mine);
~chimeTunings = (
    pentatonic: [1, 9/8, 5/4, 3/2, 5/3, 2].collect { |q| q.ratiomidi * 100 },     // just: D E F# A B D
    harmonic:   [8, 9, 10, 11, 12, 14].collect { |h| (h / 8).ratiomidi * 100 },   // harmonics 8-14 of D
    slendro:    [0, 240, 480, 720, 960, 1200],                                    // five equal steps (the default)
    pelog:      [0, 120, 270, 540, 670, 950],                                     // one pelog, roughly
    edo12:      [0, 200, 400, 700, 900, 1200],                                    // the piano's pentatonic
    rast:       [0, 200, 350, 500, 700, 1050]                                     // neutral third and seventh
);
~chimeLow = 293.66;                           // the longest tube: D4
~chimeEQ = (lowCut: 220);                     // on the mixing desk (mix.scd): nothing beneath the longest tube

// Build the set of tubes for a tuning. Running it while the wind blows retunes the chime.
~hang = { |name = \slendro|
    var cents = ~chimeTunings[name], lengths, clapperDepth;
    if(cents.isNil) {
        "no chime tuning called %; try one of %".format(name, ~chimeTunings.keys.asArray.sort).warn;
    } {
        ~chimeTuning = name;
        // f1 = (beta_1 L)^2 / (2 pi L^2) * sqrt(E / rho) * r, solved for the length L.
        lengths = cents.collect { |c|
            var f = ~chimeLow * (2 ** (c / 1200));
            (roots[0].squared * barSpeed * gyration / (2pi * f)).sqrt
        };
        clapperDepth = 0.55 * lengths.minItem;   // the clapper hangs past half the shortest tube
        ~tubes = cents.collect { |c, i|
            var f = ~chimeLow * (2 ** (c / 1200)), ring = 9 * (293.66 / f).sqrt;
            (
                freq: f, cents: c, length: lengths[i],
                u: clapperDepth / lengths[i],                  // where the clapper meets it
                split: rrand(0.0003, 0.0012),                  // how far out of round it is
                t60: modeRatios.collect { |q| ring * (q ** -0.8) },
                // Its place around the ring, seen from in front. Turned a little (a quarter of a
                // step), so no tube hides behind another: six different places from left to right.
                pan: ((2pi * i / cents.size) + (pi / (2 * cents.size))).sin * 0.7
            )
        };
        "wind chime, tuning %:".format(name).postln;
        ~tubes.do { |t, i|
            "  tube %: % Hz, % cents, % cm long, hung % cm from its top, struck % of the way down"
            .format(i + 1, t[\freq].round(0.01), t[\cents].round(1), (t[\length] * 100).round(0.1),
                (t[\length] * 22.4).round(0.1), (t[\u] * 100).round(1).asString ++ "%")
            .postln;
        };
    };
};

// Strike tube i with a velocity from 0 to 1, after a delay in seconds.
~strike = { |i, vel = 0.5, delay = 0|
    var t = ~tubes[i];
    var u = (t[\u] + rrand(-0.03, 0.03)).clip(0.05, 0.95);   // the clapper never lands twice the same
    var tc = vel.linexp(0, 1, 0.0015, 0.0003);              // harder: a shorter contact
    var amps = modeRatios.collect { |q, n| (shape.(n, u).abs / 2) * pulse.(t[\freq] * q, tc) };
    ~chimeSound.([out: ~chimeBus.index, freq: t[\freq], amp: 0.07 * vel, pan: t[\pan],
        split: t[\split], click: 0.12 * vel, amps: amps, t60: t[\t60]] ++ ~mixArgs.(~chimeEQ), delay);
};
~chimeSound = { |args, delay| s.makeBundle(s.latency + delay, { Synth(\chimeTube, args) }) };

// Set the wind blowing: \calm, \breeze, \gusty, \storm, or a number from 0 to 1.
~wind = { |strength = \breeze|
    ~windTarget = (calm: 0.15, breeze: 0.4, gusty: 0.65, storm: 0.9)[strength] ? strength;
    if(~windTarget.isNumber.not) {
        "~wind takes \\calm, \\breeze, \\gusty, \\storm or a number 0..1".warn; ~windTarget = 0;
    };
    ~windRoutine ?? { ~windRoutine = ~blow.().play };
};
~calm = { ~windTarget = 0 };                     // the wind dies down; the tubes ring out
~stopWind = { ~windRoutine !? { ~windRoutine.stop }; ~windRoutine = nil };

// The wind, as a Routine: every 50 ms the speed moves toward the target with some noise, a
// gust now and then, the clapper swings, and it may strike the tube it is nearest.
~blow = {
    Routine {
        var dt = 0.05, speed = 0, gust = 0, swing = 0, angle = 0, maxRate = 8, n, i, w;
        "wind: %".format(~windTarget).postln;
        loop {
            speed = (speed + (1.5 * (~windTarget - speed) * dt) + (0.3 * dt.sqrt * gauss(0.0, 1.0))).clip(0, 1);
            if((0.08 * dt * ~windTarget).coin) { gust = rrand(0.25, 0.5) };   // a gust arrives
            gust = gust * (1 - (0.5 * dt));                                    // and fades
            w = (speed + gust).clip(0, 1.2);
            // The clapper swings about the ring, wider in stronger wind.
            swing = (swing * 0.92) + (gauss(0.0, 1.0) * w * 0.6 * dt.sqrt);
            angle = angle + swing;
            if((maxRate * w.squared * dt).coin) {
                n = ~tubes.size;
                i = ((angle / 2pi * n).round.asInteger) % n;
                ~strike.(i, (w * rrand(0.5, 1.0)).clip(0.05, 1), rrand(0, dt));
            };
            dt.wait;
        };
    };
};

s.waitForBoot {
    SynthDef(\chimeTube, { |out = 0, freq = 440, amp = 0.05, pan = 0, split = 0.001, click = 0.05|
        var amps = NamedControl.kr(\amps, 0 ! 6);
        var t60 = NamedControl.kr(\t60, 1 ! 6);
        var sig = Mix.fill(6, { |n|
            var f = freq * modeRatios[n];
            // Exponential decay: down 60 dB after t60 seconds. Mode 0 rings longest; it ends the synth.
            var env = EnvGen.ar(Env([0.0001, 1, 0.001], [0.0005, t60[n]], \exp),
                doneAction: if(n == 0, Done.freeSelf, Done.none));
            var below = (f * (1 + split)) < (SampleRate.ir * 0.45);   // mute what would alias
            (SinOsc.ar(f * (1 - split), Rand(0, 2pi)) + SinOsc.ar(f * (1 + split), Rand(0, 2pi)))
                * 0.5 * amps[n] * env * below
        });
        // The contact itself: a few milliseconds of bright noise, louder for harder strikes.
        var hit = HPF.ar(WhiteNoise.ar, 3000) * EnvGen.ar(Env.perc(0.0002, 0.004)) * click;
        Out.ar(out, Pan2.ar(~mixEQ.(sig + hit) * amp, pan));
    }).add;

    // A little air around the chime: a small, damped room, mostly dry. It hears only what is above
    // lowCut; dry and wet are mixed as FreeVerb2 would (it is linear in mix).
    SynthDef(\chimeVerb, { |in = 0, out = 0, mix = 0.18, room = 0.7, damp = 0.5, lowCut = 250|
        var sig = In.ar(in, 2);
        var wet = FreeVerb2.ar(*HPF.ar(sig, lowCut) ++ [1, room, damp]);
        Out.ar(out, (sig * (1 - mix)) + (wet * mix));
    }).add;

    s.sync;

    // Running this block again replaces the old reverb, bus and hooks.
    ~chimeVerb !? { ~chimeVerb.free };
    ~chimeBus !? { ~chimeBus.free };
    ~chimeTree !? { ServerTree.remove(~chimeTree) };
    ~chimeCmd !? { CmdPeriod.remove(~chimeCmd) };
    ~chimeBus = Bus.audio(s, 2);
    ~chimeTree = { ~chimeVerb = Synth.tail(nil, \chimeVerb, [in: ~chimeBus, out: 0]) };
    ~chimeTree.value;
    ServerTree.add(~chimeTree);               // Cmd-. frees every node; this brings the reverb back
    ~chimeCmd = { ~windRoutine = nil };        // Cmd-. stops the wind; let ~wind start it again
    CmdPeriod.add(~chimeCmd);

    ~hang.(~chimeTuning ? \slendro);
    "wind-chime ready".postln;
};
)

// ---- Try it: one line at a time ------------------------------------------------------

~wind.(\breeze);                        // a steady breeze
~wind.(\calm);                          // now and then a single tube
~wind.(\gusty);                         // gusts that set the whole ring going
~wind.(\storm);                         // everything at once
~calm.();                               // the wind dies down; the tubes ring out
~stopWind.();                           // stop the wind at once

~hang.(\harmonic);                      // retune while it plays: harmonics 8-14 of D
~hang.(\slendro);                       // five equal steps to the octave (the default)
~hang.(\pelog);
~hang.(\rast);
~hang.(\pentatonic);                    // back to the just pentatonic

~strike.(0, 0.3);                       // one tube by hand: soft (mellow)
~strike.(0, 1.0);                       // the same tube, hard (brighter)

~chimeVerb.set(\mix, 0.35, \room, 0.9); // more space around it
~chimeVerb.set(\mix, 0.18, \room, 0.7); // back to the default
