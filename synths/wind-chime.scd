// Wind chime: aluminium tubes hung in a ring, struck by a clapper that the wind swings about.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return.
//      It boots the server if needed and posts the set: each tube's pitch, its length, and
//      where to hang it. The Post window should end with "wind-chime ready".
//   2. Run ~wind.(\breeze); in the "Try it" section. ~calm.() lets the wind die down.
//      ~renderWind.() writes 40 seconds of breeze to ~/Desktop/wind-chime.wav instead, faster
//      than real time.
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
//     Uhlenbeck process). It strikes more often and harder as it rises (rate ~ (speed + gust)^2), and
//     it swings the clapper around the ring, so neighbouring tubes tend to sound in turn.
//   Assumed, not modelled or measured: how fast the modes die (within a tube, decay time
//   ~ frequency^-0.8; the fundamental rings ~9 s at D4 and ~ frequency^-0.5 from tube to
//   tube), the click of the contact, and the size of the split.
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
//   2026-11-28  An offline render, ~renderWind (Greg: "Add offline renders before posting"). The
//               SynthDefs are now made before the server boots; live play is unchanged. The tubes,
//               each strike's physics and each step of the wind are now functions (~tubeSet,
//               ~strikeArgs, ~windStep) that live play and the render share.
//   2026-11-28  The Try-it comment on ~hang.(\pentatonic) no longer says "back to": slendro is the default.
//   2026-11-28  The header's strike rate includes the gust, as ~windStep computes it.
//   2026-11-29  Comments checked line by line against the code; 3 corrected (the decay law, what ~calm
//               leaves, the harmonic set). The sound is unchanged.

(
// The mixing desk's equaliser (mix.scd), beside this file.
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
    harmonic:   [8, 9, 10, 11, 12, 14].collect { |h| (h / 8).ratiomidi * 100 },   // harmonics 8-12 and 14 of D
    slendro:    [0, 240, 480, 720, 960, 1200],                                    // five equal steps (the default)
    pelog:      [0, 120, 270, 540, 670, 950],                                     // one pelog, roughly
    edo12:      [0, 200, 400, 700, 900, 1200],                                    // the piano's pentatonic
    rast:       [0, 200, 350, 500, 700, 1050]                                     // neutral third and seventh
);
~chimeLow = 293.66;                           // the longest tube: D4
~chimeEQ = (lowCut: 220);                     // on the mixing desk (mix.scd): nothing beneath the longest tube

// The set of tubes for a tuning, worked out from the physics: each tube's pitch, its length, where
// the clapper meets it, how far out of round it is (a random amount), how long each mode rings, and
// its place in the stereo field. nil if there is no tuning of that name.
~tubeSet = { |name|
    var cents = ~chimeTunings[name], lengths, clapperDepth;
    cents !? {
        // f1 = (beta_1 L)^2 / (2 pi L^2) * sqrt(E / rho) * r, solved for the length L.
        lengths = cents.collect { |c|
            var f = ~chimeLow * (2 ** (c / 1200));
            (roots[0].squared * barSpeed * gyration / (2pi * f)).sqrt
        };
        clapperDepth = 0.55 * lengths.minItem;   // the clapper hangs past half the shortest tube
        cents.collect { |c, i|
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
        }
    }
};

// Hang the set of tubes for a tuning. Running it while the wind blows retunes the chime.
~hang = { |name = \slendro|
    var tubes = ~tubeSet.(name);
    if(tubes.isNil) {
        "no chime tuning called %; try one of %".format(name, ~chimeTunings.keys.asArray.sort).warn;
    } {
        ~chimeTuning = name;
        ~tubes = tubes;
        "wind chime, tuning %:".format(name).postln;
        ~tubes.do { |t, i|
            "  tube %: % Hz, % cents, % cm long, hung % cm from its top, struck % of the way down"
            .format(i + 1, t[\freq].round(0.01), t[\cents].round(1), (t[\length] * 100).round(0.1),
                (t[\length] * 22.4).round(0.1), (t[\u] * 100).round(1).asString ++ "%")
            .postln;
        };
    };
};

// One strike's arguments for \chimeTube: a tube (one from ~tubeSet) struck with a velocity from
// 0 to 1, into bus out.
~strikeArgs = { |tube, vel, out|
    var u = (tube[\u] + rrand(-0.03, 0.03)).clip(0.05, 0.95);   // the clapper never lands twice the same
    var tc = vel.linexp(0, 1, 0.0015, 0.0003);                 // harder: a shorter contact
    var amps = modeRatios.collect { |q, n| (shape.(n, u).abs / 2) * pulse.(tube[\freq] * q, tc) };
    [out: out, freq: tube[\freq], amp: 0.07 * vel, pan: tube[\pan],
        split: tube[\split], click: 0.12 * vel, amps: amps, t60: tube[\t60]] ++ ~mixArgs.(~chimeEQ)
};

// Strike tube i with a velocity from 0 to 1, after a delay in seconds.
~strike = { |i, vel = 0.5, delay = 0|
    ~chimeSound.(~strikeArgs.(~tubes[i], vel, ~chimeBus.index), delay);
};
~chimeSound = { |args, delay| s.makeBundle(s.latency + delay, { Synth(\chimeTube, args) }) };

// How hard each wind blows, from 0 to 1.
~windStrengths = (calm: 0.15, breeze: 0.4, gusty: 0.65, storm: 0.9);

// Set the wind blowing: \calm, \breeze, \gusty, \storm, or a number from 0 to 1.
~wind = { |strength = \breeze|
    ~windTarget = ~windStrengths[strength] ? strength;
    if(~windTarget.isNumber.not) {
        "~wind takes \\calm, \\breeze, \\gusty, \\storm or a number 0..1".warn; ~windTarget = 0;
    };
    ~windRoutine ?? { ~windRoutine = ~blow.().play };
};
~calm = { ~windTarget = 0 };                     // the wind dies down; stray puffs still strike now and then
~stopWind = { ~windRoutine !? { ~windRoutine.stop }; ~windRoutine = nil };

// The wind at rest: its speed, a gust on top of it, and the clapper's swing and its angle around the ring.
~stillAir = { (speed: 0, gust: 0, swing: 0, angle: 0) };

// One step of the wind, dt seconds long, blowing toward target (0 to 1), on a ring of count tubes.
// The speed moves toward the target with some noise, a gust comes now and then, the clapper
// swings, and it may strike the tube it is nearest. It changes air, and returns the strike,
// (tube: its number, vel: 0 to 1, delay: seconds into the step), or nil if there is none.
~windStep = { |air, target, count, dt = 0.05|
    var maxRate = 8, w, tube, vel;
    air[\speed] = (air[\speed] + (1.5 * (target - air[\speed]) * dt) + (0.3 * dt.sqrt * gauss(0.0, 1.0))).clip(0, 1);
    if((0.08 * dt * target).coin) { air[\gust] = rrand(0.25, 0.5) };   // a gust arrives
    air[\gust] = air[\gust] * (1 - (0.5 * dt));                          // and fades
    w = (air[\speed] + air[\gust]).clip(0, 1.2);
    // The clapper swings about the ring, wider in stronger wind.
    air[\swing] = (air[\swing] * 0.92) + (gauss(0.0, 1.0) * w * 0.6 * dt.sqrt);
    air[\angle] = air[\angle] + air[\swing];
    if((maxRate * w.squared * dt).coin) {
        tube = ((air[\angle] / 2pi * count).round.asInteger) % count;
        vel = (w * rrand(0.5, 1.0)).clip(0.05, 1);
        (tube: tube, vel: vel, delay: rrand(0, dt))
    }
};

// The wind, as a Routine: every 50 ms it takes one step, and strikes a tube when the step says so.
~blow = {
    Routine {
        var dt = 0.05, air = ~stillAir.();
        "wind: %".format(~windTarget).postln;
        loop {
            ~windStep.(air, ~windTarget, ~tubes.size, dt) !? { |hit| ~strike.(hit[\tube], hit[\vel], hit[\delay]) };
            dt.wait;
        };
    };
};

// ~renderWind.() writes 40 seconds of breeze to ~/Desktop/wind-chime.wav, faster than real time,
// with nothing sounding, in the tuning the chime is hung in (~chimeTuning). ~renderWind.(nil, nil,
// \storm, 60) writes a minute of storm to ~/Desktop/wind-chime-storm.wav; a tuning other than
// slendro is added to the name too. ~renderWind.("~/mine.wav") names the file itself. done, a
// function, is called with scsynth's exit status when the render has finished, as with the engine's
// ~render.
// The render steps the same wind as ~wind, 50 ms at a time, in virtual time instead of waiting;
// after the given seconds the clapper stops and the tubes ring out. The wind is random, so the
// render starts its random numbers from a seed, ~windSeed: the same seed makes the same file, and
// another seed another wind. Each tube's mode phases and the noise of each contact are drawn in the
// synth, by the server's own random generator, so the render seeds that one too.
~windSeed = 2026;
~renderWind = { |path, done, mood = \breeze, seconds = 40|
    var target = ~windStrengths[mood] ? mood, tuning = ~chimeTuning ? \slendro;
    var bus = 2;                    // the first private bus in a render with 2 outputs and no inputs
    var dt = 0.05, node = 2000, strikes = [], end = 0, saved, tubes, air, score, options;
    // Seeds the server's random generator when it starts, then leaves.
    var seedDef = SynthDef(\chimeSeed, { |seed = 0| RandSeed.ir(1, seed); FreeSelf.kr(1) });
    if(target.isNumber.not) {
        "~renderWind takes \\calm, \\breeze, \\gusty, \\storm or a number 0..1".warn;
    } {
        path = path ? ("~/Desktop/wind-chime" ++ (if(mood == \breeze) { "" } { "-" ++ mood })
            ++ (if(tuning == \slendro) { "" } { "-" ++ tuning }) ++ ".wav");
        saved = thisThread.randData;                 // the caller's random numbers, put back below
        thisThread.randSeed = ~windSeed;
        tubes = ~tubeSet.(tuning);                   // a set of its own, so a live chime is left alone
        air = ~stillAir.();
        (seconds / dt).round.asInteger.do { |k|
            ~windStep.(air, target, tubes.size, dt) !? { |hit|
                var tube = tubes[hit[\tube]], at = (k * dt) + hit[\delay];
                // amps and t60 are arrays: asOSCArgArray sends them as OSC arrays, as Synth does.
                strikes = strikes.add([at, [\s_new, \chimeTube, node, 0, 0]
                    ++ ~strikeArgs.(tube, hit[\vel], bus).asOSCArgArray]);
                end = end.max(at + tube[\t60][0]);   // mode 0 rings longest; it ends the synth
                node = node + 1;
            };
        };
        thisThread.randData = saved;
        end = end.max(seconds) + 3;                  // the reverb's tail
        score = (~chimeDefs ++ [seedDef]).collect { |def| [0, [\d_recv, def.asBytes]] }
            ++ [[0, [\s_new, \chimeSeed, 999, 0, 0, \seed, ~windSeed]],        // first, before any tube
                [0, [\s_new, \chimeVerb, 1000, 1, 0, \in, bus, \out, 0]]]      // after the tubes
            ++ strikes.sort { |p, q| p[0] < q[0] }
            ++ [[end - 0.01, [\g_freeAll, 0]], [end, [\c_set, 0, 0]]];       // nothing left running at the end
        options = ServerOptions.new.numInputBusChannels_(0).numOutputBusChannels_(2);
        "rendering % s of wind (%) on the % chime to %".format(seconds, mood, tuning, path).postln;
        Score(score).recordNRT(PathName.tmp +/+ "score_%_%.osc".format(thisProcess.pid, UniqueID.next), path.standardizePath, nil, 44100, "WAV", "int24", options,
            duration: end + 0.1, action: { |exitCode|            // scsynth's exit status: 0 is a clean finish
                if(exitCode == 0) { "rendered %".format(path).postln }
                    { "render FAILED: scsynth exited with % (139 is a crash); % may be incomplete".format(exitCode, path).error };
                done.value(exitCode) });
    };
};

// The two SynthDefs. They are made here, before the server boots, so ~renderWind can use them.
~chimeDefs = [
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
    }),

    // A little air around the chime: a small, damped room, mostly dry. It hears only what is above
    // lowCut; dry and wet are mixed as FreeVerb2 would (it is linear in mix).
    SynthDef(\chimeVerb, { |in = 0, out = 0, mix = 0.18, room = 0.7, damp = 0.5, lowCut = 250|
        var sig = In.ar(in, 2);
        var wet = FreeVerb2.ar(*HPF.ar(sig, lowCut) ++ [1, room, damp]);
        Out.ar(out, (sig * (1 - mix)) + (wet * mix));
    })
];

s.waitForBoot {
    ~chimeDefs.do(_.add);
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
~calm.();                               // the wind dies down; stray puffs still strike now and then
~stopWind.();                           // stop the wind at once

~renderWind.();                         // 40 s of breeze to ~/Desktop/wind-chime.wav, faster than real time
~renderWind.(nil, nil, \storm, 60);     // a minute of storm, to ~/Desktop/wind-chime-storm.wav
~windSeed = 7; ~renderWind.();          // another wind; the same seed always makes the same file
~windSeed = 2026;                       // back to the default wind

~hang.(\harmonic);                      // retune while it plays: harmonics 8-12 and 14 of D
~hang.(\slendro);                       // five equal steps to the octave (the default)
~hang.(\pelog);
~hang.(\rast);
~hang.(\pentatonic);                    // the just pentatonic

~strike.(0, 0.3);                       // one tube by hand: soft (mellow)
~strike.(0, 1.0);                       // the same tube, hard (brighter)

~chimeVerb.set(\mix, 0.35, \room, 0.9); // more space around it
~chimeVerb.set(\mix, 0.18, \room, 0.7); // back to the default
