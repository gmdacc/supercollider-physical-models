// A pedal steel guitar, modelled (Greg, asked what to add: "yes" to the steel). string-engine.scd loads this file; a piece uses it
// as instrument \steel, one part per string it needs. It is strings, and it slides, so it can land on any just interval.
//
// It is the engine's own string, picked and never bowed, stopped by a steel bar, so the pitch moves freely under a note that
// is already ringing. A string's energy stays as its length changes, so a slide needs no new pick. What makes it a steel:
//   The ring      about nine seconds low down, a second and a half at 4 kHz (an A5 about seven): no body takes its energy away.
//   The bar       a slow, wide shake, the Hawaiian kind, not a finger's vibrato.
//   The pedal     a volume pedal after the pickup. A note picked with the pedal shut and swelled in has no attack: the cry.
//   The pickup    a magnet under the string and a warm amplifier, not a wooden body: a low cut, a soft top and a little saturation.
//
// A note: [pitch, beats, dynamic, how, options]. how: \p picks, \sl slides there over the note (no pick), \hold rings on, \r
// nothing. options: (vol: [level, seconds]) moves the volume pedal as the note starts. A rest needs the pedal shut to be silent.
//
// Assumed, not measured here (DMV-045 asks that this be said): every decay, the pickup's tone, the saturation.
//
// History
//   2026-11-06  Created for the country waltz.
//   2026-11-29  Comments checked line by line against the code; 1 corrected (the ring times). The sound is unchanged.

(
~sqDefs = ~sqDefs ++ [
    SynthDef(\sqBody_steel, { |in = 0, out = 0, pan = 0, level = 1, mute = 0|
        var pedal = VarLag.kr(\vol.kr(0), \volRamp.kr(0.1), warp: \sine);
        var sway = ~mixSway.(\panRate.ir(4), \panSwing.ir(0.6), \panDepth.ir(0));
        var pickup = LPF.ar(HPF.ar(In.ar(in, 1), 110), 4600);
        var warm = (pickup * \drive.ir(6)).tanh + (pickup * 0.4);
        Out.ar(out, Pan2.ar(LeakDC.ar(warm) * pedal * level, (pan + sway).clip(-1, 1)));
    })
];

~sqInstruments[\steel] = (bar: true, z: 0.3, t60Low: 9, t60High: 1.5, force: 0, muS: 0.8, muD: 0.3, v0: 0.1, grit: 0,
    vibRate: 4.2, vibDepth: 0.006, bowChange: 0.1, pluckAmp: 5, pluckWidth: 0.0005, level: 0.2,
    bridge: (freq: 2600, q: 2, mass: 0.001), muteMass: 0.001,
    sway: (rate: 2.3, swing: 0.56, depth: 0.12), eq: ());
)
