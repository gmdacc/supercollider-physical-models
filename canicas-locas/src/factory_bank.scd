// Canicas Locas: the factory's machines. Renders offline to WAV, like marble_bank.scd.
//
//   furnace   gas burners roaring into the tank, and the combustion-air blower      3 heat levels, loops
//   shear     the blades that cut each gob of glass: a steel-on-steel strike         8 variants
//   rollers   spiral-grooved steel rollers turning marbles while they cool            3 speeds, loops
//   jam       a marble stuck: the rollers grind on it, then the line stops            grind loop + stop
//
// Run it from a terminal, in the canicas-locas folder, after marble_bank.scd and tools/finish.py:
//
//     sclang src/factory_bank.scd                        (writes raw_factory/*.wav, 192 kHz float, and a manifest.txt)
//     python3 tools/finish_factory.py raw_factory out    (adds the machines to out/bank.json)
//
// raw_factory/ is found beside src/, whatever folder you start it in. Nothing plays, and it quits sclang
// when it is done, so it is not for the IDE. Exit status as in marble_bank.scd: 0 when every render
// finished cleanly, 1 on a failed render (SCSYNTH_EXIT n), a timeout (SC_RENDER_TIMEOUT, 600 s) or an error.
//
// THE PHYSICS (real, in simple form)
//   Burner roar is combustion noise: turbulent flame, broadband with its peak in the low hundreds of Hz;
//   more gas means louder and a little higher. Mexico's mains are 60 Hz; motors hum at 120 Hz (twice
//   the mains, from magnetostriction). The blower's tone is its blade pass: rpm / 60 x blades.
//   The shear blades are steel bars: a free-free bar rings at 1 : 2.756 : 5.404 : 8.933. Two steel faces
//   meeting touch for tens of microseconds (Hertz), so the cut is bright.
//   The rollers turn each marble once per pi d of travel; the marbles knock in the grooves at a rate
//   that follows roller speed.
//
// ASSUMED, NOT MEASURED: every frequency and rate below (burner peak, blower 1750 rpm with 8 blades,
// the shear bar's 880 Hz, the cam's 110 Hz thunk, roller speeds, groove knock rate), and the mix.
//
// History
//   2026-11-24  Created for Canicas Locas.
//   2026-11-28  For the student repository (Claude, for Greg). raw_factory/ is found from the script's own
//               folder (File.realpath of src/..), so it lands beside src/ from any working directory.
//   2026-11-28  Each render's score file is named with the process id (thisProcess.pid) and deleted after
//               its render. Left unnamed, Score calls it temp_oscscore<n>, the same name in every sclang
//               process, and renders run side by side overwrite each other's scores.
//   2026-11-28  scsynth's exit status is checked: a failed render prints SCSYNTH_EXIT n and exits 1.
//   2026-11-28  A watchdog (SC_RENDER_TIMEOUT, 600 s) and a catch for errors: the script always exits by
//               itself, 1 on any failure, and only the first exit status counts. Run lines are from canicas-locas/.
//   2026-11-28  Each score frees its synth (/g_freeAll) at its last moment. Without it, stock SuperCollider
//               3.14.1 crashed at exit on 9 of the 16 renders, the shears and the stop, whose synths hold a
//               DelayN (it unloads its plugins before freeing synths still running). Freeing silences only
//               the score's last 64-sample block (0.33 ms).
//   2026-11-28  scsynth runs under a one-line shell on macOS and Linux, so a crash reads as 139, not 0:
//               remove the /g_freeAll and 3.14.1 shows the crash (docs/os-lens.md, section 5).
//   2026-11-28  It prints RENDERING before the first render, so a file that does not parse (which prints
//               nothing at all) can be told from a render at work.
//   2026-11-28  An empty or non-numeric SC_RENDER_TIMEOUT now means the default, not a timeout of 0 s.
//   2026-11-28  The watchdog also stops the scsynth this script started (pkill on its score file, which
//               carries our process id): sclang exiting leaves its child running.
//   2026-11-28  The action that runs when scsynth exits has its own try, like the film scripts'.

(
var sr = 192000, here = thisProcess.nowExecutingPath, rawDir, manifest, renderOne;
var timeout = (if(("SC_RENDER_TIMEOUT".getenv ? "").asFloat > 0) { "SC_RENDER_TIMEOUT".getenv.asFloat } { 600 }), exiting = false, finish, count = 0;

// sclang tells a render's action only scsynth's exit status, and a process killed by a signal has none:
// a crash would read as 0. So on macOS and Linux scsynth runs under a one-line shell that turns death
// by signal n into status 128 + n (a segfault reads 139). See ../../docs/os-lens.md, section 5.
if(thisProcess.platform.name != \windows) {
    var program = Score.program;
    if(program.beginsWith("exec ")) { program = program.drop(5) };
    Score.program = "/bin/sh -c '\"$0\" \"$@\"; exit $?' " ++ program;
};


// The one way out. sclang's exit does not stop the code that called it, so a later exit could
// overwrite the status; only the first call counts.
finish = { |status, message|
    if(exiting.not) { exiting = true; message.postln; status.exit };
};
// The watchdog starts first, so nothing can leave sclang waiting forever.
// When the watchdog fires it also stops the scsynth this script started, which sclang would otherwise leave
// running: scsynth's command line names our score file, and every score file name ends _<our pid>_<n>.osc.
// (Windows has no pkill: end a leftover scsynth in Task Manager.)
SystemClock.sched(timeout, { if(thisProcess.platform.name != \windows) { ("pkill -f " ++ ("_" ++ thisProcess.pid ++ "_[0-9]+[.]osc").shellQuote).systemCmd }; finish.(1, "TIMEOUT after % s".format(timeout)); nil });

// An error anywhere below exits 1 at once instead of waiting for the watchdog.
try {
if(here.isNil) { Error("save factory_bank.scd and run it from a terminal: sclang src/factory_bank.scd").throw };
rawDir = File.realpath(here.dirname +/+ "..") +/+ "raw_factory";
File.mkdir(rawDir);
"RENDERING the factory machines into % (nothing more is printed until DONE)".format(rawDir).postln;

SynthDef(\fxFurnace, { |flow = 1, dur = 22|
    var roar, hiss, blower, hum, rumble, flick;
    // flame: noise whose loudness itself flickers slowly (turbulent bursts)
    flick = 1 + (0.25 * LFNoise2.kr(3.5)) + (0.1 * LFNoise1.kr(11));
    roar = BPF.ar(BrownNoise.ar, 180 * flow.sqrt, 1.4) * 2.5 + BPF.ar(PinkNoise.ar, 420 * flow.sqrt, 1.2);
    roar = roar * flick * flow;
    hiss = HPF.ar(BPF.ar(WhiteNoise.ar, 3200 * flow.sqrt, 0.8), 1500) * 0.10 * flow.squared;  // gas jets
    rumble = LPF.ar(BrownNoise.ar, 70) * 1.2 * flow;                                          // the tank's mass
    // blower: blade pass 1750 / 60 x 8 = 233 Hz, a little unsteady, through its duct
    blower = Mix(SinOsc.ar(233.3 * [1, 2, 3] * (1 + (0.002 * LFNoise1.kr(0.3))), 0, [0.05, 0.02, 0.008]));
    blower = blower + (BPF.ar(PinkNoise.ar, 233, 0.3) * 0.04);
    hum = Mix(SinOsc.ar([120, 240, 360], 0, [0.02, 0.006, 0.003]));
    Out.ar(0, LeakDC.ar(roar + hiss + rumble + blower + hum) * 0.3);
}).add;

SynthDef(\fxShear, { |f0 = 880, cam = 110, glass = 1, amp = 1|
    var t = 3e-5, hit = EnvGen.ar(Env([0, 1, 0], [t / 2, t / 2], \sin));
    var bar = Mix(Ringz.ar(hit, f0 * [1, 2.756, 5.404, 8.933], [0.35, 0.18, 0.09, 0.05]) * [1, 0.7, 0.45, 0.3]);
    // the cam and linkage that drive the blades: a dull thunk just before the cut
    var thunk = Ringz.ar(EnvGen.ar(Env([0, 1, 0], [0.002, 0.004], \sin)), cam, 0.12) * 0.6;
    // the gob parting: a very short, bright tearing burst
    var cut = HPF.ar(WhiteNoise.ar, 2500) * EnvGen.ar(Env.perc(0.0005, 0.025)) * 0.25 * glass;
    Out.ar(0, LeakDC.ar(DelayN.ar(thunk, 0.1, 0) + DelayN.ar(bar + HPF.ar(Slope.ar(hit) * 2e-6, 400) + cut, 0.1, 0.012)) * amp);
}).add;

SynthDef(\fxRollers, { |speed = 1, dur = 9|
    var knocks, rolling, hum, whir, rollerModes = [612, 1688, 3311, 5470, 8170];
    // knocks: marbles tapping the groove walls, faster with speed
    knocks = Dust.ar(30 * speed) * TExpRand.ar(0.2, 1, Dust.ar(30 * speed));
    knocks = Mix(Ringz.ar(LPF.ar(knocks, 12000), rollerModes * LFNoise0.kr(3).range(0.98, 1.02), [0.25, 0.12, 0.07, 0.04, 0.025]) * [1, 0.6, 0.4, 0.25, 0.15]);
    // rolling: roughness under many contacts, swelling at the roller's turn
    rolling = BPF.ar(PinkNoise.ar, 2200, 1.5) * (1 + (0.3 * SinOsc.ar(2.5 * speed))) * 0.25 * speed.pow(1.2);
    hum = Mix(SinOsc.ar([120, 240], 0, [0.03, 0.01]));                    // the drive motor, 60 Hz mains
    whir = BPF.ar(PinkNoise.ar, 450 * speed.sqrt, 0.5) * 0.06 * speed;     // gearbox and chain
    Out.ar(0, LeakDC.ar(knocks * 0.08 + rolling + hum + whir) * 0.5);
}).add;

// Stick-slip: a roller dragging over a stuck marble grips, then slips, in uneven bursts.
SynthDef(\fxGrind, { |dur = 6|
    var slip = LFNoise0.kr(LFNoise1.kr(1).range(30, 60)).range(0, 1).squared;
    var squeal = Mix(Ringz.ar(Dust.ar(400) * slip, [612, 1688, 3311] * 1.01, [0.08, 0.04, 0.02]) * [1, 0.6, 0.4]);
    var scrape = BPF.ar(WhiteNoise.ar, 1400, 0.7) * slip * 0.5;
    var labor = Mix(SinOsc.ar([120, 240], 0, [0.05, 0.02])) * (1 + (0.3 * LFNoise1.kr(2)));  // the motor straining
    Out.ar(0, LeakDC.ar(squeal * 0.05 + scrape + labor) * 0.5);
}).add;

// The line stopping: the motor winding down and a last clunk as the drive brake bites.
SynthDef(\fxStop, { |dur = 2.5|
    var spin = EnvGen.kr(Env([1, 0.05], [1.8], -3));
    var hum = Mix(SinOsc.ar([120, 240] * spin.max(0.3), 0, [0.05, 0.02])) * spin;
    var whir = BPF.ar(PinkNoise.ar, 450 * spin + 60, 0.5) * 0.12 * spin;
    var clunk = DelayN.ar(Ringz.ar(EnvGen.ar(Env([0, 1, 0], [0.002, 0.004], \sin)), [95, 260, 612], [0.25, 0.12, 0.2]).sum, 2, 1.75) * 0.8;
    Out.ar(0, LeakDC.ar(hum + whir + clunk) * 0.6);
}).add;

renderOne = { |name, def, args, dur|
    var cond = Condition.new, path = rawDir +/+ name ++ ".wav";
    // Our own score file, named with the process id: left nil, Score names it temp_oscscore<n>, the same
    // name in every sclang process, and renders running side by side overwrite each other's.
    var oscPath = PathName.tmp +/+ "canicas_factory_%_%.osc".format(thisProcess.pid, UniqueID.next);
    var score = Score([
        [0.0, ['/d_recv', SynthDescLib.global[def].def.asBytes]],
        [0.005, ['/s_new', def, 1000, 0, 0] ++ args.asOSCArgArray],
        // Free the synth at the end. SuperCollider 3.14.1 unloads its plugins before it frees the synths
        // still running, and then crashes (a segmentation fault) on the way out.
        [dur, ['/g_freeAll', 0]],
        [dur, ['/c_set', 0, 0]]
    ]);
    score.recordNRT(oscPath, path, nil, sr, "wav", "float",
        ServerOptions.new.numOutputBusChannels_(1).verbosity_(-2).memSize_(65536), "", dur,
        { |exitCode|                        // scsynth's exit status: 0 is a clean finish
            try {
                File.delete(oscPath);
                if(exitCode == 0) { cond.unhang } {
                    finish.(1, "SCSYNTH_EXIT % : % failed (139 is a segmentation fault)".format(exitCode, name));
                };
            } { |error| finish.(1, "ERROR after rendering %: %".format(name, error.errorString)) };
        });
    cond.hang;
    manifest.write(name ++ "\t" ++ dur.asString ++ "\n");
    count = count + 1;
};

// The renders run one after another in a Routine, which waits (cond.hang) while each scsynth works.
// The Routine runs after the try above has returned, so it has a try of its own.
Routine { {
    manifest = File(rawDir +/+ "manifest.txt", "w");
    [0.75, 1.0, 1.3].do { |f, i| renderOne.("furnace_heat%".format(i + 1), \fxFurnace, [\flow, f], 22) };
    8.do { |i|
        thisThread.randSeed = 400 + i;
        renderOne.("shear_%".format(i + 1), \fxShear,
            [\f0, 880 * rrand(0.97, 1.03), \cam, 110 * rrand(0.92, 1.08), \glass, rrand(0.6, 1.2), \amp, rrand(0.85, 1.0)], 0.9);
    };
    [0.5, 1.0, 1.6].do { |v, i| renderOne.("rollers_v%".format(i + 1), \fxRollers, [\speed, v], 9) };
    renderOne.("jam_grind", \fxGrind, [], 6.5);
    renderOne.("jam_stop", \fxStop, [], 2.6);
    manifest.close;
    finish.(0, "DONE % files in %".format(count, rawDir));
}.try { |error| error.reportError; finish.(1, "ERROR factory_bank.scd stopped: %".format(error.errorString)) };
}.play(AppClock);
} { |error|
    error.reportError;
    finish.(1, "ERROR factory_bank.scd stopped: %".format(error.errorString));
};
)
