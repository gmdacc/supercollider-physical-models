// The Unplanned Upgrade: the film's original score, rendered offline by SuperCollider.
//
// Run it from a terminal. Nothing plays and no sound card is used:
//
//     sclang score.scd
//
// (On macOS sclang is /Applications/SuperCollider.app/Contents/MacOS/sclang.) It prints RENDERING,
// writes audio/the-unplanned-upgrade-eight-channel.wav beside this file, prints DONE and exits.
// Exit status: 0 when scsynth finished cleanly; 1 when it failed (it prints SCSYNTH_EXIT n), when the
// render ran past SC_RENDER_TIMEOUT seconds (900 unless you set that environment variable), or when
// the script stopped on an error (it prints ERROR). If sclang prints only its Welcome banner, the
// file did not parse: press Ctrl-C and look for the syntax error.
// python3 ../music_mix.py the-unplanned-upgrade then makes the stereo MP3 (see ../README.md).
// In the IDE you can run the ( ... ) block as well: it renders and posts DONE, and the
// interpreter keeps running (there is no watchdog in the IDE).
//
// Eight output channels, four stereo buses:
//   1-2 atmosphere (ugBed), 3-4 music (ugBell, ugPluck),
//   5-6 physical effects (ugServo, ugSoftNoise), 7-8 system tones (ugTone).
// Timing is free time in seconds, against the film's 24 frames-per-second picture:
// 1474 frames, 61.42 s. The scene changes are 121-frame shots starting at frame 337.
// Every noise source is seeded (RandSeed with a \seed argument), so a render is repeatable.
// The paired modal bells (ugBell) follow the wind chime in ../../synths/wind-chime.scd (MIT), as it was
// at revision 97af16d of https://github.com/gmdacc/supercollider-synths (see ../README.md and
// ../source-license.txt): the free bar's modes 1, 2.756, 5.404 and 8.933, each a pair of sines a hair apart.
//
// History
//   2026-11-25  Written for the film.
//   2026-11-28  For the student repository (Claude, for Greg): paths relative to this file, the
//               default scsynth, output in audio/ (made if missing), the score file named with the
//               process id, sclang's exit status taken from scsynth's, a watchdog. The music is unchanged.
//   2026-11-28  After a review: errors no longer leave sclang silent until the watchdog. The work runs
//               inside a try, and so does the render's action, which runs after the try has returned;
//               an error prints ERROR and exits 1 at once. Only the first exit status counts, because
//               sclang's exit does not stop the code after it. The watchdog is scheduled on SystemClock
//               before anything else runs. scsynth runs under a one-line shell on macOS and Linux, so a
//               crash reads as 139 instead of 0 (wrapped once, since Score.program lasts the whole
//               session in the IDE). RENDERING is printed first, so a file that did not parse (which
//               prints nothing) can be told from a render at work. The music is unchanged.
//   2026-11-28  An empty or non-numeric SC_RENDER_TIMEOUT now means the default, not a timeout of 0 s.
//   2026-11-28  The watchdog also stops the scsynth this script started (pkill on its score file, which
//               carries our process id): sclang exiting leaves its child running.
//   2026-11-28  A comment on the plucks' seeds: sclang evaluates binary operators left to right.
//   2026-11-28  The bell's credit names the upstream revision and source-license.txt, as atmospheres.scd's does.
(
var here = thisProcess.nowExecutingPath, root;
var duration = 1474 / 24, clip = 121 / 24;
var defs, events = List.new, options, add, noteID = 1000, scale, starts;
var name = "the-unplanned-upgrade", oscPath, wavPath, finish, ide, exiting = false;
var timeout = (if(("SC_RENDER_TIMEOUT".getenv ? "").asFloat > 0) { "SC_RENDER_TIMEOUT".getenv.asFloat } { 900 });

// sclang tells a render's action only scsynth's exit status, and a process killed by a signal has none:
// a crash would read as 0. So on macOS and Linux scsynth runs under a one-line shell that turns death
// by signal n into status 128 + n (a segfault reads 139). See ../../docs/os-lens.md, section 5.
// Score.program lasts for the whole session, so a second run in the IDE does not wrap it again.
if(thisProcess.platform.name != \windows) {
    var program = Score.program;
    if(program.beginsWith("/bin/sh ").not) {
        if(program.beginsWith("exec ")) { program = program.drop(5) };
        Score.program = "/bin/sh -c '\"$0\" \"$@\"; exit $?' " ++ program;
    };
};

// The one way out. sclang's exit does not stop the code that called it, so a later exit could
// overwrite the status; only the first call counts. From a terminal it exits sclang with that
// status; in the IDE it only posts the message.
ide = (\ScIDE.asClass !? { |c| c.connected }) ? false;
finish = { |status, message|
    if(exiting.not) { exiting = true; message.postln; if(ide.not) { status.exit } };
};
// The watchdog starts first, so nothing can leave sclang waiting forever.
// When the watchdog fires it also stops the scsynth this script started, which sclang would otherwise leave
// running: scsynth's command line names our score file, and every score file name ends _<our pid>_<n>.osc.
// (Windows has no pkill: end a leftover scsynth in Task Manager.)
if(ide.not) { SystemClock.sched(timeout, { if(thisProcess.platform.name != \windows) { ("pkill -f " ++ ("_" ++ thisProcess.pid ++ "_[0-9]+[.]osc").shellQuote).systemCmd }; finish.(1, "TIMEOUT after % s".format(timeout)); nil }) };

// An error anywhere below exits 1 at once instead of waiting for the watchdog.
try {
if(here.isNil) { Error("save score.scd and run it from a terminal: sclang score.scd").throw };
root = here.dirname;
"RENDERING % (% s) in %".format(name, duration.round(0.01), root +/+ "audio").postln;
File.mkdir(root +/+ "audio");
// The score file gets the process id, so two renders running at once never share one.
oscPath = root +/+ "audio" +/+ "%_%_%.osc".format(name, thisProcess.pid, UniqueID.next);
wavPath = root +/+ "audio" +/+ (name ++ "-eight-channel.wav");
TempoClock.default.tempo = 1;
options = ServerOptions.new.numOutputBusChannels_(8).numInputBusChannels_(0).memSize_(65536);
defs = [
    SynthDef(\ugBed, { |out = 0, dur = 9, freq = 43.65, amp = 0.1, rain = 1|
        var env, sig;
        RandSeed.ir(1, \seed.ir(1101));
        env = EnvGen.kr(Env([0, 1, 1, 0], [0.35, dur - 1.15, 0.8]), doneAction: 2);
        sig = SinOsc.ar([freq, freq * 1.003], 0, 0.35);
        sig = sig + BPF.ar(PinkNoise.ar(0.4 ! 2), [180, 230], 0.3);
        sig = sig + (HPF.ar(PinkNoise.ar(0.08 ! 2), 1300) * rain);
        Out.ar(out, LeakDC.ar(sig) * env * amp);
    }),
    SynthDef(\ugBell, { |out = 2, freq = 440, dur = 1.8, amp = 0.09, pan = 0|
        var sig, tail, ratios = [1, 2.756, 5.404, 8.933];
        sig = Mix.fill(4, { |i|
            var f = freq * ratios[i];
            var env = EnvGen.ar(Env.perc(0.002, dur / (i + 1), 1, -6));
            (SinOsc.ar(f * 0.9995) + SinOsc.ar(f * 1.0005)) * env / ((i + 1).squared * 2)
        });
        tail = EnvGen.kr(Env([1, 1, 0], [dur - 0.2, 0.2]), doneAction: 2);
        Out.ar(out, Pan2.ar(HPF.ar(sig, 120), pan) * amp * tail);
    }),
    SynthDef(\ugPluck, { |out = 2, freq = 146.83, dur = 1.2, amp = 0.2, pan = 0|
        var sig, env;
        RandSeed.ir(1, \seed.ir(2101));
        env = EnvGen.kr(Env([0, 1, 0], [0.002, dur - 0.002], -5), doneAction: 2);
        sig = Pluck.ar(WhiteNoise.ar(0.5), Impulse.kr(0), 0.04, freq.reciprocal, dur, 0.45);
        Out.ar(out, Pan2.ar(LPF.ar(sig, 3000), pan) * amp * env);
    }),
    SynthDef(\ugServo, { |out = 4, freq = 240, dur = 0.4, amp = 0.1, pan = 0|
        var env, sig;
        RandSeed.ir(1, \seed.ir(3101));
        env = EnvGen.kr(Env.perc(0.02, dur - 0.02, 1, -3), doneAction: 2);
        sig = SinOsc.ar(XLine.kr(freq, freq * 0.65, dur), SinOsc.ar(35, 0, 0.4), 0.4);
        sig = sig + BPF.ar(WhiteNoise.ar(0.3), freq * 4, 0.4);
        Out.ar(out, Pan2.ar(sig, pan) * amp * env);
    }),
    SynthDef(\ugSoftNoise, { |out = 4, dur = 0.3, amp = 0.1, cutoff = 2200, pan = 0|
        var env, sig;
        RandSeed.ir(1, \seed.ir(4101));
        env = EnvGen.kr(Env.perc(0.02, dur - 0.02, 1, -4), doneAction: 2);
        sig = LPF.ar(HPF.ar(WhiteNoise.ar, 350), cutoff);
        Out.ar(out, Pan2.ar(sig, pan) * amp * env);
    }),
    SynthDef(\ugTone, { |out = 6, freq = 660, end = 660, dur = 0.3, amp = 0.06, pan = 0|
        var env, sig;
        env = EnvGen.kr(Env([0, 1, 1, 0], [0.015, dur - 0.075, 0.06]), doneAction: 2);
        sig = SinOsc.ar(XLine.kr(freq, end, dur)) + SinOsc.ar(freq * 2, 0, 0.08);
        Out.ar(out, Pan2.ar(sig, pan) * amp * env);
    })
];
defs.do { |def| events.add([0.0, [\d_recv, def.asBytes]]) };
add = { |time, name, args|
    noteID = noteID + 1;
    events.add([time.max(0.01), [\s_new, name, noteID, 0, 0] ++ args]);
};
// The original city premise, then a softer domestic hum; unease returns in the final beat.
add.(0.01, \ugBed, [\dur, 8.99, \freq, 43.65, \amp, 0.1, \rain, 1]);
add.(9, \ugBed, [\dur, 45.375, \freq, 130.81, \amp, 0.012, \rain, 0]);
add.(54.375, \ugBed, [\dur, duration - 54.375, \freq, 46.25, \amp, 0.06, \rain, 0]);
scale = [0, 240, 480, 720, 960].collect { |c| 293.66 * (2 ** (c / 1200)) };
// Slendro-like music-box notes: slightly strange, never a horror sting.
[0, 0.3, 0.6, 1.2].do { |dt, i| add.(9 + dt, \ugBell, [\freq, scale[[0, 2, 3, 4][i]], \amp, 0.08, \pan, (i - 1.5) * 0.2]) };
starts = Array.fill(9, { |i| (337 + (121 * i)) / 24 });
starts.copyRange(0, 6).do { |start, scene|
    [0.15, 0.9, 1.65, 2.4, 3.15, 4.05].do { |dt, n|
        var degree = [0, 2, 3, 1, 4, 2][(n + scene) % 6];
        add.(start + dt, \ugBell, [\freq, scale[degree] * if(n.odd, 1, 0.5), \amp, 0.05, \dur, 1.05, \pan, (n % 3 - 1) * 0.35]);
    };
    // The seed is 5100 + scene * 10 + n, read left to right: SuperCollider's binary operators have no precedence,
    // so this is ((5100 + scene) * 10) + n, from 51000 up. Each pluck still gets its own seed, as intended.
    [0.15, 1.65, 3.15].do { |dt, n| add.(start + dt, \ugPluck, [\freq, 73.415 * [1, 1.5, 1.25][n], \dur, 0.7, \amp, 0.2, \seed, 5100 + scene * 10 + n]) };
};
// Quiet bedtime cadence and the too-cheerful final confirmation.
[0.2, 1.7, 3.3].do { |dt, i| add.(starts[7] + dt, \ugBell, [\freq, scale[[3, 2, 0][i]] * 0.5, \dur, 2, \amp, 0.045]) };
add.(starts[8] + 0.15, \ugBell, [\freq, 293.66, \dur, 2.6, \amp, 0.04]);
add.(59.5, \ugBell, [\freq, 293.66 * 1.03, \dur, 1.8, \amp, 0.045]);

// Physical comedy cues, placed in the breathing room around the film's dialogue (not included).
add.(15.2, \ugServo, [\freq, 380, \dur, 0.45, \pan, -0.4]);
add.(17.5, \ugServo, [\freq, 270, \dur, 0.3, \pan, 0.3]);
[20.4, 21.2, 22.0].do { |t, i| add.(t, \ugSoftNoise, [\dur, 0.12, \cutoff, 800, \amp, 0.06, \seed, 6200 + i]) };
[29.8, 30.5, 31.2, 31.9, 32.6].do { |t, i| add.(t, \ugServo, [\freq, 200 + (i % 2 * 80), \dur, 0.25, \pan, if(i.even, -0.45, 0.45)]) };
add.(35.8, \ugSoftNoise, [\dur, 0.35, \amp, 0.12, \cutoff, 4500]);
add.(42.166667, \ugSoftNoise, [\dur, 0.12, \amp, 0.09, \cutoff, 7000]);
add.(46.5, \ugSoftNoise, [\dur, 0.7, \amp, 0.035, \cutoff, 1600, \pan, -0.2]);

// Electronic notifications: tiny, polite, disturbingly helpful.
[[10.0,660,880],[10.25,880,1100],[24.45,450,380],[24.85,450,380],
 [36.1,880,220],[36.65,440,660],[36.9,660,880],[50.2,660,180],
 [55.0,440,660],[55.25,660,880],[58.9,880,880]].do { |x|
    add.(x[0], \ugTone, [\freq, x[1], \end, x[2], \dur, if(x[0] == 50.2, 0.7, 0.22), \amp, 0.05]);
};
events.add([duration, [\c_set, 0, 0]]);
Score(events.asArray.sort { |a,b| a[0] < b[0] }).recordNRT(
    oscFilePath: oscPath, outputFilePath: wavPath,
    sampleRate: 48000, headerFormat: "WAV", sampleFormat: "float", options: options,
    duration: duration, action: { |exitCode|
        // exitCode is scsynth's exit status: 0 when it finished cleanly. This action runs after the
        // try around the script has returned, so it has a try of its own.
        try {
            if(exitCode == 0) { finish.(0, "DONE % -> %".format(name, wavPath)) } {
                finish.(1, "SCSYNTH_EXIT % : % failed (139 is a segmentation fault)".format(exitCode, name))
            }
        } { |error| error.reportError; finish.(1, "ERROR % stopped: %".format(name, error.errorString)) };
    }
);
} { |error|
    error.reportError;
    finish.(1, "ERROR % stopped: %".format(name, error.errorString));
};
)
