// Bells built from a tuned bell's partials (1, 2, 2.4, 3, 4... times the hum): a SuperCollider port of
// demos/demo_bells.c.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return.
//      It boots the server if needed. The Post window should end with "bells ready".
//   2. Run the lines in the "Try it" section one at a time: put the cursor on a line and
//      press Shift-Return (runs one line) or Cmd-Return (runs the ( ... ) block it is in).
//      ~renderBells.() writes the demo to ~/Desktop/bells.wav instead, faster than real time.
//   Cmd-. (Cmd-period) stops all sound; the reverb comes back on its own afterwards.
//
// The partials and colours match the C engine (src/partials.c, include/dmv/band.h).
// Colour is a slope in dB per octave across the partials: 0 white, -3.01 pink, -6.02 brown.
// Partials at or above 0.45 x the sample rate are muted, as in the C engine (DMV-026:
// partials below Nyquist only, so nothing aliases).
//
// Reverb: every strike sends part of its sound (verbSend) to one shared stereo FreeVerb2.
// The dry strike stays clean; the room is one synth, ~reverb, that you can change live.
//
// History
//   2026-11-04 00:32  Created (bells, presets, the C demo's timeline).
//   2026-11-04        Reverb send + shared reverb; partials above Nyquist muted.
//                     Block boots the server. The bar melody is in bells-melody.scd.
//   2026-11-04        Mix pass (Greg: "Do a mix pass on all our pieces..."): each bell size has its
//                     place in stereo (all had been in the middle), a high-pass under each hum
//                     (mix.scd), and the reverb fed only above 200 Hz.
//   2026-11-28        An offline render, ~renderBells (Greg: "Add offline renders before posting").
//                     The SynthDefs are now made before the server boots; live play is unchanged.
//                     The demo is now a list of timed strikes (~demoEvents) that live play and the
//                     render share.
//   2026-11-28        The first line no longer says "exact inharmonic partials": only the tierce (2.4) is off the
//                     harmonic series.

(
// The mixing desk's equaliser (mix.scd), beside this file.
var mixFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "mix.scd" }.detect { |path| File.exists(path) };
var bellRatios = [0.5, 1.0, 1.2, 1.5, 2.0, 2.5, 3.0, 4.0] / 0.5;   // hum, prime, tierce, quint, ...
var barRoots = [4.730041, 7.853205, 10.995608, 14.137165, 17.278760, 20.420352];
var barRatios = (barRoots / barRoots[0]).squared;                    // free-free beam

if(mixFile.isNil) { "mix.scd not found beside bells.scd".error } { mixFile.load };

// Presets: freq is the hum, ring is how long the strike takes to die away (seconds),
// verbSend is how much of the strike goes to the reverb (0 dry, 1 as loud as the dry).
// pan: each size has its own place, low bells left, high right. lowCut: on the mixing desk
// (mix.scd), a high-pass just under each bell's hum, so nothing rumbles beneath it.
~bells = (
    large:  (instrument: \bell, freq: 110, ring: 5.8,  color: -6.0206, warble: 1, verbSend: 0.45, pan: -0.35, lowCut: 70),
    medium: (instrument: \bell, freq: 220, ring: 2.85, color: -3.0103, warble: 1, verbSend: 0.4,  pan: -0.1,  lowCut: 110),
    small:  (instrument: \bell, freq: 440, ring: 1.45, color: -3.0103, warble: 0, verbSend: 0.35, pan: 0.2,   lowCut: 300),
    bright: (instrument: \bell, freq: 440, ring: 1.45, color: 0,       warble: 0, verbSend: 0.35, pan: 0.35,  lowCut: 300),
    glock:  (instrument: \bar,  freq: 880, ring: 1.45, color: -3.0103, warble: 0, verbSend: 0.3,  pan: 0.5,   lowCut: 600)
);

// What every strike starts from. A strike is played as an Event, and an Event that names no amp
// plays at its own default level, amp 0.1 (db -20), not the SynthDef's 0.2. Live strikes have
// always been at 0.1; saying so here lets the render send the same.
~bellDefaults = (amp: 0.1);

// Strike a preset, optionally overriding any of its settings: ~ring.(\large, (freq: 98)).
~ring = { |name, changes|
    var preset = ~bells[name];
    if(preset.isNil) {
        "no bell called %; try one of %".format(name, ~bells.keys.asArray.sort).warn;
    } {
        (~bellDefaults ++ preset ++ (verbBus: ~reverbBus.index) ++ (changes ? ())).play;
    };
};

// The C demo's timeline, minus its 12-cent shimmer and stretch-knob sections, worked out as a
// list in time: strikes (time: seconds from the start, bell: a preset's name, changes: what it
// overrides) and lines for the Post window (time, post). ~demo plays it; ~renderBells writes it
// to a file.
~demoEvents = {
    var t = 0, events = [];
    var say = { |text| events = events.add((time: t, post: text)) };
    // Strike a bell, then wait before the next.
    var strike = { |name, changes, wait| events = events.add((time: t, bell: name, changes: changes)); t = t + wait };
    say.("large church bell, hum A2");
    strike.(\large, nil, 6);
    say.("medium church bell, hum A3");
    2.do { strike.(\medium, nil, 3) };
    say.("small church bell, hum A4");
    4.do { strike.(\small, nil, 1.45) }; t = t + 0.2;
    say.("small bell, bright");
    4.do { strike.(\bright, nil, 1.45) }; t = t + 0.2;
    say.("a peal of four sizes");
    [329.63, 277.18, 220.0, 164.81].do { |hum|
        strike.(\medium, (freq: hum, ring: 2.2, pan: hum.explin(164.81, 329.63, -0.35, 0.35)), 1.2);   // a peal walking right to left
    };
    t = t + 2.4;
    say.("struck bars (glockenspiel), A5");
    4.do { strike.(\glock, nil, 1.45) };
    events
};

// Play the demo in time, waiting between the strikes.
~demo = {
    Routine {
        var last = 0;
        ~demoEvents.().do { |e|
            if(e[\time] > last) { (e[\time] - last).wait; last = e[\time] };
            e[\post] !? { |text| text.postln };
            e[\bell] !? { |name| ~ring.(name, e[\changes]) };
        };
    }.play;
};

// The melody on the struck bars lives in synths/bells-melody.scd (bars -> chorus -> reverb).

// ~renderBells.() writes the demo to ~/Desktop/bells.wav, faster than real time, with nothing
// sounding: the same strikes and the same room as ~demo.(). ~renderBells.("~/mine.wav") names the
// file itself. done, a function, is called with scsynth's exit status when the render has finished,
// as with the engine's ~render. The file ends once the last strike and the room's tail have died away.
~renderBells = { |path, done|
    var verbBus = 2;                          // the first private bus in a render with 2 outputs and no inputs
    var node = 2000, strikes = [], end = 0, score, options;
    path = path ? "~/Desktop/bells.wav";
    ~demoEvents.().do { |e|
        e[\bell] !? { |name|
            // What ~ring plays, as one s_new: the preset's instrument is the SynthDef, the rest its settings.
            var bell = ~bellDefaults ++ ~bells[name] ++ (out: 0, verbBus: verbBus) ++ (e[\changes] ? ());
            var instrument = bell.removeAt(\instrument);
            strikes = strikes.add([e[\time], [\s_new, instrument, node, 0, 0] ++ bell.asPairs]);
            end = end.max(e[\time] + bell[\ring]);
            node = node + 1;
        };
    };
    end = end + 4;                            // the room's tail
    score = ~bellDefs.collect { |def| [0, [\d_recv, def.asBytes]] }
        ++ [[0, [\s_new, \bellVerb, 1000, 1, 0, \in, verbBus, \out, 0]]]     // after every strike
        ++ strikes.sort { |p, q| p[0] < q[0] }
        ++ [[end - 0.01, [\g_freeAll, 0]], [end, [\c_set, 0, 0]]];           // nothing left running at the end
    options = ServerOptions.new.numInputBusChannels_(0).numOutputBusChannels_(2);
    "rendering the bells demo to %".format(path).postln;
    Score(score).recordNRT(PathName.tmp +/+ "score_%_%.osc".format(thisProcess.pid, UniqueID.next), path.standardizePath, nil, 44100, "WAV", "int24", options,
        duration: end + 0.1, action: { |exitCode|                // scsynth's exit status: 0 is a clean finish
            if(exitCode == 0) { "rendered %".format(path).postln }
                { "render FAILED: scsynth exited with % (139 is a crash); % may be incomplete".format(exitCode, path).error };
            done.value(exitCode) });
};

// The SynthDefs. They are made here, before the server boots, so ~renderBells can use them.
// One per partial family. SynthDef arguments must be numbers, so the size and timbre choices
// live in the ~bells presets above rather than as string arguments.
~bellDefs = [[\bell, bellRatios], [\bar, barRatios]].collect { |family|
    var name = family[0], ratios = family[1];
    SynthDef(name, { |out = 0, verbBus = 0, verbSend = 0, freq = 220, amp = 0.2, ring = 3,
                      color = -3.0103, warble = 0, pan = 0|
        var env, gains, sig;
        env = EnvGen.ar(Env.perc(0.002, ring, 1, -6), doneAction: Done.freeSelf);
        gains = ratios.collect { |r| r ** (color / 6.0206) };
        sig = Mix.fill(ratios.size, { |i|
            var f = freq * ratios[i];
            var below = f < (SampleRate.ir * 0.45);   // mute partials that would alias
            // Warble: a copy 1 Hz away, so each partial beats slowly like a real bell.
            (SinOsc.ar(f, 0, gains[i]) + SinOsc.ar(f + 1, 0, gains[i] * 0.35 * warble)) * below
        });
        sig = Pan2.ar(~mixEQ.(sig) / gains.sum * amp * env, pan);
        Out.ar(out, sig);
        Out.ar(verbBus, sig * verbSend);
    })
} ++ [
    // The shared room: reads the reverb bus, writes only the wet sound to the outputs. It hears
    // only what is above lowCut, so the big bells' hums do not cloud it.
    SynthDef(\bellVerb, { |out = 0, in = 0, room = 0.85, damp = 0.35, wet = 1, lowCut = 200|
        var sig = HPF.ar(In.ar(in, 2), lowCut);
        Out.ar(out, FreeVerb2.ar(sig[0], sig[1], 1, room, damp) * wet);
    })
];

s.waitForBoot {
    ~bellDefs.do(_.add);
    s.sync;

    // Running this block again replaces the old reverb, bus and Cmd-. hook.
    ~reverb !? { ~reverb.free };
    ~reverbBus !? { ~reverbBus.free };
    ~reverbTree !? { ServerTree.remove(~reverbTree) };
    ~reverbBus = Bus.audio(s, 2);
    // At the tail of the default group, so it runs after every strike (strikes go to the head).
    ~reverbTree = { ~reverb = Synth.tail(nil, \bellVerb, [in: ~reverbBus, out: 0]) };
    ~reverbTree.value;
    ServerTree.add(~reverbTree);              // Cmd-. frees every node; this brings it back

    "bells ready".postln;
};
)

// ---- Try it: one line at a time ------------------------------------------------------

~ring.(\large);
~ring.(\medium);
~ring.(\small);
~ring.(\bright);
~ring.(\glock);
~ring.(\large, (freq: 98, ring: 8));     // a bigger, lower bell
~ring.(\small, (freq: 440 * 2.pow(50/1200)));   // 50 cents sharp: microtonal
~demo.();
~renderBells.();                         // the demo to ~/Desktop/bells.wav, faster than real time

// The room, live:
~reverb.set(\room, 0.95, \damp, 0.2);    // bigger and brighter
~reverb.set(\room, 0.6, \damp, 0.6);     // smaller and darker
~reverb.set(\wet, 0);                    // dry only
~reverb.set(\wet, 1);                    // back on
~ring.(\large, (verbSend: 0.9));         // this strike sounds farther away
