// Canicas Locas: the marble sound bank. Renders every marble x surface pair, offline, to WAV.
//
//   marble hits or rolls on a ramp  -->  Hertz contact force (both materials)  -->  ramp plate modes  -->  sound
//                                   \->  the click the marble itself radiates while it is pushed
//
// Run it from a terminal, in the canicas-locas folder (on macOS sclang is
// /Applications/SuperCollider.app/Contents/MacOS/sclang):
//
//     sclang src/marble_bank.scd
//
// It writes raw 192 kHz float WAVs and a manifest.txt to raw/, beside src/, whatever folder you start it
// in. No sound card is used and nothing plays: every file is a separate non-real-time render by scsynth.
// It quits sclang when it is done, so it is not for the IDE. Exit status: 0 when every render finished
// cleanly; 1 when one failed (it prints SCSYNTH_EXIT n), when it ran past SC_RENDER_TIMEOUT seconds (600
// unless you set that environment variable), or when it stopped on an error.
// Then tools/finish.py levels, loops and converts them for Godot (48 kHz, 16-bit, mono):
//
//     python3 tools/finish.py raw out
//
// Keys follow the game's naming scheme:  <marble>_<surface>_<event>, event impact or roll.
// Marbles: glass, steel, plastic. Surfaces: glass, steel, wood, rubber, felt (the game's materials), plus pile:
// a bin of glass marbles, for marble-on-marble (a key the design has not named yet).
//
// THE PHYSICS (real, from textbook contact and plate theory)
//   Contact: Hertz. 1/E* = (1-nu1^2)/E1 + (1-nu2^2)/E2. Contact time T = 2.87 (m^2 / (R E*^2 v))^(1/5).
//     Soft pairs touch for longer, so they are darker: glass on steel touches ~50 us at 1 m/s (a bright click),
//     glass on rubber ~1.7 ms (a thud). The force is a raised-cosine (Hann) pulse of length T, aiming at the
//     impulse J = m v (1 + e); fmax uses Hertz's own sin^1.5 pulse's area factor (0.5564), so the impulse
//     delivered is about 10 % under J. The levelling in tools/finish.py makes that difference disappear. T grows with size (T ~ d), so a smaller marble is brighter: the honest part of
//     "smaller = higher".
//   Ramp: a simply supported plate, 0.60 x 0.15 m. Modes f_mn = (pi/2) sqrt(D/(rho h)) ((m/Lx)^2 + (n/Ly)^2),
//     D = E h^3 / (12 (1 - nu^2)). Each mode rings t60 = 2.2 / (eta f) (eta: the material's loss factor),
//     excited by sin(m pi x/Lx) sin(n pi y/Ly) at the strike point: a new strike point is a new variant.
//   Rolling: the same plate, driven by surface roughness under the contact (low-passed by the contact
//     itself), swelling once per turn of a slightly out-of-round marble: f_turn = v / (pi d).
//
// ASSUMED, NOT MEASURED (say so in class): the ramp's size and thickness; the loss factors; contact
// moduli of wood across the grain, of rubber and of felt; rubber and felt as linings over steel and
// wood plates; radiation as a simple rise below 1.5 kHz; the click's level against the ring; roughness.
//
// History
//   2026-11-24  Created for Canicas Locas (Greg: "sound should depend on the materials involved").
//   2026-11-28  For the student repository (Claude, for Greg). raw/ is found from the script's own folder
//               (File.realpath of src/..), so it lands beside src/ from any working directory.
//   2026-11-28  Each render's score file is named with the process id (thisProcess.pid) and deleted after
//               its render. Left unnamed, Score calls it temp_oscscore<n>, the same name in every sclang
//               process, and renders run side by side overwrite each other's scores.
//   2026-11-28  scsynth's exit status is checked: a failed render prints SCSYNTH_EXIT n and exits 1.
//   2026-11-28  A watchdog (SC_RENDER_TIMEOUT, 600 s) and a catch for errors: the script always exits by
//               itself, 1 on any failure, and only the first exit status counts. Run lines are from canicas-locas/.
//   2026-11-28  Each score frees its synth (/g_freeAll) at its last moment. Without it, stock SuperCollider
//               3.14.1 crashed at exit on 220 of the 276 renders, every one whose synth holds a DelayN (it
//               unloads its plugins before freeing synths still running); the audio was complete. Freeing
//               silences only the score's last 64-sample block (0.33 ms); every earlier sample is unchanged.
//   2026-11-28  Comments: the contact times recomputed (about 50 us glass on steel and 1.7 ms glass on
//               rubber, at 1 m/s); references to the game's private design document removed.
//   2026-11-28  scsynth runs under a one-line shell on macOS and Linux, so a crash reads as 139, not 0:
//               remove the /g_freeAll and 3.14.1 shows the crash (docs/os-lens.md, section 5).
//   2026-11-28  It prints RENDERING before the first render. The renders print nothing for about a minute,
//               and a file that does not parse prints nothing at all, so without that line the two looked
//               the same in a terminal.
//   2026-11-28  An empty or non-numeric SC_RENDER_TIMEOUT now means the default, not a timeout of 0 s.
//   2026-11-28  The watchdog also stops the scsynth this script started (pkill on its score file, which
//               carries our process id): sclang exiting leaves its child running.
//   2026-11-28  The action that runs when scsynth exits has its own try, like the film scripts'.
//   2026-11-28  The contact comment describes the pulse the code makes (a raised cosine) and its small
//               impulse offset; the sound is unchanged.
//   2026-11-28  The mode-reduction comment gives each plate's mode count: only the steel plate (bare or under
//               rubber) and glass have more than nModes, so wood (and felt over it) keeps all 38.
//   2026-11-28  RENDERING says "under a minute": the renders took 33-35 s on an Apple M4.
//   2026-11-28  The pile's click comment gives the gain the code applies (x 60, about 36 dB), not 26 dB.

(
var sr = 192000, here = thisProcess.nowExecutingPath, rawDir, manifest, nModes = 48;
var marbles, surfaces, hertzT, plateModes, renderOne, jobs = List.new, defImpact, defRoll, defTone, defCrack;
var d0 = 0.016;                         // rendered marble diameter, m; the game scales pitch around it
var speeds = [0.3, 1.0, 3.0];           // impact speeds, m/s (3 m/s is a drop of about 0.45 m)
var rollSpeeds = [0.15, 0.5, 1.5];      // rolling speeds, m/s
var nVariants = 4;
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
if(here.isNil) { Error("save marble_bank.scd and run it from a terminal: sclang src/marble_bank.scd").throw };
rawDir = File.realpath(here.dirname +/+ "..") +/+ "raw";
File.mkdir(rawDir);
"RENDERING the marble bank into % (under a minute; nothing more is printed until DONE)".format(rawDir).postln;

// Marbles: E (Pa), rho (kg/m^3), nu, bounce (from the game's material list).
marbles = (
    glass:   (e: 70e9,  rho: 2500, nu: 0.22, bounce: 0.60),
    steel:   (e: 200e9, rho: 7850, nu: 0.29, bounce: 0.80),
    plastic: (e: 3.2e9, rho: 1180, nu: 0.35, bounce: 0.50)   // acrylic
);

// Surfaces: what the marble touches (contact) and what rings (plate).
surfaces = (
    glass:  (ce: 70e9, cnu: 0.22, pe: 70e9,  pnu: 0.22, prho: 2500, h: 0.004,  eta: 0.002, bounce: 0.60),
    steel:  (ce: 200e9, cnu: 0.29, pe: 200e9, pnu: 0.29, prho: 7850, h: 0.0015, eta: 0.003, bounce: 0.80),
    wood:   (ce: 1.0e9, cnu: 0.35, pe: 10e9,  pnu: 0.35, prho: 500,  h: 0.012,  eta: 0.015, bounce: 0.40),
    rubber: (ce: 5e6,   cnu: 0.49, pe: 200e9, pnu: 0.29, prho: 7850, h: 0.0015, eta: 0.05,  bounce: 0.75),
    felt:   (ce: 1e6,   cnu: 0.30, pe: 10e9,  pnu: 0.35, prho: 500,  h: 0.012,  eta: 0.08,  bounce: 0.10),
    pile:   (ce: 70e9,  cnu: 0.22, pile: true, bounce: 0.60)
);

hertzT = { |mb, sf, v, d|
    var a = d / 2, m = mb[\rho] * 4 / 3 * pi * a.cubed, estar, rEff = a, mEff = m;
    estar = 1 / (((1 - mb[\nu].squared) / mb[\e]) + ((1 - sf[\cnu].squared) / sf[\ce]));
    if (sf[\pile] == true) { rEff = a / 2; mEff = m * (2500 * 4 / 3 * pi * a.cubed) / (m + (2500 * 4 / 3 * pi * a.cubed)) };
    (t: 2.87 * ((mEff.squared / (rEff * estar.squared * v)) ** 0.2), m: m)
};

plateModes = { |sf, x, y|
    var lx = 0.60, ly = 0.15, dRig = sf[\pe] * sf[\h].cubed / (12 * (1 - sf[\pnu].squared));
    var k = pi / 2 * (dRig / (sf[\prho] * sf[\h])).sqrt, list = List.new, mModal = sf[\prho] * sf[\h] * lx * ly / 4;
    (1..80).do { |m| (1..20).do { |n|
        var f = k * ((m / lx).squared + (n / ly).squared);
        if (f < 18000) { list.add([f, (sin(m * pi * x) * sin(n * pi * y)), 2.2 / (sf[\eta] * f)]) };
    } };
    list = list.sort { |p, q| p[0] < q[0] };
    // Below 18 kHz the steel plate has 328 modes and glass 116; wood's 38 are all kept. Where there are more
    // than nModes, keep the lowest 12 as they are, then one mode per step in log frequency up to 18 kHz,
    // each standing for the modes around it: its level is raised by the square root of how many it
    // stands for (they add with random phases), at most 3x (assumed).
    if (list.size > nModes) {
        var low = list.keep(12), rest = list.drop(12), edges, picked = List.new;
        edges = Array.geom(nModes - 11, rest[0][0], (18000 / rest[0][0]) ** (1 / (nModes - 12)));
        (nModes - 12).do { |i|
            var band = rest.select { |p| (p[0] >= edges[i]) and: { p[0] < edges[i + 1] } };
            if (band.size > 0) { var p = band.choose.copy; p[1] = p[1].sign * band.size.sqrt.min(3) * (p[1].abs.max(0.3)); picked.add(p) };
        };
        list = (low ++ picked);
        while { list.size < nModes } { list = list.add([1000, 0, 0.1]) };
    };
    // amplitude: response to the impulse over the modal mass, times a radiation rise below 1.5 kHz
    // (Ringz rings at about the height of the impulse that strikes it, at any frequency.)
    list.collect { |p| [p[0], p[1] / mModal * (p[0] / (p[0] + 1500)) , p[2].min(3.0)] }
};

SynthDef(\cmImpact, { |t = 4e-5, fmax = 100, click = 1e-9, pile = 0|
    var freqs = \freqs.ir(1000 ! nModes), amps = \amps.ir(0 ! nModes), t60s = \t60s.ir(0.1 ! nModes);
    var force = EnvGen.ar(Env([0, 1, 0], [t / 2, t / 2], \sin)) * fmax;
    var ring = Mix(Ringz.ar(force, freqs, t60s) * amps);
    // neighbours in a pile knock on: a few smaller, later clicks
    var knock = pile * Mix.fill(4, { |i| DelayN.ar(force, 0.06, Rand(0.004, 0.05)) * Rand(0.1, 0.4) });
    var clk = HPF.ar(Slope.ar(force + knock), 300) * click;
    Out.ar(0, LeakDC.ar(ring + clk));
}).add;

SynthDef(\cmRoll, { |fc = 5000, rough = 1, fturn = 20, bumps = 10, click = 1e-9, dur = 4|
    var freqs = \freqs.ir(1000 ! nModes), amps = \amps.ir(0 ! nModes), t60s = \t60s.ir(0.1 ! nModes);
    var turn = 1 + (0.35 * SinOsc.ar(fturn)) + (0.15 * SinOsc.ar(fturn * 2, 1));
    var force = LPF.ar(LPF.ar(WhiteNoise.ar, fc), fc) * rough * turn
        + (LPF.ar(Dust.ar(bumps), fc) * rough * 6);
    var ring = Mix(Ringz.ar(force, freqs, t60s) * amps);
    var env = EnvGen.ar(Env([0, 1, 1, 0], [0.05, dur - 0.1, 0.05]));
    Out.ar(0, LeakDC.ar(ring + (HPF.ar(Slope.ar(force), 300) * click)) * env);
}).add;

// DESIGNED CUES, not physics: the grade tone, perfect chime, crack and bubble. A glass shell's ring
// (thin-ring mode ratios n(n^2-1)/sqrt(n^2+1), n = 2..5, normalised), tuned in just intonation on D.
SynthDef(\cmTone, { |freq = 587.33, amp = 0.2, damp = 1, pulse = 0, lp = 18000|
    var ratios = [1, 2.828, 5.423, 8.770], decays = [1.4, 0.9, 0.55, 0.3] * damp;
    var exc = EnvGen.ar(Env.perc(0.0005, 0.004)) * PinkNoise.ar(0.3, 1);
    var bell = Mix(Ringz.ar(exc, freq * ratios, decays) * [1, 0.5, 0.25, 0.12]);
    // Greg's 6 Hz pulse: a copy 6 Hz higher, so the chime beats six times a second
    bell = bell + (pulse * Mix(Ringz.ar(exc, (freq + 6) * ratios, decays) * [1, 0.5, 0.25, 0.12]));
    Out.ar(0, LPF.ar(bell, lp) * amp * 0.01);
}).add;

SynthDef(\cmCrack, { |amp = 1, n = 6|
    var t = Env([0, 1, 0], [5e-6, 5e-6], \sin);
    var main = EnvGen.ar(t);
    var micro = Mix.fill(8, { |i| DelayN.ar(main, 0.25, Rand(0.01, 0.22) * (i + 1 / 8).sqrt) * Rand(0.05, 0.35) * (i < n) });
    var glass = Mix(Ringz.ar(main + micro, [2900, 5100, 7700, 11200] * Rand(0.95, 1.05), [0.05, 0.04, 0.03, 0.02]));
    Out.ar(0, (HPF.ar(main + micro, 1500) * 0.6 + (glass * 0.004)) * amp);
}).add;

renderOne = { |name, def, args, dur|
    var cond = Condition.new, path = rawDir +/+ name ++ ".wav";
    // Our own score file, named with the process id: left nil, Score names it temp_oscscore<n>, the same
    // name in every sclang process, and renders running side by side overwrite each other's.
    var oscPath = PathName.tmp +/+ "canicas_marble_%_%.osc".format(thisProcess.pid, UniqueID.next);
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
    // impacts and rolls, every pair
    marbles.keys.asArray.sort.do { |mk|
        surfaces.keys.asArray.sort.do { |sk|
            var mb = marbles[mk], sf = surfaces[sk], e = (mb[\bounce] * sf[\bounce]).sqrt;
            speeds.do { |v, vi|
                nVariants.do { |vr|
                    var h = hertzT.(mb, sf, v, d0), j = h[\m] * v * (1 + e), fmax = j / (0.5564 * h[\t]);
                    var modes, args, dur, name = "%_%_impact_v%_%".format(mk, sk, vi + 1, vr + 1);
                    // click radiated by the marble: its acceleration's rate, ~ dF/dt / m, times its size cubed
                    var click = 2.0e-4 * (d0 / 2).cubed / h[\m];
                    thisThread.randSeed = (mk ++ sk ++ vi ++ vr).hash;
                    if (sf[\pile] == true) {
                        args = [\t, h[\t], \fmax, fmax, \click, click * 60, \pile, 1,   // pile clink level: assumed (x 60, about 36 dB up, so a bin of marbles sits with the ramps; not measured)
                            \freqs, 1000 ! nModes, \amps, 0 ! nModes, \t60s, 0.01 ! nModes];
                        dur = 0.25;
                    } {
                        modes = plateModes.(sf, rrand(0.15, 0.85), rrand(0.2, 0.8));
                        args = [\t, h[\t], \fmax, fmax, \click, click, \pile, 0,
                            \freqs, modes.flop[0], \amps, modes.flop[1], \t60s, modes.flop[2]];
                        dur = (modes.flop[2].keep(6).maxItem * 0.8).clip(0.2, 1.6);
                    };
                    renderOne.(name, \cmImpact, args, dur);
                };
            };
            if (sf[\pile] != true) {
                rollSpeeds.do { |v, vi|
                    var h = hertzT.(mb, sf, 0.02, d0), fc = (0.5 / h[\t]).min(20000);
                    var modes = plateModes.(sf, 0.5, 0.45), name = "%_%_roll_v%".format(mk, sk, vi + 1);
                    var rough = 4e-3 * v.pow(1.2) * h[\m] / 0.00536;
                    renderOne.(name, \cmRoll, [\fc, fc, \rough, rough, \fturn, v / (pi * d0), \bumps, 25 * v,
                        \click, 2.0e-4 * (d0 / 2).cubed / h[\m], \dur, 4.5,
                        \freqs, modes.flop[0], \amps, modes.flop[1], \t60s, modes.flop[2]], 4.5);
                };
            };
        };
    };
    // designed cues
    [1, 5/4, 3/2, 5/3, 2].do { |r, i|                       // |d - 16 mm| = 1.0, 0.75, 0.5, 0.25, 0
        renderOne.("grade_tone_%".format(i + 1), \cmTone, [\freq, 587.33 * r], 2.0);
    };
    renderOne.("grade_perfect", \cmTone, [\freq, 1174.66, \pulse, 1, \amp, 0.25], 2.4);
    renderOne.("grade_perfect_fifth", \cmTone, [\freq, 1761.99, \pulse, 1, \amp, 0.12], 2.4);
    4.do { |i| thisThread.randSeed = 900 + i; renderOne.("crack_%".format(i + 1), \cmCrack, [\n, 4 + i], 0.4) };
    4.do { |i| renderOne.("bubble_%".format(i + 1), \cmTone, [\freq, 293.66 * [1, 9/8, 5/4, 4/3][i], \damp, 0.12, \lp, 1800, \amp, 0.6], 0.5) };
    manifest.close;
    finish.(0, "DONE % files in %".format(count, rawDir));
}.try { |error| error.reportError; finish.(1, "ERROR marble_bank.scd stopped: %".format(error.errorString)) };
}.play(AppClock);
} { |error|
    error.reportError;
    finish.(1, "ERROR marble_bank.scd stopped: %".format(error.errorString));
};
)
