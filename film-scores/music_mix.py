#!/usr/bin/env python3
"""Mix a film score's rendered buses down to one stereo MP3, with no dialogue.

Usage, after rendering the score (see README.md), from any folder:

    python3 music_mix.py the-unplanned-upgrade
    python3 music_mix.py baby-has-admin-rights
    python3 music_mix.py horror-clips
    python3 music_mix.py comedy-clip
    python3 music_mix.py the-unplanned-upgrade --stems music

The last line mixes one bus on its own. On Windows type py for python3.

Each score renders a multichannel WAV: four stereo buses for the two films (atmosphere, music,
physical effects, system tones) and three for the clips (drone, weather, machines and chimes).
This script does what the films' own mixer did to those buses, except that there is no dialogue:

  1. Cut the render to the picture's exact length (a render runs a few samples past it).
  2. Set each bus's level. The films aim each bus at a loudness: the RMS of its sounding samples
     goes to a target in dBFS, unless that would push its peak past a ceiling, and then the peak
     decides. The clips use fixed gains.
  3. Fade in over the first 5 ms, and out over the last 20 ms (The Unplanned Upgrade) or 50 ms
     (Baby Has Admin Rights). The clips are not faded.
  4. Add the buses.
  5. One common gain for the whole mix: ffmpeg measures it (EBU R128, the loudnorm filter), and
     the gain brings it to -18 LUFS, or to a true peak of -1.5 dBTP if that comes first (for the
     two films it does, so they measure about -20 LUFS; the clips reach -18).
  6. Write a 32-bit float WAV, then an MP3 (LAME, variable bit rate, quality 2).

In the films, step 2 was followed by "ducking": every bus dipped by about half while someone
spoke, to leave room for the voice. With no voices there is nothing to make room for, so this
script does not duck, and the master gain of step 5 is measured on this mix, not the film's.

Output goes into the film's audio/ folder (which git ignores): <name>-music.wav and
<name>-music.mp3, or <name>-only-music.wav and .mp3 for --stems music. The MP3 committed
beside each score was made this way.

Needs Python 3.9 or newer with numpy, and ffmpeg built with libmp3lame (set FFMPEG to its path
if it is not on your PATH). With uv, which fetches numpy for this run, nothing else needs installing:
uv run --with numpy python music_mix.py the-unplanned-upgrade
Exit status: 0 done; 1 the render is missing or not the expected channels, rate or length; 2 anything else: setup (Python,
numpy, ffmpeg, usage), a silent bus, an unreadable WAV, or ffmpeg failing.

History
  2026-11-28  Created for the student repository (Claude, for Greg), from the films' mix_audio.py
              (not included in this repository) with the dialogue, its ducking and scipy taken out.
  2026-11-28  After a review: the fades are given exactly (5 ms in; 20 or 50 ms out), mix_audio.py is
              marked as not included, the usage line's comment moved into the prose, and the setup
              messages lead with the uv line. The mix is unchanged.
  2026-11-28  A silent bus, an unreadable WAV or an ffmpeg failure ends with a one-line message and exit 2,
              not a traceback.
  2026-11-28  After an eighth review: a failed MP3 read-back is reported the same way; the docstring says
              the two films stop at the true-peak limit (about -20 LUFS). The mix is unchanged.
"""

import sys

if sys.version_info < (3, 9):
    print("music_mix.py needs Python 3.9 or newer. With uv:  uv run --python 3.12 --with numpy python music_mix.py ...")
    sys.exit(2)

import argparse
import json
import math
import os
import re
import shutil
import struct
import subprocess
from pathlib import Path

try:
    import numpy as np
except ImportError:
    print("music_mix.py needs numpy. With uv, which fetches it for this run:  uv run --with numpy python music_mix.py ...")
    sys.exit(2)

HERE = Path(__file__).resolve().parent
RATE = 48000

# How each film's buses become stereo stems, copied from the films' mix_audio.py (not included in
# this repository).
# A stem is (name, first channel counted from 0, level). A level is either
# ("align", target RMS dBFS, peak ceiling dBFS) or ("gain", a fixed linear gain).
FILMS = {
    "the-unplanned-upgrade": dict(
        folder="the-unplanned-upgrade", wav="the-unplanned-upgrade-eight-channel.wav",
        frames=1474 * 2000,                      # 1474 picture frames at 24 fps = 61.42 s
        fade_in=240, fade_out=960,
        stems=[("atmosphere", 0, ("align", -34, -18)), ("music", 2, ("align", -32, -16)),
               ("effects", 4, ("align", -30, -14)), ("system-tones", 6, ("align", -33, -17))]),
    "baby-has-admin-rights": dict(
        folder="baby-has-admin-rights", wav="baby-has-admin-rights-eight-channel.wav",
        frames=4634 * 2000,                      # 4634 picture frames = 193.08 s
        fade_in=240, fade_out=2400,
        stems=[("atmosphere", 0, ("align", -36, -22)), ("music", 2, ("align", -33, -17)),
               ("effects", 4, ("align", -31, -15)), ("system-tones", 6, ("align", -34, -18))]),
    "horror-clips": dict(
        folder="horror-and-comedy-clips", wav="horror-atmos-six-channel.wav",
        frames=3 * 121 * 2000,                   # three 121-frame clips = 15.125 s
        fade_in=0, fade_out=0,
        stems=[("drone", 0, ("gain", 0.7)), ("weather", 2, ("gain", 8.0)),
               ("machines-and-chimes", 4, ("gain", 4.5))]),
    "comedy-clip": dict(
        folder="horror-and-comedy-clips", wav="comedy-atmos-six-channel.wav",
        frames=9 * RATE + 121 * 2000,            # 9 s of city, then one 121-frame clip = 14.04 s
        fade_in=0, fade_out=0,
        stems=[("drone", 0, ("gain", 0.7)), ("weather", 2, ("gain", 8.0)),
               ("machines-and-chimes", 4, ("gain", 1.6))]),
}


def db(x):
    return 20 * math.log10(max(x, 1e-12))


def read_wav(path):
    """Return (rate, samples) for a 32-bit float or 16/24/32-bit PCM WAV; samples is frames x channels."""
    data = Path(path).read_bytes()
    if data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError(f"{path} is not a WAV file")
    pos, fmt, body = 12, None, None
    while pos + 8 <= len(data):
        cid, size = data[pos:pos + 4], struct.unpack("<I", data[pos + 4:pos + 8])[0]
        chunk = data[pos + 8:pos + 8 + size]
        if cid == b"fmt ":
            fmt = struct.unpack("<HHIIHH", chunk[:16])
            if fmt[0] == 0xFFFE:                 # WAVE_FORMAT_EXTENSIBLE: the real code is in the GUID
                fmt = (struct.unpack("<H", chunk[24:26])[0],) + fmt[1:]
        elif cid == b"data":
            body = chunk
        pos += 8 + size + (size & 1)
    if fmt is None or body is None:
        raise ValueError(f"{path} has no fmt or data chunk")
    code, channels, rate, _, _, bits = fmt
    if code == 3 and bits == 32:
        x = np.frombuffer(body, dtype="<f4")
    elif code == 1 and bits == 16:
        x = np.frombuffer(body, dtype="<i2") / 32768.0
    elif code == 1 and bits == 24:
        b = np.frombuffer(body[: len(body) // 3 * 3], dtype=np.uint8).reshape(-1, 3).astype(np.int32)
        v = b[:, 0] | (b[:, 1] << 8) | (b[:, 2] << 16)
        x = np.where(v >= 1 << 23, v - (1 << 24), v) / float(1 << 23)
    elif code == 1 and bits == 32:
        x = np.frombuffer(body, dtype="<i4") / 2147483648.0
    else:
        raise ValueError(f"{path}: unsupported WAV format {code}, {bits} bit")
    return rate, x[: len(x) // channels * channels].reshape(-1, channels)


def write_float_wav(path, pcm):
    """Write frames x channels samples as a 32-bit float WAV."""
    pcm = np.ascontiguousarray(pcm, dtype="<f4")
    frames, channels = pcm.shape
    body = pcm.tobytes()
    fmt = struct.pack("<HHIIHH", 3, channels, RATE, RATE * channels * 4, channels * 4, 32)
    fact = struct.pack("<I", frames)
    with open(path, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + 8 + len(fmt) + 8 + len(fact) + 8 + len(body)) + b"WAVE")
        f.write(b"fmt " + struct.pack("<I", len(fmt)) + fmt)
        f.write(b"fact" + struct.pack("<I", len(fact)) + fact)
        f.write(b"data" + struct.pack("<I", len(body)) + body)


def find_ffmpeg():
    for path in [os.environ.get("FFMPEG"), shutil.which("ffmpeg"),
                 "/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]:
        if path and Path(path).exists():
            return path
    return None


def loudness(ffmpeg, pcm):
    """Integrated loudness (LUFS) and true peak (dBTP) of a stereo mix, measured by ffmpeg."""
    run = subprocess.run([ffmpeg, "-hide_banner", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "pipe:0",
                          "-af", "loudnorm=I=-18:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"],
                         input=np.ascontiguousarray(pcm, dtype="<f4").tobytes(), capture_output=True)
    if run.returncode != 0:
        raise RuntimeError("ffmpeg could not measure loudness:\n" + run.stderr.decode(errors="replace")[-2000:])
    found = json.loads(re.findall(r"\{[^{}]+\}", run.stderr.decode(errors="replace"))[-1])
    return float(found["input_i"]), float(found["input_tp"])


def level(pcm, how):
    """The gain for one stem: how is ("gain", g) or ("align", rms_db, peak_db), as in the films'
    mix_audio.py (not included in this repository)."""
    if how[0] == "gain":
        return how[1]
    _, rms_db, peak_db = how
    sounding = np.max(np.abs(pcm), axis=1) > 1e-5      # frames where either channel is above -100 dBFS
    if not sounding.any():
        raise ValueError("this bus is silent")
    rms = float(np.sqrt(np.mean(pcm[sounding] ** 2)))
    return min(10 ** (rms_db / 20) / rms, 10 ** (peak_db / 20) / float(np.abs(pcm).max()))


def main():
    parser = argparse.ArgumentParser(description="Mix a rendered film score to a stereo MP3, with no dialogue.")
    parser.add_argument("film", choices=sorted(FILMS))
    parser.add_argument("--stems", nargs="+", metavar="STEM",
                        help="mix only these buses (for example: --stems music); default all of them")
    args = parser.parse_args()
    film = FILMS[args.film]
    names = [s[0] for s in film["stems"]]
    chosen = args.stems or names
    unknown = [s for s in chosen if s not in names]
    if unknown:
        print(f"unknown stem {', '.join(unknown)}; {args.film} has {', '.join(names)}")
        return 2
    ffmpeg = find_ffmpeg()
    if ffmpeg is None:
        print("music_mix.py needs ffmpeg (https://ffmpeg.org). Put it on your PATH or set FFMPEG to its path.")
        return 2

    audio = HERE / film["folder"] / "audio"
    source = audio / film["wav"]
    if not source.exists():
        print(f"{source} is missing: render the score first (see README.md)")
        return 1
    rate, buses = read_wav(source)
    frames = film["frames"]
    if rate != RATE or buses.shape[1] != 2 * len(names) or len(buses) < frames:
        print(f"{source}: expected {2 * len(names)} channels at {RATE} Hz and at least {frames} frames, "
              f"found {buses.shape[1]} channels at {rate} Hz and {len(buses)} frames")
        return 1
    print(f"{source.name}: {buses.shape[1]} channels, the first {frames} of {len(buses)} frames "
          f"({frames / RATE:.3f} s of picture)")
    buses = buses[:frames]

    mix = np.zeros((frames, 2))
    for name, first, how in film["stems"]:
        pcm = buses[:, first:first + 2].astype(np.float64)
        gain = level(pcm, how)                  # measured on the whole bus, even with --stems
        print(f"  {name:20s} channels {first + 1}-{first + 2}  gain {gain:.6f} ({db(gain):+.2f} dB)"
              + ("" if name in chosen else "  (left out)"))
        if name in chosen:
            mix += pcm * gain
    if film["fade_in"]:
        mix[:film["fade_in"]] *= np.linspace(0, 1, film["fade_in"])[:, None]
    if film["fade_out"]:
        mix[-film["fade_out"]:] *= np.linspace(1, 0, film["fade_out"])[:, None]

    lufs, true_peak = loudness(ffmpeg, mix)
    gain_db = min(-18 - lufs, -1.5 - true_peak)
    mix *= 10 ** (gain_db / 20)
    print(f"  mix before the master gain: {lufs:.1f} LUFS, true peak {true_peak:.1f} dBTP; "
          f"master gain {gain_db:+.2f} dB")

    stem = f"{args.film}-music" if chosen == names else f"{args.film}-only-{'-'.join(chosen)}"
    wav = audio / f"{stem}.wav"
    mp3 = audio / f"{stem}.mp3"
    write_float_wav(wav, mix)
    run = subprocess.run([ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-i", str(wav),
                          "-codec:a", "libmp3lame", "-q:a", "2", str(mp3)], capture_output=True, text=True)
    if run.returncode != 0:
        print("ffmpeg could not write the MP3 (is it built with libmp3lame?):\n" + run.stderr[-2000:])
        return 2

    # Read the MP3 back: its length and peak, as a player will decode it.
    run = subprocess.run([ffmpeg, "-hide_banner", "-loglevel", "error", "-i", str(mp3),
                          "-f", "f32le", "-ac", "2", "-ar", str(RATE), "pipe:1"], capture_output=True)
    if run.returncode != 0 or len(run.stdout) < 8:
        print("ffmpeg could not read the MP3 back:\n" + run.stderr.decode(errors="replace")[-2000:])
        return 2
    decoded = np.frombuffer(run.stdout[: len(run.stdout) // 8 * 8], dtype="<f4").reshape(-1, 2)
    print(f"  {wav.name}: {frames / RATE:.3f} s, peak {db(float(np.abs(mix).max())):.2f} dBFS")
    print(f"  {mp3.name}: {len(decoded) / RATE:.3f} s, peak {db(float(np.abs(decoded).max())):.2f} dBFS, "
          f"{mp3.stat().st_size / 1e6:.2f} MB")
    print(f"DONE {mp3}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, ValueError, OSError, IndexError) as e:   # a silent bus, an unreadable WAV, ffmpeg failing
        print(f"music_mix.py: {e}")
        sys.exit(2)
