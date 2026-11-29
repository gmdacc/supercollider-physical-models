# SuperCollider through an operating-systems lens

Written for COSC-4302 (Operating Systems). SuperCollider makes music, but underneath it is a small
distributed real-time system. Most of the ideas from the course show up in it: processes, IPC,
scheduling against deadlines, memory allocation, shared libraries and process teardown. This page
points at where each one appears in this repository's code.

## 1. Two processes, talking over a socket

SuperCollider is two programs:

| Process | Job | Default port |
|---|---|---|
| `sclang` | The language: an interpreter that runs your `.scd` code and decides *what* should sound and *when* | UDP 57120 |
| `scsynth` | The synthesis server: computes audio, sample by sample, and talks to the sound card | UDP 57110 |

They share no memory. The language controls the server only by sending it messages in
**OSC** (Open Sound Control), a small binary message format, over UDP on `localhost`. A message is
an address and some arguments:

```
/s_new  \gBar  2001  0  0  freq 293.66  amp 0.1     start a synth from the definition "gBar" as node 2001
/n_set  3000   wet 0.6                              change a control on a running node
/g_freeAll 0                                        free every node in group 0
/d_recv <bytes>                                     here is a compiled synth definition
```

You can see these exact messages in the code: `~renderOmbak` in `synths/slendro-bars.scd` builds
`[\s_new, \gBar, node, 0, 0] ++ ...` lists, and the engine sends `\n_set`, `\g_freeAll` and
`\d_loadDir`. Because it is a socket, the server can run on another machine, and several clients can
share one server.

The string engine starts **its own** server process, separate from the default one, on port 57113
(`~sqServer` in `synths/string-engine.scd`). Two servers are two processes with separate address
spaces, separate audio threads and separate settings. The next section explains why it needs its own.

## 2. Real-time scheduling: every buffer has a deadline

The sound card does not wait. Every few milliseconds it asks `scsynth` for the next buffer of
samples, through a callback on a high-priority audio thread. With a 512-sample hardware buffer at
44.1 kHz the deadline is 512 / 44100 = 11.6 ms. Miss it and you hear a click or a gap (an *xrun*).
That is a hard real-time constraint inside a general-purpose OS that was never designed to
guarantee one, which is why audio threads run at raised priority.

Inside each callback, `scsynth` computes audio in **blocks** (64 samples by default): for each
block it visits every running synth in order and calls each unit generator's calculation function
once. Larger blocks mean less per-call overhead; smaller blocks mean less delay around feedback loops.

**Why the string engine uses a block size of 1.** A bowed string is a feedback loop: the friction
force at the bow depends on the string's velocity, and the velocity depends on that force,
*this sample*. If the loop went through a block boundary it would pick up a whole block of delay,
and the string would be out of tune and unstable. So `~sqServer.options.blockSize = 1`: the server
does its per-block work for every single sample. It is the same trade-off as time-slice length in
a CPU scheduler: a shorter quantum gives finer-grained response, and you pay the switching overhead
more often. [VERIFY.md](../VERIFY.md)'s Speed column gives a feel for the cost. It is not a controlled
experiment: the pieces are different workloads, and the times include a second or so of `sclang`
start-up. Still, the bell and gamelan pieces (default block size) render about 16 times faster than
they play, the string quartets 1.3 to 1.7 times, and the full-forces symphony only 0.58 times, *slower*
than real time. Offline that only means waiting. Live, a sound card asking for a buffer every 11.6 ms
would not get it, and you would hear dropouts. The last exercise below is the controlled version.

One `scsynth` computes all its synths on a single audio thread, so a faster core helps it and extra
cores do not. To use more cores, the work itself has to be divided: across several servers, or across
threads inside one server, which is what SuperCollider's other server, `supernova`, does with its
parallel groups.

**Timestamps absorb jitter.** `sclang` runs on an ordinary thread, so the OS can wake it a few
milliseconds late. The live player (`~quartet` in `string-engine.scd`) therefore sends each event
as a *bundle* stamped 0.2 s in the future (`~sqServer.sendBundle(0.2, ...)`). The server queues it
and starts it on the exact sample. It works like a playout buffer: added latency buys freedom from jitter.

## 3. Real time versus batch: non-real-time rendering

The same server can run with no sound card at all: `scsynth -N` reads a file of time-stamped OSC
commands (a `Score`) and writes the audio to a WAV file. Time is now virtual. There is no deadline
to miss, so the job runs as fast as the CPU allows. That can be faster than real time, or slower, and
the output is the same either way. This is the difference between an interactive real-time workload
and a batch job.

Every piece here builds its event list once (`~quartetScore`) and hands it to one of two
"schedulers": the live `Routine` that waits and sends bundles, or `~render`, which writes the whole
list into a `Score` and runs `scsynth -N` as a **child process** (`Score.recordNRT`). The language
waits for the child to exit and then runs a callback with the child's exit status. `tools/render.scd`
uses that callback to know when the WAV is finished and whether `scsynth` ended cleanly. There is a
catch, in section 5.

## 4. Memory: no malloc on the audio thread

A general-purpose allocator can take a lock or page in memory, and either can blow an 11 ms
deadline. So `scsynth` allocates one pool up front and gives real-time memory (delay lines, reverb
buffers) out of it with its own allocator, never calling `malloc` from the audio thread. The pool's
size is fixed at boot: `~sqServer.options.memSize = 2 ** 16` asks for 64 MB, because the cathedral's
long delay lines need it. The default is 8 MB. A running server keeps the pool it booted with, which
is why `~quartet` reboots the server if you change `memSize` (read the code just above `~quartet`).

## 5. Shared libraries and teardown order: a real use-after-unmap crash

The unit generators (`SinOsc`, `DelayN`, `FreeVerb2`, `Limiter`, ...) are not built into `scsynth`.
They live in **plugins**: shared libraries (`.scx` on macOS and Windows, `.so` on Linux) that the
server loads at start-up with `dlopen`. A running synth holds pointers to functions inside those
libraries, including a destructor that some unit generators need called when the synth is freed.

SuperCollider 3.14.1, the current release, shuts down in the wrong order. In
`server/scsynth/SC_World.cpp`, `World_Cleanup()` unloads every plugin (`dlclose`) **before** it
frees the remaining nodes, and, in real-time mode, before the audio driver has stopped. The fix,
abridged (the end-of-line comments are ours):

```diff
 void World_Cleanup(World* world, bool unload_plugins) {
     ...
-    if (unload_plugins)
-        deinitialize_library();          // dlclose() every plugin ...
     ...
     if (world->mTopGroup)
         Group_DeleteAll(world->mTopGroup);   // ... then free the nodes, whose destructors live in those plugins
+
+    // NOTE: only unload plugins after all Nodes have been destroyed,
+    // but before the World is cleaned up!
+    if (unload_plugins)
+        deinitialize_library();
```

There are two ways to fall into the hole, both calls through a pointer into a library that is no
longer mapped:

- **Freeing.** A synth still running at shutdown is freed after the unload. If one of its unit
  generators has a destructor (`Limiter`, `DelayN`, `CombL`, FFT units...), `Group_DeleteAll` calls it.
- **Computing.** In real time the audio driver is still running after the unload, so the audio thread
  can call the calculation function of any running unit generator.

Either way the process takes **SIGSEGV**, signal 11. A shell reports that as exit status 139
(128 + 11), and Python's `subprocess` as -11. The fix moves the unload after the node teardown and
the driver stop. It went into SuperCollider's `develop` branch in
[pull request #7360](https://github.com/supercollider/supercollider/pull/7360) (commit `5076833`,
February 2026) and will ship in 3.15. A request to backport it to 3.14
([#7837](https://github.com/supercollider/supercollider/issues/7837)) was declined: the project does not
backport fixes to older minor versions.

Lessons that carry over to any system:

- **Tear down in reverse order of setup.** Libraries were loaded before nodes were created, so nodes
  must be destroyed before the libraries are unloaded. C++ destructors and RAII enforce exactly this
  order for objects on the stack.
- **A crash at exit is still a crash.** The audio may already be complete on disk when the process
  dies, but any program that checks the exit status (a build system, a test runner, a Python
  wrapper) will report failure.
- **Exit statuses encode signals, if someone asks.** Learn to read 139 and -11 as "segmentation
  fault". But look at *how* the status is collected. POSIX `waitpid` reports a normal exit
  (`WIFEXITED`, with `WEXITSTATUS`) and death by a signal (`WIFSIGNALED`, with `WTERMSIG`) separately.
  sclang's `unixCmd`, which `Score.recordNRT` uses, passes its callback only `WEXITSTATUS`, which for a
  process killed by a signal is 0. A segfaulting `scsynth` would look like a clean exit. So
  `tools/render.scd` runs `scsynth` under a one-line shell, `sh -c '"$0" "$@"; exit $?'`. The shell
  sees the signal, turns it into the ordinary status 128 + 11 = 139, and exits with that. Read the top of
  `tools/render.scd`.

**What it means for this repository.** The offline renders never hit the bug: every score here ends
by freeing all its nodes 10 ms before the end (`[\g_freeAll, 0]` in `~quartetScore`, in
`synths/string-engine.scd`), so by the time `scsynth` cleans up there is no synth left whose
destructor could be called. A defensive habit turned out to work around a bug nobody knew about
when it was written. (In this offline mode the WAV is also closed before the cleanup, so even a crash
there would leave complete audio.) Live play is different. If you quit the server (`s.quit`, or closing
the IDE) while a piece is still sounding, 3.14.1 can crash on the way out. It is harmless, since the
server was exiting anyway. [VERIFY.md](../VERIFY.md) has the exit status of every render, on the
stock 3.14.1 `scsynth` and on a build with the fix.

## 6. A race we hit while preparing this repository: unique within a process is not unique

The first time we rendered all the pieces four at a time, most of the renders came out truncated
or crashed partway through. Run one at a time, every piece was fine. That pattern is the signature
of a race.

The cause was in how temporary files were named. A render writes two things to the shared temp
folder before it starts `scsynth`: a folder of compiled SynthDefs and the binary score file.

- The engine named its SynthDef folder `sqdefs_<date and time to the second>_<UniqueID.next>`.
- SuperCollider's own `Score.recordNRT`, given no file name, calls its score file
  `temp_oscscore<UniqueID.next>` (see `Score.sc` in SuperCollider's class library).

`UniqueID` is a counter that starts at 1000 in **every** `sclang` process. Within one process every
name is different, but four processes doing the same steps draw the same numbers: they all produced
`sqdefs_..._1001` and the same `temp_oscscore` number. Each one overwrote the others' score file while their `scsynth` children were
still reading it. We found two folders holding 35 and 36 SynthDefs where there should have been 32.

The fix gives each name the process id (`thisProcess.pid`), which the OS guarantees is unique among
running processes, and the engine passes its own score file name instead of letting `Score` pick
one. Look for `thisProcess.pid` in `synths/string-engine.scd`. Real systems avoid the problem
entirely by asking the OS to create the file atomically with a name nobody else holds: `mkstemp(3)`
and `mkdtemp(3)` in C, `tempfile.mkstemp` in Python.

Lessons:

- **A name is a shared resource.** File names in a shared directory are global state, just like
  a shared variable, and two processes can race for one.
- **Uniqueness has a scope.** A counter is unique per process, a process id per machine (while the
  process lives), and a random 128-bit id practically everywhere. Ask which scope your code needs.
- **Intermittent and load-dependent means concurrency.** It passed serially and failed in parallel.

## Try it

- Run `python3 tools/render_all.py --jobs 1` and then `--jobs 4` (it prints the total time at the end).
  Each render is one `scsynth` process, single-threaded. How does the total time scale with the
  number of cores?
- In `tools/render_all.py`, find where the exit status of each `sclang` child is collected, and
  what happens when a child runs past its time limit.
- The controlled experiment: in `synths/string-engine.scd`, find `~render` and its line
  `options = ServerOptions.new.blockSize_(1)...`. Change the 1 to 64, render the chorale
  (`sclang tools/render.scd synths/string-quartet.scd sq-64.wav`), and compare its speed and sound with
  the block-size-1 render. Why does the string fail the way it does? (Change it back afterwards.)
