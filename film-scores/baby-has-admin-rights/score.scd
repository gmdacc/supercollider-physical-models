// Baby Has Admin Rights: the film's original score, rendered offline by SuperCollider.
//
// Written by make_score.py: edit that, not this file, then run python3 make_score.py again.
// Run it from a terminal. Nothing plays and no sound card is used:
//
//     sclang score.scd
//
// (On macOS sclang is /Applications/SuperCollider.app/Contents/MacOS/sclang.) It prints RENDERING,
// writes audio/baby-has-admin-rights-eight-channel.wav beside this file, prints DONE and exits.
// Exit status: 0 when scsynth finished cleanly; 1 when it failed (it prints SCSYNTH_EXIT n), when the
// render ran past SC_RENDER_TIMEOUT seconds (900 unless you set that environment variable), or when
// the script stopped on an error (it prints ERROR). If sclang prints only its Welcome banner, the
// file did not parse: press Ctrl-C and look for the syntax error.
// python3 ../music_mix.py baby-has-admin-rights then makes the stereo MP3 (see ../README.md).
// In the IDE you can run the ( ... ) block as well: it renders and posts DONE, and the
// interpreter keeps running (there is no watchdog in the IDE).
//
// The synths are The Unplanned Upgrade's (../the-unplanned-upgrade/score.scd), on the same
// four stereo buses: 1-2 atmosphere, 3-4 music, 5-6 physical effects, 7-8 system tones.
// The bell (ugBell) follows ../../synths/wind-chime.scd (MIT), as it was at revision 97af16d of
// https://github.com/gmdacc/supercollider-synths; see ../README.md and ../source-license.txt.
// Timing is free time in seconds, from the film's edit at 24 frames per second (scene-timing.json).
//
// History
//   2026-11-26  Written for the film.
//   2026-11-28  For the student repository (Claude, for Greg): the default scsynth, output in audio/,
//               the score file named with the process id, sclang's exit status taken from scsynth's.
//   2026-11-28  After a review, the same guards as The Unplanned Upgrade's score: the work and the
//               render's action each run inside a try, so an error prints ERROR and exits 1 at once;
//               only the first exit status counts; the watchdog is scheduled on SystemClock first;
//               scsynth runs under a one-line shell on macOS and Linux, so a crash reads as 139; and
//               RENDERING is printed first. The notes are unchanged.
//   2026-11-28  An empty or non-numeric SC_RENDER_TIMEOUT now means the default, not a timeout of 0 s.
//   2026-11-28  The watchdog also stops the scsynth this script started (pkill on its score file, which
//               carries our process id): sclang exiting leaves its child running.
//   2026-11-28  The header credits the bell's source (wind-chime.scd, MIT). The notes are unchanged.
(
var here=thisProcess.nowExecutingPath, root, duration=193.083333333;
var defs, events=List.new, options, add, noteID=1000;
var name="baby-has-admin-rights", oscPath, wavPath, finish, ide, exiting=false;
var timeout=(if(("SC_RENDER_TIMEOUT".getenv ? "").asFloat > 0) { "SC_RENDER_TIMEOUT".getenv.asFloat } { 900 });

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
oscPath=root +/+ "audio" +/+ "%_%_%.osc".format(name, thisProcess.pid, UniqueID.next);
wavPath=root +/+ "audio" +/+ (name ++ "-eight-channel.wav");
TempoClock.default.tempo=1;
options=ServerOptions.new.numOutputBusChannels_(8).numInputBusChannels_(0).memSize_(65536);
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
defs.do { |def| events.add([0.0,[\d_recv,def.asBytes]]) };
add={ |time,name,args| noteID=noteID+1;events.add([time.max(0.01),[\s_new,name,noteID,0,0]++args]); };
add.(0.010000, \ugBed, [\dur, 193.07333333333335, \freq, 130.81, \amp, 0.009, \rain, 0]);
add.(0.100000, \ugBell, [\freq, 293.66, \dur, 1.5, \amp, 0.065]);
add.(0.450000, \ugBell, [\freq, 440.0, \dur, 1.5, \amp, 0.065]);
add.(0.800000, \ugBell, [\freq, 586.33, \dur, 1.5, \amp, 0.065]);
add.(1.500000, \ugBell, [\freq, 349.23, \dur, 1.5, \amp, 0.065]);
add.(4.180000, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(5.000000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(6.000000, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(7.000000, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(8.250000, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(9.150000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(4.180000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7000, \pan, 0.15]);
add.(5.750000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7001, \pan, -0.15]);
add.(7.400000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7002, \pan, 0.15]);
add.(8.900000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7003, \pan, -0.15]);
add.(11.388333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(12.208333, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(13.208333, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(14.208333, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(15.458333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(16.358333, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(11.388333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7010, \pan, 0.15]);
add.(12.958333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7011, \pan, -0.15]);
add.(14.608333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7012, \pan, 0.15]);
add.(16.108333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7013, \pan, -0.15]);
add.(17.388333, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(18.208333, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(19.208333, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(20.208333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(21.458333, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(22.358333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(17.388333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7020, \pan, 0.15]);
add.(18.958333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7021, \pan, -0.15]);
add.(20.608333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7022, \pan, 0.15]);
add.(22.108333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7023, \pan, -0.15]);
add.(23.388333, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(24.208333, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(25.208333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(26.208333, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(27.458333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(28.358333, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(23.388333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7030, \pan, 0.15]);
add.(24.958333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7031, \pan, -0.15]);
add.(26.608333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7032, \pan, 0.15]);
add.(28.108333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7033, \pan, -0.15]);
add.(29.930000, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(30.750000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(31.750000, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(32.750000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(34.000000, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(34.900000, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(29.930000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7040, \pan, 0.15]);
add.(31.500000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7041, \pan, -0.15]);
add.(33.150000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7042, \pan, 0.15]);
add.(34.650000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7043, \pan, -0.15]);
add.(35.930000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(36.750000, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(37.750000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(38.750000, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(40.000000, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(40.900000, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(35.930000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7050, \pan, 0.15]);
add.(37.500000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7051, \pan, -0.15]);
add.(39.150000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7052, \pan, 0.15]);
add.(40.650000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7053, \pan, -0.15]);
add.(41.930000, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(42.750000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(43.750000, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(44.750000, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(46.000000, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(46.900000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(41.930000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7060, \pan, 0.15]);
add.(43.500000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7061, \pan, -0.15]);
add.(45.150000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7062, \pan, 0.15]);
add.(46.650000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7063, \pan, -0.15]);
add.(48.180000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(49.000000, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(50.000000, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(51.000000, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(52.250000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(53.150000, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(48.180000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7070, \pan, 0.15]);
add.(49.750000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7071, \pan, -0.15]);
add.(51.400000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7072, \pan, 0.15]);
add.(52.900000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7073, \pan, -0.15]);
add.(54.180000, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(55.000000, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(56.000000, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(57.000000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(58.250000, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(59.150000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(54.180000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7080, \pan, 0.15]);
add.(55.750000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7081, \pan, -0.15]);
add.(57.400000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7082, \pan, 0.15]);
add.(58.900000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7083, \pan, -0.15]);
add.(60.180000, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(61.000000, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(62.000000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(63.000000, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(64.250000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(65.150000, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(60.180000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7090, \pan, 0.15]);
add.(61.750000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7091, \pan, -0.15]);
add.(63.400000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7092, \pan, 0.15]);
add.(64.900000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7093, \pan, -0.15]);
add.(66.180000, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(67.000000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(68.000000, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(69.000000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(70.250000, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(71.150000, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(66.180000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7100, \pan, 0.15]);
add.(67.750000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7101, \pan, -0.15]);
add.(69.400000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7102, \pan, 0.15]);
add.(70.900000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7103, \pan, -0.15]);
add.(72.180000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(73.000000, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(74.000000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(75.000000, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(76.250000, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(77.150000, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(72.180000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7110, \pan, 0.15]);
add.(73.750000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7111, \pan, -0.15]);
add.(75.400000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7112, \pan, 0.15]);
add.(76.900000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7113, \pan, -0.15]);
add.(78.180000, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(79.000000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(80.000000, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(81.000000, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(82.250000, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(83.150000, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(78.180000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7120, \pan, 0.15]);
add.(79.750000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7121, \pan, -0.15]);
add.(81.400000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7122, \pan, 0.15]);
add.(82.900000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7123, \pan, -0.15]);
add.(84.180000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(85.000000, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(86.000000, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(87.000000, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(88.250000, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(89.150000, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(84.180000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7130, \pan, 0.15]);
add.(85.750000, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7131, \pan, -0.15]);
add.(87.400000, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7132, \pan, 0.15]);
add.(88.900000, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7133, \pan, -0.15]);
add.(91.138333, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(91.958333, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(92.958333, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(93.958333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(95.208333, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(96.108333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(91.138333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7140, \pan, 0.15]);
add.(92.708333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7141, \pan, -0.15]);
add.(94.358333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7142, \pan, 0.15]);
add.(95.858333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7143, \pan, -0.15]);
add.(97.138333, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(97.958333, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(98.958333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(99.958333, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(101.208333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(102.108333, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(97.138333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7150, \pan, 0.15]);
add.(98.708333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7151, \pan, -0.15]);
add.(100.358333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7152, \pan, 0.15]);
add.(101.858333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7153, \pan, -0.15]);
add.(97.158333, \ugPluck, [\freq, 73.4, \dur, 0.32, \amp, 0.22, \seed, 8500]);
add.(97.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8501]);
add.(98.158333, \ugPluck, [\freq, 146.8, \dur, 0.32, \amp, 0.22, \seed, 8502]);
add.(98.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8503]);
add.(99.158333, \ugPluck, [\freq, 73.4, \dur, 0.32, \amp, 0.22, \seed, 8504]);
add.(99.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8505]);
add.(100.158333, \ugPluck, [\freq, 146.8, \dur, 0.32, \amp, 0.22, \seed, 8506]);
add.(100.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8507]);
add.(101.158333, \ugPluck, [\freq, 73.4, \dur, 0.32, \amp, 0.22, \seed, 8508]);
add.(101.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8509]);
add.(103.138333, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(103.958333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(104.958333, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(105.958333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(107.208333, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(108.108333, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(103.138333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7160, \pan, 0.15]);
add.(104.708333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7161, \pan, -0.15]);
add.(106.358333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7162, \pan, 0.15]);
add.(107.858333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7163, \pan, -0.15]);
add.(103.158333, \ugPluck, [\freq, 73.4, \dur, 0.32, \amp, 0.22, \seed, 8520]);
add.(103.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8521]);
add.(104.158333, \ugPluck, [\freq, 146.8, \dur, 0.32, \amp, 0.22, \seed, 8522]);
add.(104.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8523]);
add.(105.158333, \ugPluck, [\freq, 73.4, \dur, 0.32, \amp, 0.22, \seed, 8524]);
add.(105.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8525]);
add.(106.158333, \ugPluck, [\freq, 146.8, \dur, 0.32, \amp, 0.22, \seed, 8526]);
add.(106.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8527]);
add.(107.158333, \ugPluck, [\freq, 73.4, \dur, 0.32, \amp, 0.22, \seed, 8528]);
add.(107.658333, \ugPluck, [\freq, 110, \dur, 0.32, \amp, 0.22, \seed, 8529]);
add.(109.138333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(109.958333, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(110.958333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(111.958333, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(113.208333, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(114.108333, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(109.138333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7170, \pan, 0.15]);
add.(110.708333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7171, \pan, -0.15]);
add.(112.358333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7172, \pan, 0.15]);
add.(113.858333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7173, \pan, -0.15]);
add.(108.958333, \ugBed, [\dur, 6.0, \freq, 55, \amp, 0.035, \rain, 0, \seed, 8017]);
add.(115.138333, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(115.958333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(116.958333, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(117.958333, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(119.208333, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(120.108333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(115.138333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7180, \pan, 0.15]);
add.(116.708333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7181, \pan, -0.15]);
add.(118.358333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7182, \pan, 0.15]);
add.(119.858333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7183, \pan, -0.15]);
add.(114.958333, \ugBed, [\dur, 6.0, \freq, 55, \amp, 0.035, \rain, 0, \seed, 8018]);
add.(121.138333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(121.958333, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(122.958333, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(123.958333, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(125.208333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(126.108333, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(121.138333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7190, \pan, 0.15]);
add.(122.708333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7191, \pan, -0.15]);
add.(124.358333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7192, \pan, 0.15]);
add.(125.858333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7193, \pan, -0.15]);
add.(120.958333, \ugBed, [\dur, 6.0, \freq, 55, \amp, 0.035, \rain, 0, \seed, 8019]);
add.(127.138333, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(127.958333, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(128.958333, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(129.958333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(131.208333, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(132.108333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(127.138333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7200, \pan, 0.15]);
add.(128.708333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7201, \pan, -0.15]);
add.(130.358333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7202, \pan, 0.15]);
add.(131.858333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7203, \pan, -0.15]);
add.(126.958333, \ugBed, [\dur, 6.0, \freq, 55, \amp, 0.035, \rain, 0, \seed, 8020]);
add.(133.138333, \ugBell, [\freq, 337.327, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(133.958333, \ugBell, [\freq, 222.553, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(134.958333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(135.958333, \ugBell, [\freq, 146.83, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(137.208333, \ugBell, [\freq, 387.487, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(138.108333, \ugBell, [\freq, 255.646, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(133.138333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7210, \pan, 0.15]);
add.(134.708333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7211, \pan, -0.15]);
add.(136.358333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7212, \pan, 0.15]);
add.(137.858333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7213, \pan, -0.15]);
add.(132.958333, \ugBed, [\dur, 6.0, \freq, 55, \amp, 0.035, \rain, 0, \seed, 8021]);
add.(139.138333, \ugBell, [\freq, 445.105, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(139.958333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(140.958333, \ugBell, [\freq, 293.66, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(141.958333, \ugBell, [\freq, 193.743, \dur, 1.1, \amp, 0.04, \pan, -0.35]);
add.(143.208333, \ugBell, [\freq, 511.292, \dur, 1.1, \amp, 0.04, \pan, 0.2]);
add.(144.108333, \ugBell, [\freq, 168.663, \dur, 1.1, \amp, 0.04, \pan, 0.4]);
add.(139.138333, \ugPluck, [\freq, 91.7, \dur, 0.65, \amp, 0.18, \seed, 7220, \pan, 0.15]);
add.(140.708333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7221, \pan, -0.15]);
add.(142.358333, \ugPluck, [\freq, 73.415, \dur, 0.65, \amp, 0.18, \seed, 7222, \pan, 0.15]);
add.(143.858333, \ugPluck, [\freq, 110.0, \dur, 0.65, \amp, 0.18, \seed, 7223, \pan, -0.15]);
add.(138.958333, \ugBed, [\dur, 6.0, \freq, 55, \amp, 0.035, \rain, 0, \seed, 8022]);
add.(145.258333, \ugBell, [\freq, 387.487, \dur, 1.7, \amp, 0.025, \pan, -0.35]);
add.(147.258333, \ugBell, [\freq, 146.83, \dur, 1.7, \amp, 0.025, \pan, 0.2]);
add.(149.458333, \ugBell, [\freq, 387.487, \dur, 1.7, \amp, 0.025, \pan, 0.4]);
add.(152.300000, \ugBell, [\freq, 293.66, \dur, 1.7, \amp, 0.025, \pan, -0.35]);
add.(154.300000, \ugBell, [\freq, 193.743, \dur, 1.7, \amp, 0.025, \pan, 0.2]);
add.(156.500000, \ugBell, [\freq, 511.292, \dur, 1.7, \amp, 0.025, \pan, 0.4]);
add.(159.008333, \ugBell, [\freq, 387.487, \dur, 1.7, \amp, 0.025, \pan, -0.35]);
add.(161.008333, \ugBell, [\freq, 255.646, \dur, 1.7, \amp, 0.025, \pan, 0.2]);
add.(163.208333, \ugBell, [\freq, 337.327, \dur, 1.7, \amp, 0.025, \pan, 0.4]);
add.(165.008333, \ugBell, [\freq, 511.292, \dur, 1.7, \amp, 0.025, \pan, -0.35]);
add.(167.008333, \ugBell, [\freq, 168.663, \dur, 1.7, \amp, 0.025, \pan, 0.2]);
add.(169.208333, \ugBell, [\freq, 445.105, \dur, 1.7, \amp, 0.025, \pan, 0.4]);
add.(171.383333, \ugBell, [\freq, 337.327, \dur, 1.7, \amp, 0.025, \pan, -0.35]);
add.(173.383333, \ugBell, [\freq, 222.553, \dur, 1.7, \amp, 0.025, \pan, 0.2]);
add.(175.583333, \ugBell, [\freq, 387.487, \dur, 1.7, \amp, 0.025, \pan, 0.4]);
add.(177.383333, \ugBell, [\freq, 445.105, \dur, 1.7, \amp, 0.025, \pan, -0.35]);
add.(179.383333, \ugBell, [\freq, 193.743, \dur, 1.7, \amp, 0.025, \pan, 0.2]);
add.(181.583333, \ugBell, [\freq, 293.66, \dur, 1.7, \amp, 0.025, \pan, 0.4]);
add.(177.083333, \ugBed, [\dur, 6.0, \freq, 46.25, \amp, 0.06, \rain, 0, \seed, 8028]);
add.(183.383333, \ugBell, [\freq, 387.487, \dur, 1.7, \amp, 0.025, \pan, -0.35]);
add.(185.383333, \ugBell, [\freq, 146.83, \dur, 1.7, \amp, 0.025, \pan, 0.2]);
add.(187.583333, \ugBell, [\freq, 387.487, \dur, 1.7, \amp, 0.025, \pan, 0.4]);
add.(183.083333, \ugBed, [\dur, 6.0, \freq, 46.25, \amp, 0.06, \rain, 0, \seed, 8029]);
add.(10.758333, \ugTone, [\freq, 660, \end, 880, \dur, 0.2, \amp, 0.035]);
add.(12.008333, \ugBell, [\out, 4, \freq, 900, \dur, 0.13, \amp, 0.02]);
add.(14.908333, \ugBell, [\out, 4, \freq, 900, \dur, 0.13, \amp, 0.02]);
add.(16.208333, \ugBell, [\out, 4, \freq, 900, \dur, 0.13, \amp, 0.02]);
add.(19.108333, \ugTone, [\freq, 440, \end, 880, \dur, 0.3, \amp, 0.04]);
add.(25.908333, \ugServo, [\freq, 140, \dur, 0.7, \amp, 0.075]);
add.(30.850000, \ugSoftNoise, [\dur, 0.7, \amp, 0.035, \cutoff, 1800, \pan, -0.4]);
add.(33.250000, \ugSoftNoise, [\dur, 0.7, \amp, 0.035, \cutoff, 1800, \pan, 0.4]);
add.(34.450000, \ugSoftNoise, [\dur, 0.7, \amp, 0.035, \cutoff, 1800, \pan, 0.4]);
add.(37.950000, \ugSoftNoise, [\dur, 0.12, \amp, 0.05, \cutoff, 900]);
add.(42.950000, \ugServo, [\freq, 300, \dur, 0.35, \amp, 0.08]);
add.(45.550000, \ugServo, [\freq, 300, \dur, 0.35, \amp, 0.08]);
add.(48.120000, \ugTone, [\freq, 660, \end, 990, \dur, 0.23, \amp, 0.045]);
add.(55.700000, \ugSoftNoise, [\dur, 0.55, \amp, 0.05, \cutoff, 1400, \pan, -0.3]);
add.(56.800000, \ugSoftNoise, [\dur, 0.55, \amp, 0.05, \cutoff, 1400, \pan, -0.3]);
add.(58.100000, \ugSoftNoise, [\dur, 0.55, \amp, 0.05, \cutoff, 1400, \pan, 0.3]);
add.(59.200000, \ugSoftNoise, [\dur, 0.55, \amp, 0.05, \cutoff, 1400, \pan, 0.3]);
add.(62.100000, \ugSoftNoise, [\dur, 0.65, \amp, 0.055, \cutoff, 1100]);
add.(64.400000, \ugSoftNoise, [\dur, 0.65, \amp, 0.055, \cutoff, 1100]);
add.(67.500000, \ugSoftNoise, [\dur, 0.13, \amp, 0.04, \cutoff, 750]);
add.(68.600000, \ugSoftNoise, [\dur, 0.13, \amp, 0.04, \cutoff, 750]);
add.(70.200000, \ugSoftNoise, [\dur, 0.13, \amp, 0.04, \cutoff, 750]);
add.(72.400000, \ugServo, [\freq, 140, \dur, 2.0, \amp, 0.06, \pan, -0.4]);
add.(75.200000, \ugServo, [\freq, 190, \dur, 2.0, \amp, 0.05, \pan, 0.4]);
add.(78.400000, \ugServo, [\freq, 140, \dur, 2.0, \amp, 0.06, \pan, -0.4]);
add.(81.200000, \ugServo, [\freq, 190, \dur, 2.0, \amp, 0.05, \pan, 0.4]);
add.(85.100000, \ugServo, [\freq, 290, \dur, 0.3, \amp, 0.06]);
add.(87.400000, \ugServo, [\freq, 290, \dur, 0.3, \amp, 0.06]);
add.(89.400000, \ugServo, [\freq, 290, \dur, 0.3, \amp, 0.06]);
add.(94.429408, \ugSoftNoise, [\dur, 0.12, \amp, 0.08, \cutoff, 7000]);
add.(97.558333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9000]);
add.(98.208333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9001]);
add.(98.858333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9002]);
add.(99.508333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9003]);
add.(100.158333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9004]);
add.(100.808333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9005]);
add.(101.458333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9006]);
add.(102.108333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9007]);
add.(103.558333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9000]);
add.(104.208333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9001]);
add.(104.858333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9002]);
add.(105.508333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9003]);
add.(106.158333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9004]);
add.(106.808333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9005]);
add.(107.458333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, 0.35, \seed, 9006]);
add.(108.108333, \ugSoftNoise, [\dur, 0.1, \amp, 0.05, \cutoff, 800, \pan, -0.35, \seed, 9007]);
add.(111.058333, \ugSoftNoise, [\dur, 0.09, \amp, 0.08, \cutoff, 1600]);
add.(119.558333, \ugTone, [\freq, 440, \end, 660, \dur, 0.25, \amp, 0.05]);
add.(125.758333, \ugTone, [\freq, 880, \end, 880, \dur, 0.3, \amp, 0.04]);
add.(129.058333, \ugBell, [\out, 4, \freq, 700, \dur, 0.08, \amp, 0.05]);
add.(130.758333, \ugTone, [\freq, 550, \end, 880, \dur, 0.22, \amp, 0.04]);
add.(135.358333, \ugSoftNoise, [\dur, 0.6, \amp, 0.04, \cutoff, 1400]);
add.(141.358333, \ugSoftNoise, [\dur, 0.6, \amp, 0.04, \cutoff, 1400]);
add.(146.158333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10100]);
add.(146.228333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10101]);
add.(146.298333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10102]);
add.(146.368333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10103]);
add.(147.958333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10100]);
add.(148.028333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10101]);
add.(148.098333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10102]);
add.(148.168333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10103]);
add.(149.758333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10100]);
add.(149.828333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10101]);
add.(149.898333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10102]);
add.(149.968333, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10103]);
add.(153.200000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10100]);
add.(153.270000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10101]);
add.(153.340000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10102]);
add.(153.410000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10103]);
add.(155.000000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10100]);
add.(155.070000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10101]);
add.(155.140000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10102]);
add.(155.210000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10103]);
add.(156.800000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10100]);
add.(156.870000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10101]);
add.(156.940000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10102]);
add.(157.010000, \ugSoftNoise, [\dur, 0.05, \amp, 0.035, \cutoff, 2100, \seed, 10103]);
add.(161.408333, \ugSoftNoise, [\dur, 0.3, \amp, 0.065, \cutoff, 850]);
add.(169.508333, \ugBell, [\out, 4, \freq, 720, \dur, 0.15, \amp, 0.025]);
add.(173.683333, \ugTone, [\freq, 660, \end, 160, \dur, 0.75, \amp, 0.035]);
add.(181.783333, \ugTone, [\freq, 440, \end, 880, \dur, 0.22, \amp, 0.035]);
add.(183.883333, \ugTone, [\freq, 440, \end, 440, \dur, 0.25, \amp, 0.025, \pan, -0.7]);
add.(184.783333, \ugTone, [\freq, 550, \end, 550, \dur, 0.25, \amp, 0.025, \pan, -0.41999999999999993]);
add.(185.683333, \ugTone, [\freq, 660, \end, 660, \dur, 0.25, \amp, 0.025, \pan, -0.1399999999999999]);
add.(186.583333, \ugTone, [\freq, 770, \end, 770, \dur, 0.25, \amp, 0.025, \pan, 0.14000000000000012]);
add.(187.483333, \ugTone, [\freq, 880, \end, 880, \dur, 0.25, \amp, 0.025, \pan, 0.42000000000000015]);
add.(188.383333, \ugTone, [\freq, 990, \end, 990, \dur, 0.25, \amp, 0.025, \pan, 0.7000000000000002]);
add.(189.233333, \ugBell, [\freq, 293.66, \dur, 2.9, \amp, 0.05]);
add.(189.633333, \ugBell, [\freq, 302.4698, \dur, 2.5, \amp, 0.045]);
add.(189.083333, \ugBed, [\dur, 4, \freq, 46.25, \amp, 0.04, \rain, 0]);
events.add([duration,[\c_set,0,0]]);
Score(events.asArray.sort { |a,b| a[0]<b[0] }).recordNRT(
oscFilePath:oscPath, outputFilePath:wavPath,
sampleRate:48000,headerFormat:"WAV",sampleFormat:"float",options:options,duration:duration,
action:{ |exitCode|
        // exitCode is scsynth's exit status: 0 when it finished cleanly. This action runs after the
        // try around the script has returned, so it has a try of its own.
        try {
            if(exitCode == 0) { finish.(0, "DONE % -> %".format(name, wavPath)) } {
                finish.(1, "SCSYNTH_EXIT % : % failed (139 is a segmentation fault)".format(exitCode, name))
            }
        } { |error| error.reportError; finish.(1, "ERROR % stopped: %".format(name, error.errorString)) };
    });
} { |error|
    error.reportError;
    finish.(1, "ERROR % stopped: %".format(name, error.errorString));
};
)
