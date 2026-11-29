#!/usr/bin/env python3
"""Render every piece offline and check what comes out.

Usage, from the repository's top folder:

    python3 tools/render_all.py                     # every piece in synths/, WAVs into out/
    python3 tools/render_all.py string-quartet bells-melody --jobs 2
    python3 tools/render_all.py --list              # what each file is, without rendering
    python3 tools/render_all.py --order longest     # start the longest renders first

For each piece it runs tools/render.scd in sclang (so nothing plays and no sound card is used),
then reads the WAV back and measures it: length, peak and RMS level, clipped samples, how much of
it is silence, and whether any sample is NaN or infinite. A piece passes when it rendered and the
audio is plausible: the expected length, a finished header, some sound, no clipping, no NaN, not mostly silence.

Level checks need numpy. Without it you still get the renders, and their lengths and headers are checked.
To get numpy for one run:
    uv run --with numpy tools/render_all.py
On Windows use py instead of python3:  py tools\render_all.py

A full run writes about 400 MB of WAVs to out/. On the test Mac (an Apple M4) it took about 4 minutes with
--jobs 4; expect about 7 minutes with --jobs 2, and longer on a slower machine. sclang keeps
its temporary files in Platform.defaultTempDir: score_*.osc and sqdefs_* folders (and temp_oscscore* from
older versions of these scripts). Delete only those (on Windows that folder is SuperCollider's own settings folder).

Finding sclang: set SCLANG to its path, or it is looked for in the usual places
(macOS: /Applications/SuperCollider.app/Contents/MacOS/sclang; Windows: C:\\Program Files\\SuperCollider-*;
Linux: sclang on your PATH).

Exit status: 0 every piece passed; 1 something failed; 2 setup problem (Python too old, no sclang, a name
that is not a piece, a bad option, an --out folder that cannot be created or written);
130 stopped with Ctrl-C (the results so far are still written).

Crashes: on macOS and Linux a scsynth that crashes is reported as 128 + the signal's number: 139 for a
segmentation fault (signal 11), 138 for a bus error (signal 10 on macOS, 7 on Linux, so 135 there). On Windows a
crash arrives as a large negative number (an NTSTATUS code such as -1073741819, an access violation).

History
  2026-11-28  Created for the student repository (Claude, for Greg).
  2026-11-28  After an independent review: scsynth's exit status is recorded and a nonzero one fails;
              a timeout stops sclang and its scsynth together and keeps the log; the WAV check no longer
              shares state between worker threads.
  2026-11-28  After a second review: Ctrl-C stops every render and writes the results so far; --out may be
              relative to wherever you run it; the newest Windows install is found by version number; the
              total time is printed.
  2026-11-28  After a third review: any "ERROR:" line in a run's log fails it (a library that failed to load
              had passed); a render starting during Ctrl-C is stopped too; exit 130 and Windows crash codes
              are documented.
  2026-11-28  --order longest|shortest: jobs start from a priority queue keyed on their last render time.
  2026-11-28  After a fourth review: one job's error no longer stops the batch (it is a FAIL row); output and
              logs are UTF-8 on every platform; a missing SCLANG is reported; a WAV cut short is flagged;
              a LIVE-ONLY status from render.scd counts as live, not as a failed render.
  2026-11-28  After a fifth review: piece names may be given as bells, bells.scd or synths/bells.scd, and an
              unknown one is refused before anything starts; stragglers are stopped only when sclang ended
              before its scsynth; printing cannot fail on a Windows console.
  2026-11-28  After an eighth review: --timeout and --jobs must be at least 1, an --out that names a file
              exits 2 with a message, a missing level prints n/a, and the docstring's exit codes are complete.
  2026-11-28  After a ninth review: a library passes only on render.scd's LIBRARY line, not on exit 0 alone;
              an --out folder that cannot be written exits 2 before any render; crashes by any signal are
              described (138 is a bus error on macOS).
  2026-11-29  The --order entry above: the priority is each piece's recorded render_seconds in
              tools/expected-lengths.json, not its last render time.
"""

import sys

if sys.version_info < (3, 9):
    print("render_all.py needs Python 3.9 or newer. With uv:  uv run --python 3.12 --with numpy tools/render_all.py")
    sys.exit(2)

import argparse
import concurrent.futures
import glob
import heapq
import json
import math
import os
import shutil
import signal
import re
import struct
import subprocess
import threading
import time
from pathlib import Path

try:
    import numpy as np
except ImportError:  # the renders still work; only the level checks are skipped
    np = None

REPO = Path(__file__).resolve().parent.parent
SYNTHS = REPO / "synths"
RENDER_SCD = REPO / "tools" / "render.scd"
# Verified lengths: a render that finishes cleanly but short (for example from a corrupted score) is caught.
EXPECTED = REPO / "tools" / "expected-lengths.json"

# What each file is. "render" pieces make a WAV; "live" pieces play only in the IDE; "library"
# files are loaded by string-engine.scd and play nothing on their own.
KINDS = {
    "string-engine": "library", "mix": "library", "drum-kit": "library", "banjo": "library",
    "chickens": "library", "pedal-steel": "library", "ukulele": "library",
}

# The sclang processes now running, so Ctrl-C can stop them (and their scsynth) at once.
RUNNING = set()
RUNNING_LOCK = threading.Lock()
STOPPING = threading.Event()


def stop_tree(proc):
    """Stop sclang and the scsynth it started."""
    if os.name == "posix":
        try:
            os.killpg(proc.pid, signal.SIGKILL)   # its process group: sclang and its scsynth
        except (ProcessLookupError, PermissionError):
            pass                                  # nothing left in the group
    else:
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True)


def find_sclang():
    if os.environ.get("SCLANG"):
        return os.environ["SCLANG"]
    candidates = ["/Applications/SuperCollider.app/Contents/MacOS/sclang"]
    # Newest version first, by number: 3.14.1 before 3.9.0.
    version = lambda p: [int(n) for n in re.findall(r"\d+", Path(p).parent.name)]
    candidates += sorted(glob.glob(r"C:\Program Files\SuperCollider*\sclang.exe"), key=version, reverse=True)
    for path in candidates:
        if Path(path).exists():
            return path
    return shutil.which("sclang")


def read_wav(path):
    """Return (rate, channels, frames, samples, unfinished) for a 16/24/32-bit PCM or 32-bit float WAV.

    samples is a frames x channels array of floats in -1..1, or None when numpy is missing.
    unfinished is True when the data chunk's length was never filled in (see below).
    The frame count comes from the data chunk's header, so a file whose writer died before
    finishing the header shows up as short or empty.
    """
    data = Path(path).read_bytes()
    if data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError("not a WAV file")
    pos, fmt, body, unfinished = 12, None, None, False
    while pos + 8 <= len(data):
        cid, size = data[pos:pos + 4], struct.unpack("<I", data[pos + 4:pos + 8])[0]
        chunk = data[pos + 8:pos + 8 + size]
        if cid == b"fmt ":
            fmt = struct.unpack("<HHIIHH", chunk[:16])
            if fmt[0] == 0xFFFE:                        # WAVE_FORMAT_EXTENSIBLE: the real code is in the GUID
                fmt = (struct.unpack("<H", chunk[24:26])[0],) + fmt[1:]
        elif cid == b"data":
            body = chunk
            after = data[pos + 8 + size + (size & 1):pos + 12 + size + (size & 1)]
            # More bytes after the data than its header admits, and they are not another chunk's
            # four-letter id (printable ASCII, spaces allowed): the writer died before it went back
            # to fill in the length.
            unfinished = size == 0 or (len(after) == 4 and not all(32 <= b < 127 for b in after))
            # Fewer bytes than the header promises: the file itself was cut short (a copy or a write that stopped).
            unfinished = unfinished or len(chunk) < size
        pos += 8 + size + (size & 1)
    if fmt is None or body is None:
        raise ValueError("WAV has no fmt or data chunk")
    code, channels, rate, _, _, bits = fmt
    if np is None:
        return rate, channels, len(body) // (channels * bits // 8), None, unfinished
    if code == 3 and bits == 32:
        x = np.frombuffer(body, dtype="<f4").astype(np.float64)
    elif code == 1 and bits == 16:
        x = np.frombuffer(body, dtype="<i2") / 32768.0
    elif code == 1 and bits == 32:
        x = np.frombuffer(body, dtype="<i4") / 2147483648.0
    elif code == 1 and bits == 24:
        b = np.frombuffer(body[: len(body) // 3 * 3], dtype=np.uint8).reshape(-1, 3).astype(np.int32)
        v = b[:, 0] | (b[:, 1] << 8) | (b[:, 2] << 16)
        x = np.where(v >= 1 << 23, v - (1 << 24), v) / float(1 << 23)
    else:
        raise ValueError(f"unsupported WAV format {code}, {bits} bit")
    x = x[: len(x) // channels * channels].reshape(-1, channels)
    return rate, channels, len(x), x, unfinished


def db(v):
    return round(20 * math.log10(v), 1) if v > 0 else None


def measure(path):
    rate, channels, frames, x, unfinished = read_wav(path)
    m = {"seconds": round(frames / rate, 2), "rate": rate, "channels": channels,
         "header_unfinished": unfinished}
    if x is None or not frames:
        return m
    bad = int(np.count_nonzero(~np.isfinite(x)))
    x = np.nan_to_num(x)
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    win = int(rate * 0.1)
    n = len(x) // win
    if n:
        rms_w = np.sqrt(np.mean(x[: n * win].reshape(n, win, channels) ** 2, axis=(1, 2)))
        silent = float(np.mean(rms_w < 10 ** (-60 / 20)))
        loud = np.nonzero(rms_w >= 10 ** (-60 / 20))[0]
        lead = float(loud[0] * 0.1) if loud.size else m["seconds"]
    else:
        silent, lead = 1.0, m["seconds"]
    m.update({
        "peak_dbfs": db(peak),
        "rms_dbfs": db(float(np.sqrt(np.mean(x ** 2)))) if x.size else None,
        "clipped_samples": int(np.count_nonzero(np.abs(x) >= 0.9999)),
        "nan_or_inf": bad,
        "silent_fraction": round(silent, 3),
        "leading_silence_s": round(lead, 1),
        "channel_peaks_dbfs": [db(float(np.max(np.abs(x[:, c])))) for c in range(channels)],
    })
    return m


def verdict(m, expected=None):
    problems = []
    if expected and abs(m["seconds"] - expected["seconds"]) > expected["tolerance"]:
        problems.append(f'{m["seconds"]} s long, expected about {expected["seconds"]} s')
    if m.get("header_unfinished"):
        problems.append("WAV header and data disagree (the file is unfinished or cut short)")
    if m["seconds"] < 1:
        problems.append("shorter than a second")
    if "peak_dbfs" in m:
        if m["nan_or_inf"]:
            problems.append(f'{m["nan_or_inf"]} NaN/inf samples')
        if m["peak_dbfs"] is None or m["peak_dbfs"] < -40:
            problems.append("nearly silent")
        if m["clipped_samples"]:
            problems.append(f'{m["clipped_samples"]} clipped samples')
        if m["silent_fraction"] > 0.5:
            problems.append(f'{round(m["silent_fraction"] * 100)}% silence')
        if any(p is None for p in m["channel_peaks_dbfs"]):
            problems.append("a silent channel")
    return problems


def queue_order(names, expected, order):
    """The order the workers start the jobs in, popped from a priority queue (a heap).

    "name" keeps alphabetical order, first come first served. "longest" starts the jobs with the longest
    recorded render time (render_seconds in expected-lengths.json) first (LPT: it shortens the whole batch, because no long job is left for the end while the
    other workers sit idle). "shortest" starts the quickest first (SJF: results arrive sooner on average).
    A job with no recorded time counts as 0 s. Ties keep the order the names were given in (alphabetical
    when you name none). See docs/os-lens.md, section 7.
    """
    if order == "name":
        return list(names)
    sign = -1 if order == "longest" else 1           # heapq pops the smallest, so negate for longest-first
    heap = [(sign * expected.get(n, {}).get("render_seconds", 0.0), i, n) for i, n in enumerate(names)]
    heapq.heapify(heap)
    return [heapq.heappop(heap)[2] for _ in range(len(heap))]


def run_one(sclang, name, out_dir, timeout, lang_conf, expected):
    piece = SYNTHS / f"{name}.scd"
    out = out_dir / f"{name}.wav"
    cmd = [sclang] + (["-l", str(Path(lang_conf).resolve())] if lang_conf else []) + [str(RENDER_SCD), str(piece), str(out)]
    env = dict(os.environ, SC_RENDER_TIMEOUT=str(timeout))
    if STOPPING.is_set():                         # Ctrl-C: do not start anything new
        return {"piece": name, "kind": KINDS.get(name, "render"), "status": "not run (stopped)",
                "problems": ["not run (stopped)"], "passed": False}
    t0 = time.time()
    # sclang starts scsynth as its own child. In a new process group (POSIX), a timeout can stop both.
    # UTF-8 explicitly: Windows would otherwise decode sclang's output with its own code page.
    proc = subprocess.Popen(cmd, cwd=REPO, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, encoding="utf-8", errors="replace", start_new_session=(os.name == "posix"))
    with RUNNING_LOCK:
        RUNNING.add(proc)
    if STOPPING.is_set():                         # Ctrl-C arrived while this one was starting
        stop_tree(proc)
    try:
        log, _ = proc.communicate(timeout=timeout + 30)
        code = proc.returncode
    except subprocess.TimeoutExpired:
        stop_tree(proc)
        try:
            log, _ = proc.communicate(timeout=30)
        except subprocess.TimeoutExpired:
            log = ""
        log, code = (log or "") + f"\nrender_all.py: stopped after {timeout + 30} s\n", None
    with RUNNING_LOCK:
        RUNNING.discard(proc)
    (out_dir / f"{name}.log").write_text(log, encoding="utf-8")
    status_lines = [l for l in log.splitlines()
                    if l.startswith(("DONE", "LIVE-ONLY", "LIBRARY", "ERROR", "TIMEOUT", "SCSYNTH_EXIT"))]
    status = status_lines[-1] if status_lines else "no status line (see the log)"
    if os.name == "posix" and not status.startswith(("DONE", "SCSYNTH_EXIT", "LIBRARY", "LIVE-ONLY")):
        # sclang ended before its scsynth (its own watchdog fired, or it crashed): end any straggler. After a
        # clean finish there is none, since sclang reports only once scsynth has exited; skipping the kill then
        # also avoids signalling a process group whose number the OS may already have handed to someone else.
        stop_tree(proc)
    # sclang prints "ERROR:" for any error, including one inside the engine or a library while loading.
    errors = [l for l in log.splitlines() if l.startswith("ERROR:")]
    scsynth = 0 if status.startswith("DONE") else (int(status.split()[1]) if status.startswith("SCSYNTH_EXIT") else None)
    result = {"piece": name, "kind": KINDS.get(name, "render"), "sclang_exit": code, "scsynth_exit": scsynth,
              "status": status, "wall_seconds": round(time.time() - t0, 1)}
    if status.startswith("LIVE-ONLY"):              # render.scd says the piece has no offline render
        result["kind"] = "live"
    if result["kind"] == "render":
        if code == 0 and out.exists():
            try:
                result["audio"] = measure(out)
                result["problems"] = verdict(result["audio"], expected.get(name))
            except Exception as e:  # a WAV we cannot read is a failure, not a crash of this script
                result["problems"] = [f"unreadable WAV: {e}"]
        elif status.startswith("TIMEOUT") or code is None:
            result["problems"] = [f"timed out ({status})"]
        elif scsynth not in (0, None):
            result["problems"] = [f"scsynth exited with {scsynth} (128 + a signal, such as 139 or 138, or a large negative number on Windows, is a crash)"]
        else:
            result["problems"] = ["did not render"]
    else:
        # A library or live-only piece passes only when render.scd said so: exit 0 alone proves nothing.
        if code != 0:
            result["problems"] = ["did not compile or load"]
        elif not status.startswith(("LIBRARY", "LIVE-ONLY")):
            result["problems"] = [f"render.scd did not report it as loaded ({status})"]
        else:
            result["problems"] = []
    if errors and not any(p.startswith(("scsynth exited", "timed out")) for p in result["problems"]):
        result["problems"].append(f"{len(errors)} error(s) in the log, first: {errors[0][:120]}")
    result["passed"] = not result["problems"]
    return result


def run_job(sclang, name, *rest):
    """One job, and never an exception: a job that fails in this script becomes a FAIL row, not a dead batch."""
    try:
        return run_one(sclang, name, *rest)
    except Exception as e:
        return {"piece": name, "kind": KINDS.get(name, "render"), "status": f"render_all.py error: {e!r}",
                "problems": [f"render_all.py could not run this job: {e!r}"], "passed": False}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("pieces", nargs="*", help="piece names (default: every file in synths/)")
    ap.add_argument("--out", default=str(REPO / "out"), help="folder for the WAVs and logs (default: out/ in the repository)")
    ap.add_argument("--jobs", type=int, default=2, help="renders at once (each uses one CPU core)")
    ap.add_argument("--timeout", type=int, default=1800, help="seconds allowed per piece")
    ap.add_argument("--lang-config", help="an sclang_conf.yaml to use instead of your own")
    ap.add_argument("--order", choices=["name", "longest", "shortest"], default="name",
                    help="which jobs start first: name (alphabetical), longest or shortest render time")
    ap.add_argument("--list", action="store_true", help="list the files and what they are, then stop")
    args = ap.parse_args()
    if args.timeout < 1 or args.jobs < 1:
        print("--timeout and --jobs must be at least 1.")
        return 2
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")    # a Windows console cannot print every character a log may hold

    known = sorted(p.stem for p in SYNTHS.glob("*.scd"))
    # Accept "bells", "bells.scd" or "synths/bells.scd"; refuse a name that is not a piece before starting anything.
    names = [Path(n).name[:-4] if n.endswith(".scd") else Path(n).name for n in args.pieces] or known
    names = list(dict.fromkeys(names))               # a piece named twice runs once (two would write one file)
    unknown = [n for n in names if n not in known]
    if unknown:
        print(f"not in synths/: {', '.join(unknown)}. Run with --list to see the pieces.")
        return 2
    if args.list:
        for n in names:
            print(f"{n:22} {KINDS.get(n, 'render')}")
        return 0
    sclang = find_sclang()
    if not sclang or not Path(sclang).exists() and not shutil.which(sclang):
        print(f"sclang not found{' at ' + sclang if sclang else ''}. Install SuperCollider "
              "(https://supercollider.github.io) or set SCLANG to its path.")
        return 2
    # Absolute, because sclang runs from the repository's folder and Python from yours.
    out_dir = Path(args.out).resolve()
    try:
        out_dir.mkdir(parents=True, exist_ok=True)
        (out_dir / "results.json").write_text("[]\n", encoding="utf-8")    # can we write here at all?
    except OSError as error:
        print(f"--out must be a folder that can be created or written: {out_dir} ({error.strerror})")
        return 2
    print(f"sclang: {sclang}\nwriting to: {out_dir}\n")

    expected = json.loads(EXPECTED.read_text())["pieces"] if EXPECTED.exists() else {}
    results, interrupted, t0 = [], False, time.time()
    pool = concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.jobs))
    # The pool starts jobs in the order they are submitted, so submitting in priority order is the spool.
    futures = {pool.submit(run_job, sclang, n, out_dir, args.timeout, args.lang_config, expected): n
               for n in queue_order(names, expected, args.order)}
    try:
        for f in concurrent.futures.as_completed(futures):
            r = f.result()
            results.append(r)
            a = r.get("audio", {})
            peak = a.get("peak_dbfs") if a else None
            levels = f'  {a["seconds"]:6.1f} s  peak {"n/a" if peak is None else peak} dBFS' if a else ""
            mark = "PASS" if r["passed"] else "FAIL"
            print(f'{mark}  {r["piece"]:22} {r["kind"]:8}{levels}  {"; ".join(r["problems"])}')
    except KeyboardInterrupt:
        interrupted = True
        STOPPING.set()
        print("\nstopping: ending the renders that are running")
        with RUNNING_LOCK:
            for proc in list(RUNNING):
                stop_tree(proc)
    pool.shutdown(wait=not interrupted, cancel_futures=interrupted)
    results.sort(key=lambda r: r["piece"])
    (out_dir / "results.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    failed = [r["piece"] for r in results if not r["passed"]]
    print(f'\n{len(results) - len(failed)} of {len(results)} passed in {time.time() - t0:.0f} s; '
          f'details in {out_dir / "results.json"}')
    if np is None:
        print("numpy is not installed, so levels were not checked:  uv run --with numpy tools/render_all.py")
    if interrupted:
        return 130
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
