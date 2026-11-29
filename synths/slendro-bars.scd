// "Ombak": a piece for paired bars in slendro.
//
// An original piece in the manner of a gamelan: a core melody (balungan) in 16-beat cycles,
// a faster part that doubles it (peking), two players who interlock (kotekan), and low bars
// that mark the cycle where a gamelan has gongs. Every instrument is a pair of bars tuned a
// few Hz apart, so each pair beats: the shimmer gamelans call ombak ("wave"). The beat
// rate is set in Hz, so an instrument beats at the same rate on its high and low notes, as in
// Balinese tuning practice; from instrument to instrument it rises with register, from 1.5 Hz on
// the gong to 6 Hz on the high bars.
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return.
//      It boots the server if needed. The Post window should end with "slendro-bars ready".
//   2. Run ~ombak.(); in the "Try it" section. It lasts about a minute and 40 seconds.
//      ~renderOmbak.() writes it to ~/Desktop/slendro-bars.wav instead, faster than real time.
//   Cmd-. (Cmd-period) stops it; the reverb comes back on its own.
//
// The form, as the Post window names it while it plays:
//   buka            the core melody's last phrase alone; the gong brings everyone in
//   A, slow         the cycle at 60 BPM, with the peking doubling it
//   A, quickening   60 -> 88 BPM
//   B, kotekan x2   96 BPM, higher; two players interlock instead of the peking
//   A, settling     88 -> 64 BPM
//   A, ending       60 -> 38 BPM, closing on a deep gong that rings out
//
// Notation: cipher numbers, as in Javanese gamelan. Slendro has five notes, 1 2 3 5 6.
// "6-" is the low 6 and "1+" the high 1; "." would be a rest.
//
// Physics, as in the other files here: the bars are free-free beams (partials 1, 2.756, 5.404,
// 8.933, 13.34, 18.64), higher modes die faster (decay ~ frequency^-0.8, assumed), and partials
// at or above 0.45 x the sample rate are muted (DMV-026). The two bars of a pair are tuned
// ombak Hz apart in their fundamentals, so each higher partial beats faster, in proportion,
// as two real bars do. Damping (the player's hand stopping the last bar as the next is
// struck) takes 60 ms. The slendro here is idealised: five equal 240-cent steps by default.
// Real gamelan sets are each tuned their own way.
//
// History
//   2026-11-04  Created, after Greg: "I really like slendro".
//   2026-11-04  Kotekan players side by side (were hard left/right) and shorter-ringing, so the
//               interlock fuses into one line; Greg heard three lines in the fast part.
//   2026-11-04  Mix pass (Greg: "Do a mix pass on all our pieces. Make sure things are panned in
//               stereo and each instrument is EQ'ed so the frequency spectrum isn't muddy"): a
//               balanced stereo layout (six of seven voices had sat at 0 to +0.35), each voice
//               EQ'd through mix.scd, and the reverb fed only above 250 Hz.
//   2026-11-04  ~renderOmbak, to a file (Greg: "add a render command to selendro-bars.scd"). The piece
//               is now a list of timed events (~ombakEvents) that live play and the render share, and
//               the SynthDefs are made before the server boots.
//   2026-11-28  ~renderOmbak takes done, called when the render has finished, so tools/render.scd
//               can wait for it, and its score file carries the process id, so renders can run side by side
//               (string-engine.scd has the story); done gets scsynth's exit status. The audio is unchanged.
//   2026-11-28  The header gives the length the render measures (1:40), not "about a minute and a half".
//   2026-11-29  The header's beat-rate sentence: the same within an instrument, rising with register across them.

(
// The mixing desk's equaliser (mix.scd), beside this file.
var mixFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "mix.scd" }.detect { |path| File.exists(path) };
var barRoots = [4.730041, 7.853205, 10.995608, 14.137165, 17.278760, 20.420352];
var barRatios = (barRoots / barRoots[0]).squared;
// Cipher number -> scale degree: 1 2 3 5 6 -> 0 1 2 3 4.
var degreeOf = [nil, 0, 1, 2, nil, 3, 4];
// "6-" -> low octave, "1+" -> high octave, "." -> rest (nil). A note is a step: octave * 5 + degree.
var parse = { |str|
    str.split($ ).reject(_.isEmpty).collect { |tok|
        var octave = 0;
        if(tok.last == $-) { octave = -1 };
        if(tok.last == $+) { octave = 1 };
        if(tok == ".") { nil } { (5 * octave) + degreeOf[tok[0].digit] }
    }
};
// The cycles. Each is 16 beats, four phrases of four; the 4th, 8th, 12th and 16th notes are
// the goals the cycle is built around.
var a    = "6- 1 2 1   3 2 1 6-   1 2 3 5   6 5 3 2";
var b    = "5 6 1+ 6   5 3 5 6   1+ 6 5 3   5 3 2 1";
var aEnd = "6- 1 2 1   3 2 1 6-   1 2 3 5   3 2 1 6-";
var sections = [
    (name: "buka", bal: "6 5 3 2", from: 56, to: 60, buka: true),
    (name: "A, slow", bal: a, from: 60, to: 60, elab: \peking),
    (name: "A, quickening", bal: a, from: 60, to: 88, elab: \peking),
    (name: "B, kotekan", bal: b, from: 96, to: 96, elab: \kotekan),
    (name: "B, kotekan", bal: b, from: 96, to: 96, elab: \kotekan),
    (name: "A, settling", bal: a, from: 88, to: 64, elab: \peking),
    (name: "A, ending", bal: aEnd, from: 60, to: 38, elab: \peking)
];

if(mixFile.isNil) { "mix.scd not found beside slendro-bars.scd".error } { mixFile.load };

// Tunings: the five notes in cents above 1. Add your own: ~gTunings[\mine] = [0, 230, 470, 710, 950].
~gTunings = (
    slendro:  [0, 240, 480, 720, 960],                                          // equal steps
    septimal: [1, 8/7, 21/16, 3/2, 12/7].collect { |q| q.ratiomidi * 100 }      // a just slendro
);
~gTuning = \slendro;
~gBase = 293.66;                 // the note 1 of the core melody: D4
~beating = 1;                    // scales every pair's beat rate: 0 = pairs in unison, 2 = twice as fast

// The instruments: register (octaves from the core melody), the pair's beat in Hz, how long a
// bar rings (seconds to -60 dB), colour (dB per octave across the partials), level, place, and
// whether the player damps it. eq: its settings on the mixing desk (mix.scd). The stereo layout
// balances left and right (balungan and kempul left, kenong and the high bars right, the gong in
// the middle), with the two kotekan players side by side. The low bars ring for seconds and their
// upper partials, the gong's above all, pile up in the low mids on the balungan: each gives way a
// little there, and the high bars get some sparkle.
~gamelanVoices = (
    balungan: (octave: 0,  ombak: 4.5, ring: 3.5, color: -3.0, amp: 0.10, pan: -0.2,  spread: 0.15, damped: true,
               eq: (lowCut: 200, mudFreq: 280, mudGain: -2, mudQ: 0.8)),
    peking:   (octave: 1,  ombak: 6.0, ring: 1.6, color: -2.0, amp: 0.06, pan: 0.4,   spread: 0.10, damped: true,
               eq: (lowCut: 400, presFreq: 3000, presGain: 2)),
    // The two kotekan players sit side by side, so their notes fuse into one fast line.
    polos:    (octave: 1,  ombak: 6.0, ring: 0.9, color: -2.0, amp: 0.05, pan: 0.2,   spread: 0.05, damped: true,
               eq: (lowCut: 400, presFreq: 3000, presGain: 2)),
    sangsih:  (octave: 1,  ombak: 6.0, ring: 0.9, color: -2.0, amp: 0.05, pan: 0.32,  spread: 0.05, damped: true,
               eq: (lowCut: 400, presFreq: 3000, presGain: 2)),
    kenong:   (octave: -1, ombak: 3.0, ring: 5.0, color: -4.5, amp: 0.08, pan: 0.45,  spread: 0.20, damped: false,
               eq: (lowCut: 100, mudFreq: 420, mudGain: -2)),
    kempul:   (octave: -1, ombak: 2.5, ring: 4.0, color: -6.0, amp: 0.06, pan: -0.45, spread: 0.20, damped: false,
               eq: (lowCut: 110, mudFreq: 450, mudGain: -2)),
    gong:     (octave: -2, ombak: 1.5, ring: 12,  color: -6.0, amp: 0.16, pan: 0.0,   spread: 0.30, damped: false,
               eq: (lowCut: 40, mudFreq: 250, mudGain: -3, mudQ: 0.8))
);
~gLast = ();                     // each damped voice's last bar, and when it stops ringing

// One strike's arguments for \gBar: an instrument on a step (octave * 5 + degree), into bus out.
~gArgs = { |voice, step, strength, out|
    var v = ~gamelanVoices[voice];
    var cents = ~gTunings[~gTuning];
    var deg = step % 5;
    var oct = ((step - deg) / 5) + v[\octave];
    var freq = ~gBase * (2 ** ((cents[deg] / 1200) + oct));
    [out: out, freq: freq, ombak: v[\ombak] * ~beating,
        amp: v[\amp] * strength * rrand(0.93, 1.07), ring: v[\ring], color: v[\color],
        pan: v[\pan], spread: v[\spread]] ++ ~mixArgs.(v[\eq])
};
// Strike one instrument on a step, damping its last bar if it still rings.
~gHit = { |voice, step, strength = 1|
    var v = ~gamelanVoices[voice];
    var now = thisThread.seconds;
    var prev = ~gLast[voice];
    var damp = if(v[\damped] and: { prev.notNil and: { prev[1] > now } }) { prev[0] } { nil };
    var args = ~gArgs.(voice, step, strength, ~gBus.index);
    ~gLast[voice] = [~gSound.(args, damp, rrand(0, 0.008)), now + v[\ring] - 0.05];
};
// Send one strike (and the damping of the last bar) to the server, delay seconds late.
~gSound = { |args, damp, delay|
    var bar;
    s.makeBundle(s.latency + delay, { damp !? { damp.set(\gate, 0) }; bar = Synth(\gBar, args) });
    bar
};

// The piece, as a list of events in seconds from the start: strikes (time, voice, step, strength)
// and lines for the Post window (time, post). ~ombak plays it; ~renderOmbak writes it to a file.
~ombakEvents = {
    var t = 0, events = [];
    sections.do { |sec, si|
        var notes = parse.(sec[\bal]);
        var n = notes.size;
        events = events.add((time: t, post: "  % (% -> % BPM)".format(sec[\name], sec[\from], sec[\to])));
        n.do { |i|
            var bpm = if(n > 1) { sec[\from] + ((sec[\to] - sec[\from]) * (i / (n - 1))) } { sec[\from] };
            var beat = 60 / bpm;
            var step = notes[i];
            var after = notes[i + 1] ?? { sections[si + 1] !? { parse.(sections[si + 1][\bal])[0] } };
            var beatNo = i + 1;
            var strength = bpm.linlin(38, 100, 0.8, 1.15);   // faster is louder, as in gamelan
            var hits = [];                                     // [quarter of the beat, voice, step]
            step !? {
                hits = hits.add([0, \balungan, step]);
                switch(sec[\elab],
                    \peking, { hits = hits ++ [[0, \peking, step], [2, \peking, step]] },
                    \kotekan, {
                        // Polos holds the melody note; sangsih plays above it, then leans toward
                        // the next note. Together they make one line, four notes to the beat.
                        var toward = step + ((after ? step) - step).sign;
                        hits = hits ++ [[0, \polos, step], [1, \sangsih, step + 1],
                            [2, \polos, step], [3, \sangsih, toward]];
                    }
                );
                if(sec[\buka] != true) {
                    if([4, 8, 12, 16].includes(beatNo)) { hits = hits.add([0, \kenong, step]) };
                    if([6, 10, 14].includes(beatNo)) { hits = hits.add([0, \kempul, step]) };
                };
                if(beatNo == n) { hits = hits.add([0, \gong, step]) };
            };
            4.do { |k|
                hits.select { |h| h[0] == k }.do { |h|
                    events = events.add((time: t, voice: h[1], step: h[2], strength: strength));
                };
                t = t + (beat / 4);
            };
        };
    };
    events.add((time: t + 10, post: "Ombak: fine"))         // after the last gong has rung a while
};

// Play the events in time. It waits as it goes, so it runs inside a Routine; ~ombak does that.
~playOmbak = {
    var last = 0;
    "Ombak, in % (% cents), beating x%".format(~gTuning, ~gTunings[~gTuning].round(1).asInteger, ~beating).postln;
    ~ombakEvents.().do { |e|
        if(e[\time] > last) { (e[\time] - last).wait; last = e[\time] };
        e[\post] !? { |text| text.postln };
        e[\voice] !? { |voice| ~gHit.(voice, e[\step], e[\strength]) };
    };
};

~ombak = { |tuning|
    tuning !? { ~gTuning = tuning };
    ~stopOmbak.();                  // one performance at a time
    ~gLast = ();
    ~gRoutine = Routine { ~playOmbak.() }.play;
};
~stopOmbak = { ~gRoutine !? { ~gRoutine.stop }; ~gRoutine = nil };   // bars already struck ring out

// ~renderOmbak.() writes the piece to ~/Desktop/slendro-bars.wav, faster than real time, with
// nothing sounding. A tuning other than equal slendro is added to the name: ~renderOmbak.(\septimal)
// writes ~/Desktop/slendro-bars-septimal.wav. ~renderOmbak.(nil, "~/mine.wav") names the file itself.
// done, a function, is called with scsynth's exit status when the render has finished, as with the engine's ~render.
// The same strikes, damping and reverb as live; the file ends once the last gong and the reverb's
// tail have died away.
~renderOmbak = { |tuning, path, done|
    var bus = 2;                    // the first private bus in a render with 2 outputs and no inputs
    var node = 2000, last = (), strikes = [], end = 0, score, options;
    tuning !? { ~gTuning = tuning };
    path = path ? ("~/Desktop/slendro-bars" ++ (if(~gTuning == \slendro) { "" } { "-" ++ ~gTuning }) ++ ".wav");
    ~ombakEvents.().do { |e|
        e[\voice] !? { |voice|
            var v = ~gamelanVoices[voice], prev = last[voice];
            var msgs = [[\s_new, \gBar, node, 0, 0] ++ ~gArgs.(voice, e[\step], e[\strength], bus)];
            if(v[\damped] and: { prev.notNil and: { prev[1] > e[\time] } }) {
                msgs = [[\n_set, prev[0], \gate, 0]] ++ msgs;
            };
            strikes = strikes.add([e[\time] + rrand(0, 0.008)] ++ msgs);
            last[voice] = [node, e[\time] + v[\ring] - 0.05];
            end = end.max(e[\time] + v[\ring]);
            node = node + 1;
        };
    };
    end = end + 3;                  // the reverb's tail
    score = ~gDefs.collect { |def| [0, [\d_recv, def.asBytes]] }
        ++ [[0, [\s_new, \gVerb, 1000, 1, 0, \in, bus, \out, 0]]]     // after the bars
        ++ strikes.sort { |p, q| p[0] < q[0] }
        ++ [[end - 0.01, [\g_freeAll, 0]], [end, [\c_set, 0, 0]]];   // nothing left running at the end
    options = ServerOptions.new.numInputBusChannels_(0).numOutputBusChannels_(2);
    "rendering Ombak in % to %".format(~gTuning, path).postln;
    Score(score).recordNRT(PathName.tmp +/+ "score_%_%.osc".format(thisProcess.pid, UniqueID.next), path.standardizePath, nil, 44100, "WAV", "int24", options,
        duration: end + 0.1, action: { |exitCode|            // scsynth's exit status: 0 is a clean finish
        if(exitCode == 0) { "rendered %".format(path).postln }
            { "render FAILED: scsynth exited with % (139 is a crash); % may be incomplete".format(exitCode, path).error };
        done.value(exitCode) });
};

// The two SynthDefs. They are made here, before the server boots, so ~renderOmbak can use them.
~gDefs = [
    // A pair of bars, ombak Hz apart, panned a little apart. gate 0 damps it.
    SynthDef(\gBar, { |out = 0, freq = 440, ombak = 5, amp = 0.1, ring = 3, color = -3,
                      pan = 0, spread = 0.15, gate = 1, damp = 0.06|
        var gains = barRatios.collect { |q| q ** (color / 6.0206) };
        var t60 = barRatios.collect { |q| ring * (q ** -0.8) };
        var bar = { |f|
            Mix.fill(barRatios.size, { |n|
                var fn = f * barRatios[n];
                SinOsc.ar(fn, Rand(0, 2pi), gains[n])
                    * EnvGen.ar(Env([0.0001, 1, 0.001], [0.0005, t60[n]], \exp))
                    * (fn < (SampleRate.ir * 0.45))              // mute what would alias
            })
        };
        var pair = ~mixEQ.(Pan2.ar(bar.(freq), pan - spread) + Pan2.ar(bar.(freq + ombak), pan + spread));
        var hand = EnvGen.kr(Env.asr(0, 1, damp), gate, doneAction: Done.freeSelf);
        Line.kr(0, 0, ring, doneAction: Done.freeSelf);          // gone once the fundamental is
        Out.ar(out, pair / gains.sum * 0.5 * amp * hand);
    }),

    // An open pavilion: some air, not a hall. It hears only what is above lowCut, so the low bars'
    // long rings do not cloud it; dry and wet are mixed as FreeVerb2 would (it is linear in mix).
    SynthDef(\gVerb, { |in = 0, out = 0, mix = 0.22, room = 0.75, damp = 0.45, lowCut = 250|
        var sig = In.ar(in, 2);
        var wet = FreeVerb2.ar(*HPF.ar(sig, lowCut) ++ [1, room, damp]);
        Out.ar(out, (sig * (1 - mix)) + (wet * mix));
    })
];

s.waitForBoot {
    ~gDefs.do(_.add);
    s.sync;

    // Running this block again replaces the old reverb, bus and hooks.
    ~gVerb !? { ~gVerb.free };
    ~gBus !? { ~gBus.free };
    ~gTree !? { ServerTree.remove(~gTree) };
    ~gCmd !? { CmdPeriod.remove(~gCmd) };
    ~gBus = Bus.audio(s, 2);
    ~gTree = { ~gVerb = Synth.tail(nil, \gVerb, [in: ~gBus, out: 0]) };
    ~gTree.value;
    ServerTree.add(~gTree);                   // Cmd-. frees every node; this brings the reverb back
    ~gCmd = { ~gLast = () };                   // and forgets the bars it freed
    CmdPeriod.add(~gCmd);

    "slendro-bars ready".postln;
};
)

// ---- Try it: one line at a time ------------------------------------------------------

~ombak.();                               // the piece, in equal slendro
~ombak.(\septimal);                      // in a just slendro: 1/1 8/7 21/16 3/2 12/7
~beating = 0; ~ombak.();                 // the pairs in unison: no shimmer, for comparison
~beating = 2; ~ombak.();                 // twice the beating
~beating = 1;                            // back to normal
~ombak.(\slendro);                       // back to equal slendro
~stopOmbak.();

~renderOmbak.();                         // to ~/Desktop/slendro-bars.wav instead, faster than real time
~renderOmbak.(\septimal);                // in a just slendro, to ~/Desktop/slendro-bars-septimal.wav
~gTuning = \slendro;                     // back to equal slendro: a tuning given to either stays

// The kotekan: two players, one line. Spread them apart and it falls into two lines again.
~gamelanVoices[\polos][\pan] = -0.45; ~gamelanVoices[\sangsih][\pan] = 0.45; ~ombak.();   // apart
~gamelanVoices[\polos][\pan] = 0.2; ~gamelanVoices[\sangsih][\pan] = 0.32;                  // together again

~gHit.(\gong, -1);                       // one gong by hand (on low 6)
~gVerb.set(\mix, 0.35, \room, 0.9);      // a bigger space
~gVerb.set(\mix, 0.22, \room, 0.75);     // back to the default
