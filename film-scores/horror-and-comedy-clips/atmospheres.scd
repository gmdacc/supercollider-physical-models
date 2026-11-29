// Horror and comedy clips: their original atmospheres, rendered offline by SuperCollider.
//
// Run it from a terminal. Nothing plays and no sound card is used:
//
//     sclang atmospheres.scd
//
// (On macOS sclang is /Applications/SuperCollider.app/Contents/MacOS/sclang.) It renders two scores
// one after the other, audio/horror-atmos-six-channel.wav (the three horror clips, 15.1 s) and
// audio/comedy-atmos-six-channel.wav (the comedy cut, 14.0 s), prints DONE and exits. It prints
// RENDERING first. Exit status: 0 when both renders finished cleanly; 1 when one failed (it prints
// SCSYNTH_EXIT n), when the script ran past SC_RENDER_TIMEOUT seconds (900 unless you set that
// environment variable), or when it stopped on an error (it prints ERROR). If sclang prints only its
// Welcome banner, the file did not parse: press Ctrl-C and look for the syntax error.
// python3 ../music_mix.py horror-clips (or comedy-clip) then makes a stereo MP3 (see ../README.md).
// In the IDE you can run the ( ... ) block as well: it renders and posts DONE, and the
// interpreter keeps running (there is no watchdog in the IDE).
//
// Six output channels, three stereo buses: 1-2 drone (p3Drone), 3-4 weather (p3Weather),
// 5-6 machines and chimes (p3Scan, p3Chime). Timing is free time against 24 frames-per-second
// picture: each clip is 121 frames, 5.04 s. Every noise source is seeded (RandSeed).
// The modal chime (p3Chime) is adapted from the wind chime in ../../synths/wind-chime.scd (MIT),
// as it was at revision 97af16d10dd60e7b50e45f8238a6e8479a5bc5fa of
// https://github.com/gmdacc/supercollider-synths. See ../README.md and ../source-license.txt.
//
// History
//   2026-11-25  Written for the clips.
//   2026-11-28  For the student repository (Claude, for Greg): paths relative to this file, the
//               default scsynth, output in audio/ (made if missing), score files named with the process
//               id, sclang's exit status taken from scsynth's (the comedy render runs only if the
//               horror render succeeded), a watchdog. The sound is unchanged.
//   2026-11-28  After a review: errors no longer leave sclang silent until the watchdog. The work runs
//               inside a try, and so does each render's action, which runs after the try has returned
//               (the comedy render starts from the horror render's action); an error prints ERROR and
//               exits 1 at once. Only the first exit status counts, because sclang's exit does not stop
//               the code after it. The watchdog is scheduled on SystemClock before anything else runs.
//               scsynth runs under a one-line shell on macOS and Linux, so a crash reads as 139 instead
//               of 0 (wrapped once, since Score.program lasts the whole session in the IDE). RENDERING
//               is printed first, so a file that did not parse (which prints nothing) can be told from
//               a render at work. The sound is unchanged.
//   2026-11-28  An empty or non-numeric SC_RENDER_TIMEOUT now means the default, not a timeout of 0 s.
//   2026-11-28  The watchdog also stops the scsynth this script started (pkill on its score file, which
//               carries our process id): sclang exiting leaves its child running.
(
var here = thisProcess.nowExecutingPath, root;
var defs, makeScore, options, clip = 121 / 24;
var finish, ide, exiting = false, oscPath, wavPath, render, timeout = (if(("SC_RENDER_TIMEOUT".getenv ? "").asFloat > 0) { "SC_RENDER_TIMEOUT".getenv.asFloat } { 900 });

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
if(here.isNil) { Error("save atmospheres.scd and run it from a terminal: sclang atmospheres.scd").throw };
root = here.dirname;
"RENDERING the horror and comedy atmospheres in %".format(root +/+ "audio").postln;
File.mkdir(root +/+ "audio");
// Each score file gets the process id, so two renders running at once never share one.
oscPath = { |cut| root +/+ "audio" +/+ "%-atmos_%_%.osc".format(cut, thisProcess.pid, UniqueID.next) };
wavPath = { |cut| root +/+ "audio" +/+ (cut ++ "-atmos-six-channel.wav") };
TempoClock.default.tempo = 1;
options = ServerOptions.new.numOutputBusChannels_(6).numInputBusChannels_(0).memSize_(65536);

defs = [
    SynthDef(\p3Drone, { |out = 0, dur = 5, freq = 43.65, amp = 0.12|
        var env, fundamental, motors, air, sig;
        RandSeed.ir(1, \seed.ir(101));
        env = EnvGen.kr(Env([0, 1, 1, 0], [0.35, dur - 0.95, 0.6]), doneAction: 2);
        fundamental = SinOsc.ar([freq, freq * 1.004], 0, 0.45);
        motors = LPF.ar(Saw.ar([freq * 2, freq * 2.007], 0.12), 450);
        air = BPF.ar(PinkNoise.ar(0.06 ! 2), [180, 230], 0.2);
        sig = (fundamental + motors + air) * SinOsc.kr(0.17, [0, 0.7]).range(0.78, 1);
        Out.ar(out, LeakDC.ar(sig) * amp * env);
    }),
    SynthDef(\p3Weather, { |out = 2, dur = 5, rain = 1, amp = 0.08|
        var env, wind, hiss, drops, sig;
        RandSeed.ir(1, \seed.ir(201));
        env = EnvGen.kr(Env([0, 1, 1, 0], [0.25, dur - 0.8, 0.55]), doneAction: 2);
        wind = BPF.ar(PinkNoise.ar(1 ! 2), LFNoise2.kr(0.3 ! 2).exprange(180, 600), 0.3) * 0.5;
        hiss = LPF.ar(HPF.ar(PinkNoise.ar(1 ! 2), 1500), 6500) * 0.23 * rain;
        drops = BPF.ar(Decay2.ar(Dust.ar(30 ! 2), 0.001, 0.025) * WhiteNoise.ar(1 ! 2), [2300, 3200], 0.5) * 0.3 * rain;
        sig = wind + hiss + drops;
        Out.ar(out, sig * amp * env);
    }),
    SynthDef(\p3Scan, { |out = 4, dur = 2, freq = 700, amp = 0.025, pan = 0|
        var env, sig, tone;
        RandSeed.ir(1, \seed.ir(301));
        env = EnvGen.kr(Env([0, 1, 0], [dur * 0.4, dur * 0.6], \sin), doneAction: 2);
        tone = SinOsc.ar(XLine.kr(freq, freq * 0.61, dur), SinOsc.ar(17, 0, 0.3), 0.45);
        sig = tone + BPF.ar(PinkNoise.ar(0.2), XLine.kr(1700, 400, dur), 0.1);
        sig = Pan2.ar(sig, Line.kr(pan.neg, pan, dur));
        Out.ar(out, FreeVerb2.ar(sig[0], sig[1], 0.22, 0.8, 0.6) * env * amp);
    }),
    SynthDef(\p3Chime, { |out = 4, dur = 2, freq = 523.25, amp = 0.05, pan = 0|
        var modes, env, sig;
        // Paired, slightly detuned bending modes, as in the local wind-chime model.
        modes = [1, 2.756, 5.404, 8.933];
        sig = Mix.fill(4, { |i|
            var f = freq * modes[i];
            var ring = EnvGen.ar(Env.perc(0.002, dur / (i + 1), 1, -6));
            (SinOsc.ar(f * 0.9996) + SinOsc.ar(f * 1.0004)) * ring / ((i + 1).squared * 2)
        });
        env = EnvGen.kr(Env([1, 1, 0], [dur - 0.25, 0.25]), doneAction: 2);
        Out.ar(out, Pan2.ar(HPF.ar(sig, 160), pan) * amp * env);
    })
];

makeScore = { |comedy = false|
    var events = List.new, baseDuration, total;
    total = if(comedy, 9 + clip, 3 * clip);
    defs.do { |def| events.add([0.0, [\d_recv, def.asBytes]]) };
    3.do { |i|
        var start = if(comedy, i * 3, i * clip) + 0.01;
        baseDuration = if(comedy, 3, clip) - 0.01;
        events.add([start, [\s_new, \p3Drone, 1000 + i, 0, 0, \dur, baseDuration,
            \freq, [43.65, 41.2, 46.25][i], \amp, 0.12, \seed, 400 + i]]);
        events.add([start, [\s_new, \p3Weather, 2000 + i, 0, 0, \dur, baseDuration,
            \rain, [1, 0.15, 0.8][i], \amp, 0.08, \seed, 500 + i]]);
        events.add([start + 0.8, [\s_new, \p3Scan, 3000 + i, 0, 0,
            \dur, baseDuration - 1.3, \freq, [740, 330, 980][i], \pan, [0.65, -0.5, 0.85][i], \seed, 600 + i]]);
    };
    if(comedy, {
        // The ominous machines give way to a gently ridiculous nursery chime.
        [0, 0.3, 0.6, 1.2].do { |offset, i|
            events.add([9 + offset, [\s_new, \p3Chime, 4000 + i, 0, 0,
                \freq, 523.25 * [1, 1.2, 1.44, 2][i], \dur, 2.4,
                \pan, [-0.45, 0.3, -0.1, 0.4][i], \amp, 0.07]]);
        };
        events.add([9, [\s_new, \p3Weather, 5000, 0, 0, \dur, clip, \rain, 0, \amp, 0.018, \seed, 777]]);
    });
    events.add([total, [\c_set, 0, 0]]);
    Score(events.asArray.sort { |a, b| a[0] < b[0] });
};

// render.(cut, score, seconds, next): render one cut, then call next if scsynth exited cleanly.
render = { |cut, score, seconds, next|
    score.recordNRT(
        oscFilePath: oscPath.(cut), outputFilePath: wavPath.(cut),
        sampleRate: 48000, headerFormat: "WAV", sampleFormat: "float",
        options: options, duration: seconds,
        action: { |exitCode|
            // exitCode is scsynth's exit status: 0 when it finished cleanly. This action runs after
            // the try around the script has returned, and the next render starts from here, so it
            // has a try of its own.
            try {
                if(exitCode == 0) { "RENDERED % -> %".format(cut, wavPath.(cut)).postln; next.value } {
                    finish.(1, "SCSYNTH_EXIT % : % failed (139 is a segmentation fault)".format(exitCode, cut))
                }
            } { |error| error.reportError; finish.(1, "ERROR atmospheres.scd stopped: %".format(error.errorString)) };
        }
    );
};
render.("horror", makeScore.(false), 3 * clip, {
    render.("comedy", makeScore.(true), 9 + clip, { finish.(0, "DONE horror and comedy atmospheres") })
});
} { |error|
    error.reportError;
    finish.(1, "ERROR atmospheres.scd stopped: %".format(error.errorString));
};
)
