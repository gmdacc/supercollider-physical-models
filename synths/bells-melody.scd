// Bells melody: a performance on struck bars, through a chorus and then a reverb.
//
//   bars --> chorus --> reverb --> speakers
//
// To use it in the SuperCollider IDE:
//   1. Click anywhere inside the big ( ... ) block below and press Cmd-Return.
//      It boots the server if needed. The Post window should end with "bells-melody ready".
//   2. Run ~melody.(); in the "Try it" section (cursor on the line, Shift-Return).
//      ~renderMelody.() writes it to ~/Desktop/bells-melody.wav instead, faster than real time.
//   Cmd-. (Cmd-period) stops all sound; the chorus and reverb come back on their own.
//
// The bars are the free-free beam partials of synths/bells.scd and the C engine
// (src/partials.c). Partials at or above 0.45 x the sample rate are muted (DMV-026: partials
// below Nyquist only, so nothing aliases).
//
// Chorus: the C engine's dmv_chorus (src/chorus.c, include/dmv/chorus.h) as an effect stage.
// Each copy is the whole sound shifted up by a fixed number of Hz (FreqShift), so it beats
// against every partial at exactly that rate. Levels keep the energy constant, as in the
// engine: the original at sqrt(1 - mix), each copy at sqrt(mix / copies).
//   - Defaults follow the engine (beat 3 Hz, mix 0.5), except for the copies: three, with
//     beats 1.5, 3 and 4.5 Hz. The engine's default is one copy, and its default spread of
//     3 Hz would put one of three copies at 0 Hz, which does not beat.
//   - One shift on the mixed sound makes all partials of a copy beat together: the engine's
//     "in step" pulse. The engine's default "out of step" shimmer gives every partial its own
//     random phase, which needs the chorus inside the additive synth, not after it.
//
// Reverb: FreeVerb2 after the chorus, as an insert with its own dry/wet mix.
//
// History
//   2026-11-04  Created: the bar melody moved here from bells.scd; chorus, then reverb.
//   2026-11-04  Tunings: the melody is in scale degrees; ~tunings holds seven-note scales in
//               cents (5-limit just is the default); ~melody.(\name), ~compare.().
//   2026-11-04  Counter-melody: a lower line on darker bars, on the melody's clock; ~withCounter.
//   2026-11-04  Mix pass (Greg: "Do a mix pass on all our pieces..."): the counter-melody further
//               left and the melody centre to right (they had overlapped on the left); each line
//               EQ'd through mix.scd; the reverb fed only above 200 Hz.
//   2026-11-04  ~renderMelody, to a file (Greg: "make a render fn for bells-melody.scd"). The
//               performance is now a list of timed strikes (~melodyEvents) that live play and the
//               render share, and the SynthDefs are made before the server boots.
//   2026-11-04  The counter-melody ends on one more note, rising from F#4 to the tonic D5 a beat after
//               the last strike, so it takes the top note at the end (Greg: "have the counter melody
//               end on one more note ascending to the tonic").
//   2026-11-28  ~renderMelody takes done, called when the render has finished, so tools/render.scd
//               can wait for it, and its score file carries the process id, so renders can run side by side
//               (string-engine.scd has the story); done gets scsynth's exit status. The audio is unchanged.
//   2026-11-29  Comments checked line by line against the code; 4 corrected (the top partial, how the
//               counter-melody ends, the ritardando, ~compare's length). The music is unchanged.

(
// The mixing desk's equaliser (mix.scd), beside this file.
var mixFile = [thisProcess.nowExecutingPath !? { |p| p.dirname }, nil]
    .select(_.notNil).collect { |dir| dir +/+ "mix.scd" }.detect { |path| File.exists(path) };
var barRoots = [4.730041, 7.853205, 10.995608, 14.137165, 17.278760, 20.420352];
var barRatios = (barRoots / barRoots[0]).squared;     // free-free beam: 1, 2.76, 5.40, ...

if(mixFile.isNil) { "mix.scd not found beside bells-melody.scd".error } { mixFile.load };

// A bar's settings where a strike does not say otherwise.
~barDefaults = (freq: 880, amp: 0.1, ring: 1.45, color: -3.0103);
// Strike one bar. Every strike goes into the chorus; the chain does the rest.
~bar = { |changes|
    ((instrument: \melodyBar, out: ~melChorusBus.index) ++ ~barDefaults ++ (changes ? ())).play;
};

// Tunings: seven scale degrees in cents above the tonic (D), the form a MIDI Tuning Standard
// retuning table takes (DMV-027 leaves those for later). The octave is always 2:1.
// Add your own: ~tunings[\mine] = [0, 180, 390, 500, 700, 880, 1090]; ~melody.(\mine);
~tunings = (
    ji5:      [1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8].collect { |q| q.ratiomidi * 100 },  // 5-limit just
    edo12:    [0, 2, 4, 5, 7, 9, 11] * (1200 / 12),        // the piano: equal semitones
    edo19:    [0, 3, 6, 8, 11, 14, 17] * (1200 / 19),      // sweet, low thirds (meantone-like)
    edo22:    [0, 4, 8, 9, 13, 17, 21] * (1200 / 22),      // bright, wide thirds (superpyth)
    edo31:    [0, 5, 10, 13, 18, 23, 28] * (1200 / 31),    // near quarter-comma meantone
    harmonic: [1, 9/8, 5/4, 11/8, 3/2, 13/8, 7/4].collect { |q| q.ratiomidi * 100 },  // harmonics 8-14
    rast:     [0, 200, 350, 500, 700, 900, 1050]           // maqam Rast: neutral 3rd and 7th
);
~tuning = \ji5;                               // the default; ~melody.(\edo19) plays one other

// The melody, played rather than sequenced: four phrases in D with their own dynamic arcs,
// a little looseness in the mallets, a slowing last phrase, and a two-mallet roll on the
// final D. Notes are scale degrees, so any seven-note tuning above can play it. The highest
// note is D6. Its top partial (18.6 x, 21.9 kHz) is below Nyquist but over 0.45 x the sample
// rate, so it is muted at 44.1 and 48 kHz (and C#6's at 44.1 kHz).
//
// The counter-melody is a second, lower line on darker bars, panned left. It moves when the
// melody holds and holds when the melody moves, mostly in tenths and sixths below it; it falls
// while the melody climbs in phrase 3, and lands on D with the final roll, adding the third
// (F#4) to the last strike, the D5 on which the piece ends. ~withCounter = false turns it off.
//
// ~melodyEvents works the performance out as a list of strikes in time. ~playMelody plays them,
// waiting as it goes, so it must run inside a Routine; ~melody and ~compare do that.
// ~renderMelody writes them to a file instead.
~withCounter = true;
// The two lines on the mixing desk (mix.scd): the counter-melody's low bars (G3 up) give way a
// little in the low mids, where only they play; the melody (A4 up) has nothing beneath it.
~melodyEQ = (lowCut: 350);
~counterEQ = (lowCut: 150, mudFreq: 280, mudGain: -2);

~melodyEvents = { |name|
    var cents = ~tunings[name];
    var t = 0, events = [];                   // seconds from the start; the events so far
    var tonic = 587.33;                       // D5
    var beat = 60 / 84;                       // 84 BPM
    // Pitch names -> [scale degree, octave]. D5 is degree 0, octave 0.
    var deg = (G3: [3, -2], A3: [4, -2], B3: [5, -2], Cs4: [6, -2],
               D4: [0, -1], E4: [1, -1], Fs4: [2, -1], G4: [3, -1], A4: [4, -1],
               D5: [0, 0], E5: [1, 0], Fs5: [2, 0], G5: [3, 0], A5: [4, 0], B5: [5, 0], Cs6: [6, 0],
               D6: [0, 1]);
    var ratioOf = { |pitch| 2 ** ((cents[deg[pitch][0]] / 1200) + deg[pitch][1]) };
    // Each note: [pitch, beats, dynamic 0..1]. \breath marks the end of a phrase.
    var score = [
        // 1: the question
        [\A4, 0.5, 0.45], [\D5, 0.5, 0.55], [\Fs5, 1, 0.7], [\E5, 0.5, 0.55], [\D5, 0.5, 0.5],
        [\A5, 2, 0.8], \breath,
        // 2: a half answer, landing open on E
        [\B5, 1, 0.75], [\A5, 0.5, 0.6], [\Fs5, 0.5, 0.55], [\G5, 1, 0.65], [\Fs5, 0.5, 0.5],
        [\E5, 0.5, 0.45], [\E5, 2, 0.6], \breath,
        // 3: the question again, reaching higher
        [\A4, 0.5, 0.5], [\D5, 0.5, 0.6], [\Fs5, 1, 0.75], [\A5, 0.5, 0.8], [\B5, 0.5, 0.85],
        [\D6, 2, 1.0], \breath,
        // 4: the full answer, coming home (this phrase slows down)
        [\Cs6, 1, 0.85], [\B5, 0.5, 0.7], [\A5, 0.5, 0.65], [\B5, 0.5, 0.6], [\A5, 0.5, 0.55],
        [\Fs5, 1, 0.6], [\E5, 0.5, 0.5], [\Fs5, 0.5, 0.45]
    ];
    // Each counter note: [beat, pitch, beats, dynamic 0..1]. Beats count from the melody's first
    // note and skip the breaths, so both lines run on one clock and slow down together.
    var counter = [
        // 1: the tonic under the rising question, a step up into the octave, a turn under the A
        [0, \D4, 2, 0.5], [2, \Cs4, 0.5, 0.45], [2.5, \D4, 0.5, 0.45],
        [3, \Fs4, 0.5, 0.55], [3.5, \E4, 0.5, 0.45], [4, \D4, 1, 0.5],
        // 2: tenths falling with the melody, then a climb under the held E
        [5, \G4, 1, 0.6], [6, \Fs4, 1, 0.55], [7, \E4, 1, 0.55], [8, \D4, 0.5, 0.5], [8.5, \Cs4, 0.5, 0.45],
        [9, \A3, 1, 0.55], [10, \B3, 0.5, 0.5], [10.5, \Cs4, 0.5, 0.55],
        // 3: falling while the melody climbs, then rising under the held D
        [11, \D4, 1, 0.6], [12, \Cs4, 1, 0.55], [13, \A3, 0.5, 0.5], [13.5, \G3, 0.5, 0.55],
        [14, \D4, 0.5, 0.5], [14.5, \E4, 0.5, 0.55], [15, \Fs4, 0.5, 0.6], [15.5, \A4, 1.5, 0.7],
        // 4: under the answer, coming home
        [17, \G4, 1, 0.6], [18, \Fs4, 1, 0.55], [19, \D4, 1, 0.5], [20, \Cs4, 0.5, 0.45], [20.5, \A3, 0.5, 0.45]
    ];
    var lastPhraseStart = score.size - 8;
    var at = 0;                               // the melody's beat count, breaths excluded
    var counterBar = { |pitch, beats, dyn|
        var ratio = ratioOf.(pitch);
        events = events.add((time: t, bar: (
            freq: tonic * ratio,
            amp: 0.03 + (0.07 * dyn),
            ring: (beats * beat * 1.8).clip(1.2, 3.5),
            color: -6.0206 + (2 * (dyn - 0.6)),                // darker than the melody
            pan: ratio.log2.linlin(-1.6, -0.4, -0.6, -0.3),    // left of the melody
            lag: rrand(0, 0.012)                               // a second player, not a machine
        ) ++ ~counterEQ));
    };

    if(cents.isNil or: { cents.size != 7 }) {
        "no seven-note tuning called %; try one of %".format(name, ~tunings.keys.asArray.sort).warn;
        nil
    } {
        events = events.add((time: t, post: "bars: melody in D%, tuning %: % cents".format(
            if(~withCounter, " with counter-melody", ""), name, cents.round(1).asInteger)));
        score.do { |note, i|
            var pitch, beats, dyn, ratio, slow, inside, done = 0;
            if(note == \breath) {
                t = t + (beat * 0.12);       // the player lifts the mallets between phrases
            } {
                # pitch, beats, dyn = note;
                ratio = ratioOf.(pitch);
                // Ritardando across the last phrase: up to about 16% slower at its last note.
                slow = 1 + (0.18 * ((i - lastPhraseStart).max(0) / 8));
                events = events.add((time: t, bar: (
                    freq: tonic * ratio,
                    amp: 0.05 + (0.11 * dyn) + rrand(-0.006, 0.006),
                    ring: (beats * beat * 1.6).clip(0.9, 3.0),
                    color: -3.0103 + (2 * (dyn - 0.6)),            // harder strikes are brighter
                    pan: ratio.log2.linlin(-0.42, 1, -0.05, 0.5)    // low bars centre, high right
                ) ++ ~melodyEQ));
                // Counter notes that start during this melody note, each at its offset into it.
                inside = if(~withCounter) {
                    counter.select { |c| (c[0] >= at) and: { c[0] < (at + beats) } }
                } { [] };
                inside.do { |c|
                    var gap = (c[0] - at - done) * beat * slow;
                    if(gap > 0) { t = t + gap };
                    done = c[0] - at;
                    counterBar.(c[1], c[2], c[3]);
                };
                t = t + ((((beats - done) * beat * slow) + rrand(-0.012, 0.012))).max(0.05);
                at = at + beats;
            };
        };
        // The final D: a two-mallet roll that swells and fades, then one last soft strike.
        if(~withCounter) { counterBar.(\D4, 4, 0.6) };
        14.do { |k|
            var swell = (k / 13 * pi).sin;
            events = events.add((time: t,
                bar: (freq: tonic, amp: 0.04 + (0.06 * swell), ring: 1.2, pan: [-0.08, 0.08].wrapAt(k)) ++ ~melodyEQ));
            t = t + (0.072 + rrand(-0.006, 0.006));
        };
        if(~withCounter) { counterBar.(\Fs4, 4, 0.4) };
        events = events.add((time: t, bar: (freq: tonic, amp: 0.09, ring: 3.0) ++ ~melodyEQ));
    };
};

// Play the events in time, waiting between them.
~playMelody = { |name|
    var last = 0;
    ~melodyEvents.(name).do { |e|
        if(e[\time] > last) { (e[\time] - last).wait; last = e[\time] };
        e[\post] !? { |text| text.postln };
        e[\bar] !? { |changes| ~bar.(changes) };
    };
};

// Play the melody once, in the named tuning or in ~tuning.
~melody = { |name| Routine { ~playMelody.(name ? ~tuning) }.play };

// Play it in several tunings one after another, with a pause between, to hear them side by side.
~compare = { |names|
    Routine {
        (names ? [\edo12, \ji5, \edo19, \edo31, \edo22, \harmonic, \rast]).do { |name|
            ~playMelody.(name);
            3.wait;
        };
    }.play;
};

// ~renderMelody.() writes the performance to ~/Desktop/bells-melody.wav, faster than real time, with
// nothing sounding: the same strikes, chorus and reverb as ~melody.(), and ~withCounter applies.
// A tuning other than 5-limit just is added to the name: ~renderMelody.(\edo19) writes
// ~/Desktop/bells-melody-edo19.wav. ~renderMelody.(nil, "~/mine.wav") names the file itself. done, a
// function, is called with scsynth's exit status when the render has finished, as with the engine's ~render.
// The file ends once the last bar and the reverb's tail have died away.
~renderMelody = { |name, path, done|
    var chorusBus = 2, verbBus = 4;           // private buses, in a render with 2 outputs and no inputs
    var events, node = 2000, strikes = [], end = 0, score, options;
    name = name ? ~tuning;
    events = ~melodyEvents.(name);
    events !? {
        path = path ? ("~/Desktop/bells-melody" ++ (if(name == \ji5) { "" } { "-" ++ name }) ++ ".wav");
        events.do { |e|
            e[\bar] !? { |changes|
                var bar = ~barDefaults ++ changes ++ (out: chorusBus);
                var at = e[\time] + (bar.removeAt(\lag) ? 0);      // live, lag delays the strike too
                strikes = strikes.add([at, [\s_new, \melodyBar, node, 0, 0] ++ bar.asPairs]);
                end = end.max(at + bar[\ring]);
                node = node + 1;
            };
        };
        end = end + 4;                        // the reverb's tail
        score = ~melDefs.collect { |def| [0, [\d_recv, def.asBytes]] }
            ++ [[0, [\s_new, \melodyChorus, 1000, 1, 0, \in, chorusBus, \out, verbBus]],   // after the bars,
                [0, [\s_new, \melodyVerb, 1001, 1, 0, \in, verbBus, \out, 0]]]             // then the reverb
            ++ strikes.sort { |p, q| p[0] < q[0] }
            ++ [[end - 0.01, [\g_freeAll, 0]], [end, [\c_set, 0, 0]]];    // nothing left running at the end
        options = ServerOptions.new.numInputBusChannels_(0).numOutputBusChannels_(2);
        "rendering the melody in % to %".format(name, path).postln;
        Score(score).recordNRT(PathName.tmp +/+ "score_%_%.osc".format(thisProcess.pid, UniqueID.next), path.standardizePath, nil, 44100, "WAV", "int24", options,
            duration: end + 0.1, action: { |exitCode|                // scsynth's exit status: 0 is a clean finish
                if(exitCode == 0) { "rendered %".format(path).postln }
                    { "render FAILED: scsynth exited with % (139 is a crash); % may be incomplete".format(exitCode, path).error };
                done.value(exitCode) });
    };
};

// The three SynthDefs. They are made here, before the server boots, so ~renderMelody can use them.
~melDefs = [
    SynthDef(\melodyBar, { |out = 0, freq = 880, amp = 0.1, ring = 1.45, color = -3.0103, pan = 0|
        var env = EnvGen.ar(Env.perc(0.002, ring, 1, -6), doneAction: Done.freeSelf);
        var gains = barRatios.collect { |r| r ** (color / 6.0206) };
        var sig = Mix.fill(barRatios.size, { |i|
            var f = freq * barRatios[i];
            SinOsc.ar(f, 0, gains[i]) * (f < (SampleRate.ir * 0.45))   // mute what would alias
        });
        Out.ar(out, Pan2.ar(~mixEQ.(sig) / gains.sum * amp * env, pan));
    }),

    // Chorus: the original at sqrt(1 - mix), plus three copies shifted up by
    // beat - spread, beat and beat + spread Hz, each at sqrt(mix / 3) with its own phase.
    SynthDef(\melodyChorus, { |in = 0, out = 0, beat = 3, spread = 1.5, mix = 0.5|
        var sig = In.ar(in, 2);
        var copies = [-1, 0, 1].collect { |k| FreqShift.ar(sig, beat + (spread * k), Rand(0, 2pi)) };
        Out.ar(out, (sig * (1 - mix).sqrt) + (copies.sum * (mix / 3).sqrt));
    }),

    // Reverb after the chorus: an insert with its own dry/wet mix. It hears only what is above
    // lowCut; dry and wet are mixed as FreeVerb2 would (it is linear in mix).
    SynthDef(\melodyVerb, { |in = 0, out = 0, mix = 0.3, room = 0.85, damp = 0.35, lowCut = 200|
        var sig = In.ar(in, 2);
        var wet = FreeVerb2.ar(*HPF.ar(sig, lowCut) ++ [1, room, damp]);
        Out.ar(out, (sig * (1 - mix)) + (wet * mix));
    })
];

s.waitForBoot {
    ~melDefs.do(_.add);
    s.sync;

    // Running this block again replaces the old chain, its buses and its Cmd-. hook.
    [~melChorus, ~melVerb].do { |node| node !? { node.free } };
    [~melChorusBus, ~melVerbBus].do { |bus| bus !? { bus.free } };
    ~melTree !? { ServerTree.remove(~melTree) };
    ~melChorusBus = Bus.audio(s, 2);
    ~melVerbBus = Bus.audio(s, 2);
    // Both go to the tail of the default group, chorus first, so the order is
    // strikes (head) -> chorus -> reverb.
    ~melTree = {
        ~melChorus = Synth.tail(nil, \melodyChorus, [in: ~melChorusBus, out: ~melVerbBus]);
        ~melVerb = Synth.tail(nil, \melodyVerb, [in: ~melVerbBus, out: 0]);
    };
    ~melTree.value;
    ServerTree.add(~melTree);                 // Cmd-. frees every node; this brings them back

    "bells-melody ready".postln;
};
)

// ---- Try it: one line at a time ------------------------------------------------------

~melody.();                                       // the performance, in ~tuning (5-limit just)
~withCounter = false; ~melody.();                 // the melody alone
~withCounter = true;                              // the counter-melody back on
~melody.(\edo19);                                 // 19 equal steps: low, sweet thirds
~melody.(\edo22);                                 // 22 equal steps: bright, wide thirds
~melody.(\edo31);                                 // 31 equal steps: near quarter-comma meantone
~melody.(\harmonic);                              // harmonics 8-14: 11/8 fourth, 7/4 seventh
~melody.(\rast);                                  // maqam Rast: neutral third and seventh
~melody.(\edo12);                                 // the piano, for reference
~compare.();                                      // all of them, one after another (~2 1/4 min)
~tuning = \edo19;                                 // make one the default for ~melody.()
~tunings[\mine] = [0, 180, 390, 500, 700, 880, 1090]; ~melody.(\mine);   // your own, in cents

~renderMelody.();                                 // to ~/Desktop/bells-melody.wav, faster than real time
~renderMelody.(\edo19);                           // in 19 equal steps, to ~/Desktop/bells-melody-edo19.wav

// The chorus, live:
~melChorus.set(\mix, 0.7);                        // more chorus
~melChorus.set(\beat, 6, \spread, 2);             // faster shimmer (4, 6, 8 Hz)
~melChorus.set(\beat, 0.8, \spread, 0.3);         // slow, wide beating
~melChorus.set(\mix, 0);                          // chorus off
~melChorus.set(\mix, 0.5, \beat, 3, \spread, 1.5);   // back to the defaults

// The reverb, live:
~melVerb.set(\mix, 0.5, \room, 0.95, \damp, 0.2);  // bigger, wetter, brighter
~melVerb.set(\mix, 0.3, \room, 0.85, \damp, 0.35); // back to the defaults

~bar.((freq: 587.33 * 3/2));                      // one bar by hand: A5 over D5
