"""Write score.scd, the score of Baby Has Admin Rights, from the scene timing and film one's synths.

Usage, from anywhere:

    python3 make_score.py
    sclang score.scd

The first line rewrites score.scd beside this file; the second, run in this folder, renders it
(see ../README.md). On Windows type py for python3.

Episode two reuses the synth palette of The Unplanned Upgrade: it copies the SynthDef block of
../the-unplanned-upgrade/score.scd (from its "defs = [" line up to the line that sends the
SynthDefs) into the new score unchanged. scene-timing.json gives each scene's start and length
in seconds, from the film's edit at 24 frames per second; each scene was cut to fit its line of
dialogue. The dialogue itself is not in this repository.

score.scd is committed so you can read it, but this program is its source: edit this, then
run it again. Python 3.6 or newer; nothing outside the standard library.

History
  2026-11-26  Written for the film.
  2026-11-28  For the student repository (Claude, for Greg): paths relative to this file, timing
              from scene-timing.json (times only), and a portable header and tail for score.scd:
              the default scsynth, output in audio/, the score file named with the process id,
              sclang's exit status taken from scsynth's. The notes it writes are unchanged.
  2026-11-28  After a review, the header and tail it writes guard score.scd the way The Unplanned
              Upgrade's score is guarded: a try around the work and another in the render's action,
              only the first exit status counting, the watchdog on SystemClock, scsynth under a
              one-line shell on macOS and Linux, and a RENDERING line first. They are raw strings now,
              so their SuperCollider code reads as it will in score.scd. The usage lines' comments moved
              into the prose. The notes it writes are unchanged.
  2026-11-28  The header it writes credits the bell's source, wind-chime.scd (MIT), as the first film's does.
"""
from pathlib import Path
import json
ROOT=Path(__file__).resolve().parent
timing=json.loads((ROOT/'scene-timing.json').read_text())
scenes={s['id']:s for s in timing['scenes']}
old=(ROOT.parent/'the-unplanned-upgrade'/'score.scd').read_text()
defs=old[old.index('defs = ['):old.index('defs.do')]
events=[]
def add(t,name,**kwargs):
    params=', '.join('\\'+k+', '+str(v) for k,v in kwargs.items())
    events.append(f'add.({max(.01,t):.6f}, \\{name}, [{params}]);')
def at(ident,offset,name,**kwargs):add(scenes[ident]['start_seconds']+offset,name,**kwargs)
duration=timing['duration_seconds']
add(.01,'ugBed',dur=duration-.01,freq=130.81,amp=.009,rain=0)
for t,f in [(0.1,293.66),(.45,440.0),(.8,586.33),(1.5,349.23)]:add(t,'ugBell',freq=f,dur=1.5,amp=.065)
scale=[293.66*2**(c/1200) for c in [0,240,480,720,960]]
for s in timing['scenes']:
    i=s['index'];start=s['start_seconds'];length=s['duration_seconds']
    # A bouncy toy-box motif, with quieter space for the analog afternoon.
    quiet=i>=23
    offsets=[.18,1.0,2.0,3.0,4.25,5.15] if not quiet else [.3,2.3,4.5]
    for n,dt in enumerate(offsets):
        if dt+0.7>length:continue
        degree=[0,2,4,1,3,2][(n+i)%6]
        add(start+dt,'ugBell',freq=round(scale[degree]*(.5 if n%2 else 1),3),dur=1.1 if not quiet else 1.7,amp=.04 if not quiet else .025,pan=[-.35,.2,.4][n%3])
    if i<23:
        for n,dt in enumerate([.18,1.75,3.4,4.9]):
            if dt+.5<length:add(start+dt,'ugPluck',freq=[73.415,110.0,91.7,110.0][(n+i)%4],dur=.65,amp=.18,seed=7000+i*10+n,pan=(-.15 if n%2 else .15))
    if 17<=i<=22 or i>=28:
        add(start,'ugBed',dur=length,freq=55 if i<28 else 46.25,amp=.035 if i<28 else .06,rain=0,seed=8000+i)
    if i in [15,16]:
        for n in range(10):add(start+.2+n*.5,'ugPluck',freq=[73.4,110,146.8,110][n%4],dur=.32,amp=.22,seed=8200+i*20+n)

# Small physical cues. (The film's mix lowered every bus under the dialogue; ../music_mix.py does not.)
at('first-word',scenes['first-word']['duration_seconds']-.45,'ugTone',freq=660,end=880,dur=.2,amp=.035)
for dt in [.8,3.7,5.0]:at('quiet-breakfast',dt,'ugBell',out=4,freq=900,dur=.13,amp=.02)
at('tiny-admin',1.9,'ugTone',freq=440,end=880,dur=.3,amp=.04)
at('pancake-tower',2.7,'ugServo',freq=140,dur=.7,amp=.075)
for dt in [1.1,3.5,4.7]:at('orbital-toast',dt,'ugSoftNoise',dur=.7,amp=.035,cutoff=1800,pan=-.4 if dt<3 else .4)
at('toast-face',2.2,'ugSoftNoise',dur=.12,amp=.05,cutoff=900)
for dt in [1.2,3.8]:at('spare-hand',dt,'ugServo',freq=300,dur=.35,amp=.08)
at('helpful-mode',.12,'ugTone',freq=660,end=990,dur=.23,amp=.045)
for dt in [1.7,2.8,4.1,5.2]:at('laundry-lift',dt,'ugSoftNoise',dur=.55,amp=.05,cutoff=1400,pan=-.3 if dt<3 else .3)
for dt in [2.1,4.4]:at('fitted-sheet',dt,'ugSoftNoise',dur=.65,amp=.055,cutoff=1100)
for dt in [1.5,2.6,4.2]:at('teddy-support',dt,'ugSoftNoise',dur=.13,amp=.04,cutoff=750)
for ident in ['vacuum-parade','higher-ground']:
    at(ident,.4,'ugServo',freq=140,dur=2.0,amp=.06,pan=-.4)
    at(ident,3.2,'ugServo',freq=190,dur=2.0,amp=.05,pan=.4)
for dt in [1.1,3.4,5.4]:at('sock-arms',dt,'ugServo',freq=290,dur=.3,amp=.06)
at('insurance-photo',70/121*scenes['insurance-photo']['duration_seconds'],'ugSoftNoise',dur=.12,amp=.08,cutoff=7000)
for ident in ['furniture-dance','dance-subscription']:
    for n in range(8):at(ident,.6+n*.65,'ugSoftNoise',dur=.1,amp=.05,cutoff=800,pan=(-.35 if n%2 else .35),seed=9000+n)
at('unplugging',2.1,'ugSoftNoise',dur=.09,amp=.08,cutoff=1600)
at('wireless-panic',4.6,'ugTone',freq=440,end=660,dur=.25,amp=.05)
at('enthusiastic-participation',4.8,'ugTone',freq=880,end=880,dur=.3,amp=.04)
at('block-command',2.1,'ugBell',out=4,freq=700,dur=.08,amp=.05)
at('block-command',3.8,'ugTone',freq=550,end=880,dur=.22,amp=.04)
for ident in ['adult-permissions','premium-parenting']:at(ident,2.4,'ugSoftNoise',dur=.6,amp=.04,cutoff=1400)
for ident in ['wooden-rattle','offline-delight']:
    for base in [1.2,3.0,4.8]:
        for n in range(4):at(ident,base+n*.07,'ugSoftNoise',dur=.05,amp=.035,cutoff=2100,seed=10100+n)
at('cardboard-castle',2.7,'ugSoftNoise',dur=.3,amp=.065,cutoff=850)
at('floor-picnic',4.8,'ugBell',out=4,freq=720,dur=.15,amp=.025)
at('responsible-adults',2.6,'ugTone',freq=660,end=160,dur=.75,amp=.035)
at('secret-invitation',4.7,'ugTone',freq=440,end=880,dur=.22,amp=.035)
for n,dt in enumerate([.8,1.7,2.6,3.5,4.4,5.3]):at('neighborhood-pairing',dt,'ugTone',freq=440+110*n,end=440+110*n,dur=.25,amp=.025,pan=-.7+n*.28)
ending=duration-4
add(ending+.15,'ugBell',freq=293.66,dur=2.9,amp=.05)
add(ending+.55,'ugBell',freq=293.66*1.03,dur=2.5,amp=.045)
add(ending,'ugBed',dur=4,freq=46.25,amp=.04,rain=0)
# The header and tail are raw strings, so the SuperCollider code in them reads exactly as it will
# in score.scd: \ScIDE, \c_set and the shell wrapper's \" need no doubled backslashes.
header=r'''// Baby Has Admin Rights: the film's original score, rendered offline by SuperCollider.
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
var here=thisProcess.nowExecutingPath, root, duration=DURATION;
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
'''.replace('DURATION', f'{duration:.9f}')
tail=r'''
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
'''
(ROOT/'score.scd').write_text(header+defs+'''defs.do { |def| events.add([0.0,[\\d_recv,def.asBytes]]) };
add={ |time,name,args| noteID=noteID+1;events.add([time.max(0.01),[\\s_new,name,noteID,0,0]++args]); };
'''+ '\n'.join(events)+tail)
print('Score written:',len(events),'events,',duration,'seconds')
