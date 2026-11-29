// solo.scd: render some of a piece's parts on their own, offline, to hear one instrument alone. No sound
// card is used and nothing plays.
//
// Usage, from the repository's top folder:
//
//     sclang tools/solo.scd synths/string-quartet.scd 'vn1,va' out.wav
//
// The second argument names the parts to keep, separated by commas, with no spaces: vn1 keeps the first
// violin, timpA,timpD both timpani. Quote a list with a comma, as above: PowerShell would otherwise split
// it into two arguments. A name that is not one of the piece's parts stops the script, and it
// prints the names the piece has. Without an output name the WAV is <piece>-<parts>.wav in the current folder.
// SC_RENDER_TIMEOUT (seconds, default 1800) sets the watchdog. On macOS sclang lives inside the app:
// /Applications/SuperCollider.app/Contents/MacOS/sclang
//
// How it works
//
// It works as tools/render.scd does: it reads the piece's setup block (from the first line that is just "("
// to the next line that is just ")"), runs it the way the IDE would, with a stand-in server so nothing boots,
// then renders through the string engine's own ~render. The difference is what it renders: a copy of the
// piece (~sqPiece) whose parts list holds only the named parts. Everything else about the piece stays: its
// tempo, its tuning, its master gain and above all its room, because the room is how the instrument is heard.
// A solo is quieter than the whole piece, since the master gain was set for everyone playing together.
// The notes keep their times, with one exception: the engine starts a piece's ritard (its slowing at the end)
// counting back from the end of its longest part, so if the parts you keep stop early, their last few beats slow
// sooner than they do in the whole piece.
//
// Only pieces built on the string engine have parts to choose from (they set ~sqPiece). bells-melody.scd,
// slendro-bars.scd, bells.scd and wind-chime.scd do not; render those whole with tools/render.scd.
//
// Exit status: 0 rendered and scsynth exited cleanly; 1 failed, including a render whose scsynth exited with
// an error (it prints SCSYNTH_EXIT n; 139 is a segmentation fault); 2 bad usage, an output that is not a .wav,
// an unknown part, or a piece that does not use the string engine (solo works only on engine pieces).
//
// Every check is an if/else with the rest of the work inside its else branch. In sclang 3.14.1, n.exit does not
// stop the script: it sets the exit status and stops the event loop, and the lines after it still run. So
// nothing may follow a call to finish, or a refused output path would still be deleted and rendered over.
//
// Seeing a crash. As in tools/render.scd: sclang tells a render's done function only the child's exit status,
// and reports a process killed by a signal as 0. So on macOS and Linux scsynth runs under a one-line POSIX
// shell, sh -c '"$0" "$@"; exit $?', which turns death by signal n into an exit status of 128 + n.
//
// History
//   2026-11-28  Created for the instrument audition page, audition.html (Claude, for Greg: "Include a student
//               audition html file for chrome they can run locally to browse the instruments").
//   2026-11-28  A non-.wav output is refused before anything else happens, and every check is an if/else, because
//               exit does not stop the script (a reviewer found tools/render.scd's .wav check falls through).
//   2026-11-28  An empty or non-numeric SC_RENDER_TIMEOUT now means the default, not a timeout of 0 s.
//   2026-11-28  The watchdog also stops the scsynth this script started (pkill on its score file, which
//               carries our process id): sclang exiting leaves its child running.
//   2026-11-28  Only the first finish counts: after a timeout, the stopped render must not print DONE.
//   2026-11-28  A missing piece file is reported as not found; the header gives the default output name.
//   2026-11-28  Without its arguments it prints only its usage. The usage example quotes its list of parts,
//               which PowerShell would otherwise split at the comma.
//   2026-11-29  The ritard note: the engine counts the ritard back from the end of the longest part.

(
var exiting = false, argv = thisProcess.argv, timeout = (if(("SC_RENDER_TIMEOUT".getenv ? "").asFloat > 0) { "SC_RENDER_TIMEOUT".getenv.asFloat } { 1800 });
var finish, piece, out, name, wanted, code, start, stop, block, setup, t0;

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
// The watchdog starts first, so nothing can leave sclang waiting forever.
// When the watchdog fires it also stops the scsynth this script started, which sclang would otherwise leave
// running: scsynth's command line names our score file, and every score file name ends _<our pid>_<n>.osc.
// (Windows has no pkill: end a leftover scsynth in Task Manager.)
fork { timeout.wait; if(thisProcess.platform.name != \windows) { ("pkill -f " ++ ("_" ++ thisProcess.pid ++ "_[0-9]+[.]osc").shellQuote).systemCmd }; finish.(1, "TIMEOUT after % s (any WAV it was writing is incomplete)".format(timeout)) };

try {
piece = argv[0] !? { |path| File.realpath(path) };
wanted = argv[1] !? { |list| list.split($,).reject(_.isEmpty).collect(_.asSymbol) };
if(piece.isNil or: { wanted.isNil or: { wanted.isEmpty } }) {
    finish.(2, if(argv[0].notNil and: { piece.isNil }) { "piece not found: %".format(argv[0]) } {
        "usage: sclang tools/solo.scd synths/<piece>.scd 'part1,part2' [out.wav]" });
} {
    name = piece.basename.splitext[0];
    out = (argv[2] ? (name ++ "-" ++ argv[1].replace(",", "-") ++ ".wav")).standardizePath;
    // A relative path is taken from the folder sclang was started in.
    if((out.beginsWith("/") or: { out.size > 1 and: { out[1] == $: } }).not) { out = File.getcwd +/+ out };
    // Refused before anything is read, deleted or written: only a .wav path is ever deleted below.
    if(out.toLower.endsWith(".wav").not) {
        finish.(2, "the output must be a .wav file, not %".format(out));
    } {
    // The setup block, found as tools/render.scd finds it (a Windows checkout may have CRLF line endings).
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
            // Called with scsynth's exit status when the render has finished.
            var done = { |exitCode|
                var took = (Main.elapsedTime - t0).round(0.1);
                if(exitCode == 0) {
                    finish.(0, "DONE % [%] -> % in % s".format(name, argv[1], out, took));
                } {
                    finish.(1, "SCSYNTH_EXIT % : % [%] failed after % s (139 is a segmentation fault)".format(exitCode, name, argv[1], took));
                };
            };
            var have, missing, solo;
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
            ~sqPiece = nil;                             // so a piece that sets none is caught below
            setup.value;
            case
            { ~sqPiece.isNil or: { ~render.isNil } } {
                finish.(2, "ERROR % is not a string-engine piece, so it has no parts to choose; use tools/render.scd".format(name));
            }
            {
                have = ~sqPiece[\parts].collect(_[\name]);
                missing = wanted.reject { |w| have.includes(w) };
                missing.notEmpty
            } {
                finish.(2, "ERROR % has no part named %. Its parts: %".format(name, missing.join(", "), have.join(",")));
            }
            {
                // A copy of the piece with only the named parts, in the piece's own order. The original is untouched.
                solo = ~sqPiece.copy;
                solo[\parts] = ~sqPiece[\parts].select { |p| wanted.includes(p[\name]) };
                if(File.exists(out)) { File.delete(out) };
                "SOLO % [%]: % of % parts".format(name, argv[1], solo[\parts].size, have.size).postln;
                ~render.(out, solo, nil, done);
            };
        };
    };
    };   // the .wav check
};
} { |error|
    error.reportError;
    finish.(1, "ERROR % stopped: %".format(name ? argv[0], error.errorString));
};
)
