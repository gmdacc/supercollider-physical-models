// render.scd: render one piece to a WAV file offline. No sound card is used and nothing plays.
//
// Usage, from the repository's top folder:
//
//     sclang tools/render.scd synths/string-quartet.scd string-quartet.wav
//
// On macOS sclang lives inside the app: /Applications/SuperCollider.app/Contents/MacOS/sclang
// tools/render_all.py runs this script for every piece and checks what comes out.
//
// How it works
//
// Every piece starts with one big ( ... ) block that sets it up; it is the block you run first in
// the IDE. This script reads that block, runs it the way the IDE would, then calls the piece's own
// render function. That function builds a Score, a list of time-stamped OSC commands, and hands it
// to a second program, scsynth, in non-real-time mode ("scsynth -N"). scsynth computes the audio as
// fast as the CPU allows, writes the WAV and exits. This script exits when scsynth has finished.
//
// A few pieces boot a real-time server at the end of their setup block, so they can be played
// live. Nothing here should make a sound, so the script swaps the default server (the interpreter
// variable s) for a stand-in whose waitForBoot does nothing.
//
// Exit status: 0 rendered and scsynth exited cleanly (for a live-only piece: compiled; for a library:
// loaded with the engine); 1 failed, including a render whose scsynth exited with an error (it prints SCSYNTH_EXIT n); 2 bad usage.
//
// Seeing a crash. sclang tells a render's done function only the child's exit status (WEXITSTATUS). A
// process killed by a signal, a segmentation fault for example, has no exit status, and sclang reports 0.
// So on macOS and Linux this script runs scsynth under a one-line POSIX shell, sh -c '"$0" "$@"; exit $?',
// which turns death by signal n into an ordinary exit status of 128 + n: a segfault becomes 139. The
// "; exit $?" matters: a shell given a single command may simply exec it, replacing itself, and the
// signal would be lost again. Windows has no signals; a crash there arrives as a large negative number
// (an NTSTATUS code). Rendering from the IDE with ~render.() does not use this script, so there a crash
// still reads as 0 and the render says "rendered" (unless a film score has already wrapped scsynth
// earlier in that IDE session; see film-scores/README.md).
//
// History
//   2026-11-28  Created for the student repository (Claude, for Greg).
//   2026-11-28  scsynth's exit status decides the result; Windows line endings are accepted; a render
//               function that never loaded is an error at once instead of a wait for the watchdog.
//   2026-11-28  scsynth runs under a POSIX shell so that a crash reaches done as 139 instead of 0; the output
//               must be a .wav (the script deletes an old one first).
//   2026-11-28  A third review found that n.exit does not stop the code that follows it: a refused output
//               path was still deleted and rendered over. Every check is now an if/else.
//   2026-11-28  bells and wind-chime render too (~renderBells, ~renderWind).
//   2026-11-28  An empty or non-numeric SC_RENDER_TIMEOUT now means the default, not a timeout of 0 s.
//   2026-11-28  The watchdog also stops the scsynth this script started (pkill on its score file, which
//               carries our process id): sclang exiting leaves its child running.
//   2026-11-28  Only the first finish counts: after a timeout, the stopped render must not print DONE.
//   2026-11-28  With no arguments it prints only its usage, not "piece not found: nil".
//   2026-11-29  The note on IDE renders mentions that a film score run earlier may have wrapped scsynth.
//   2026-11-29  The exit-status note: a library exits 0 only when the engine loads, not merely when it compiles.

(
var exiting = false, argv = thisProcess.argv, timeout = (if(("SC_RENDER_TIMEOUT".getenv ? "").asFloat > 0) { "SC_RENDER_TIMEOUT".getenv.asFloat } { 1800 });
var finish, piece, out, name, code, start, stop, block, setup, t0;
// Played live only, with no offline render. (bells and wind-chime were, until they got ~renderBells and
// ~renderWind on 2026-11-28.) Kept so a future live-only sketch is reported as LIVE-ONLY, which render_all.py
// counts as live rather than as a failed render.
var liveOnly = [];
// Loaded by string-engine.scd; on their own they play nothing.
var libraries = ["banjo", "chickens", "drum-kit", "mix", "pedal-steel", "ukulele", "string-engine"];

// Only the first finish counts. n.exit does not stop the code after it, so a render that the watchdog
// ended can still reach its own finish a moment later (its scsynth was just stopped): that must not
// print DONE or change the exit status.
finish = { |status, message|
    if(exiting.not) {
        exiting = true;
        message.postln;
        status.exit;
    };
};
// The watchdog starts first, so a render that hangs waiting (for scsynth, say) is ended. It is a Routine, and
// Routines take turns: a loop that never yields would starve it, and only render_all.py's own time limit,
// which stops the whole process from outside, would end that. Cooperative versus preemptive, in one line.
// When the watchdog fires it also stops the scsynth this script started, which sclang would otherwise leave
// running: scsynth's command line names our score file, and every score file name ends _<our pid>_<n>.osc.
// (Windows has no pkill: end a leftover scsynth in Task Manager.)
fork { timeout.wait; if(thisProcess.platform.name != \windows) { ("pkill -f " ++ ("_" ++ thisProcess.pid ++ "_[0-9]+[.]osc").shellQuote).systemCmd }; finish.(1, "TIMEOUT after % s (any WAV it was writing is incomplete)".format(timeout)) };

try {
piece = argv[0] !? { |path| File.realpath(path) };
if(piece.isNil) {
    finish.(2, if(argv[0].isNil) { "usage: sclang tools/render.scd synths/<piece>.scd [out.wav]" } { "piece not found: %   (usage: sclang tools/render.scd synths/<piece>.scd [out.wav])".format(argv[0]) });
} {
    name = piece.basename.splitext[0];
    out = (argv[1] ? (name ++ ".wav")).standardizePath;
    // A relative path is taken from the folder sclang was started in.
    if((out.beginsWith("/") or: { out.size > 1 and: { out[1] == $: } }).not) { out = File.getcwd +/+ out };
    // finish (n.exit) ends sclang only after the code running now returns, so nothing may follow it:
    // every check below is an if/else, with the rest of the work inside the else.
    if(out.toLower.endsWith(".wav").not) {
        finish.(2, "the output must be a .wav file, not %".format(out));   // and nothing is deleted
    } {
    // The setup block: from the first line that is just "(" to the next line that is just ")".
    // A Windows checkout may have CRLF line endings; the block markers below are found on LF.
    code = File.readAllString(piece).replace("\r\n", "\n");
    start = code.find("\n(\n");
    stop = start !? { code.find("\n)\n", offset: start + 1) };
    if(start.isNil or: { stop.isNil }) {
        finish.(1, "ERROR % has no ( ... ) setup block".format(name));
    } {
        block = code.copyRange(start + 1, stop + 2);
        setup = block.compile;                          // nil if it does not compile
        if(setup.isNil) {
            finish.(1, "ERROR % does not compile (the error is printed above)".format(name));
        } {
            "COMPILED %".format(name).postln;
            s = ();                                     // the stand-in server: nothing boots
            // scsynth under a POSIX shell, so a crash reaches us as 128 + the signal (see the top of the file).
            if(thisProcess.platform.name != \windows) {
                var program = Score.program;
                if(program.beginsWith("exec ")) { program = program.drop(5) };
                Score.program = "/bin/sh -c '\"$0\" \"$@\"; exit $?' " ++ program;
            };
            thisProcess.nowExecutingPath = piece;       // so the piece finds its neighbours, as in the IDE
            t0 = Main.elapsedTime;

            case
            { liveOnly.includesEqual(name) } {
                finish.(0, "LIVE-ONLY % compiles; play it in the IDE (it has no offline render)".format(name));
            }
            { libraries.includesEqual(name) } {
                // A library is checked by loading the engine, which loads every library.
                (piece.dirname +/+ "string-engine.scd").load;
                if(~sqDefs.isNil) {
                    finish.(1, "ERROR the engine did not load");
                } {
                    finish.(0, "LIBRARY % loaded with the engine: % SynthDefs built".format(name, ~sqDefs.size));
                };
            }
            {
                // Called with scsynth's exit status when the render has finished.
                var done = { |exitCode|
                    var took = (Main.elapsedTime - t0).round(0.1);
                    if(exitCode == 0) {
                        finish.(0, "DONE % -> % in % s".format(name, out, took));
                    } {
                        finish.(1, "SCSYNTH_EXIT % : % failed after % s (139 on macOS and Linux, or a large negative number on Windows, is a crash)".format(exitCode, name, took));
                    };
                };
                var renderer;
                setup.value;
                if(File.exists(out)) { File.delete(out) };
                // Each piece's own render function, called with its own argument order.
                renderer = case
                { name == "bells-melody" } { ~renderMelody !? { |f| { f.(nil, out, done) } } }
                { name == "slendro-bars" } { ~renderOmbak !? { |f| { f.(nil, out, done) } } }
                { name == "bells" } { ~renderBells !? { |f| { f.(out, done) } } }
                { name == "wind-chime" } { ~renderWind !? { |f| { f.(out, done) } } }
                { ~sqPiece.notNil } { ~render !? { |f| { f.(out, nil, nil, done) } } };
                if(renderer.isNil) {
                    finish.(1, "ERROR % set up nothing to render with (did the engine load?)".format(name));
                } {
                    renderer.value;
                };
            };
        };
    };
    };
};
} { |error|
    error.reportError;
    finish.(1, "ERROR % stopped: %".format(name ? argv[0], error.errorString));
};
)
