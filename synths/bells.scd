// Bells on exact inharmonic partials: a SuperCollider port of demos/demo_bells.c.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return.
//      It boots the server if needed. The Post window should end with "bells ready".
//   2. Run the lines in the "Try it" section one at a time: put the cursor on a line and
//      press Shift-Return (runs one line) or Cmd-Return (runs the ( ... ) block it is in).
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

(
// The mixing desk's equaliser (mix.scd), beside this file or in the repo's synths folder.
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

// Strike a preset, optionally overriding any of its settings: ~ring.(\large, (freq: 98)).
~ring = { |name, changes|
    var preset = ~bells[name];
    if(preset.isNil) {
        "no bell called %; try one of %".format(name, ~bells.keys.asArray.sort).warn;
    } {
        (preset ++ (verbBus: ~reverbBus.index) ++ (changes ? ())).play;
    };
};

// The C demo's timeline, minus its 12-cent shimmer and stretch-knob sections.
~demo = {
    Routine {
        "large church bell, hum A2".postln;
        ~ring.(\large); 6.wait;
        "medium church bell, hum A3".postln;
        2.do { ~ring.(\medium); 3.wait };
        "small church bell, hum A4".postln;
        4.do { ~ring.(\small); 1.45.wait }; 0.2.wait;
        "small bell, bright".postln;
        4.do { ~ring.(\bright); 1.45.wait }; 0.2.wait;
        "a peal of four sizes".postln;
        [329.63, 277.18, 220.0, 164.81].do { |hum|
            ~ring.(\medium, (freq: hum, ring: 2.2, pan: hum.explin(164.81, 329.63, -0.35, 0.35))); 1.2.wait;   // a peal walking right to left
        };
        2.4.wait;
        "struck bars (glockenspiel), A5".postln;
        4.do { ~ring.(\glock); 1.45.wait };
    }.play;
};

// The melody on the struck bars lives in synths/bells-melody.scd (bars -> chorus -> reverb).

s.waitForBoot {
    // One SynthDef per partial family. SynthDef arguments must be numbers, so the size and
    // timbre choices live in the ~bells presets above rather than as string arguments.
    [\bell, bellRatios, \bar, barRatios].pairsDo { |name, ratios|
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
        }).add;
    };

    // The shared room: reads the reverb bus, writes only the wet sound to the outputs. It hears
    // only what is above lowCut, so the big bells' hums do not cloud it.
    SynthDef(\bellVerb, { |out = 0, in = 0, room = 0.85, damp = 0.35, wet = 1, lowCut = 200|
        var sig = HPF.ar(In.ar(in, 2), lowCut);
        Out.ar(out, FreeVerb2.ar(sig[0], sig[1], 1, room, damp) * wet);
    }).add;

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

// The room, live:
~reverb.set(\room, 0.95, \damp, 0.2);    // bigger and brighter
~reverb.set(\room, 0.6, \damp, 0.6);     // smaller and darker
~reverb.set(\wet, 0);                    // dry only
~reverb.set(\wet, 1);                    // back on
~ring.(\large, (verbSend: 0.9));         // this strike sounds farther away
