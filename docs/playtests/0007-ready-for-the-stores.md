# Play test 0007: Ready for the stores

This is the report of the tests of [plan 0007](../plans/0007-ready-for-the-stores.md),
section 5. The decisions that the plan does not make are items 252 to 298 of
[`docs/decisions.md`](../decisions.md). The answers and the texts for the stores are in
[`docs/store.md`](../store.md), and the steps of the server in [`docs/deploy.md`](../deploy.md).

## Summary

| Target | Result |
|---|---|
| 5.1.1 Claims: the farther player gets another cell; a claim ends at a lock, at a change of the guide and after 8 s; the guides of the page and of the server are the same | **Met.** |
| 5.1.2 No "stand" take in the 3 s after a crossing | **Met.** |
| 5.1.3 An old version of the protocol gets `update` | **Met.** |
| 5.1.4 Person 21 gets `full` | **Met.** |
| 5.1.5 "Forget me": no file has the old name or the secret number, except the copies from before | **Met.** |
| 5.1.6 Join 11 of one minute from one address is refused | **Met.** |
| 5.1.7 The copies: after one hour, the old ones go, a server starts from a copy | **Met.** |
| 5.1.8 The tests of plan 0006 and the contracts | **Met.** 152 tests pass. 8 models, 3,262 states. |
| 5.2 Load test, `mix phx.server`: p95 of the tick 50 ms or less, 30 KB each second or less | **Met.** 21.9 ms, 5,163 bytes each second. |
| 5.2 Load test, the release | **Met.** 19.48 ms, 5,134 bytes each second. |
| 5.3.1 One slow player and 5 fast clients: never more than 20 s with no lock and 5 spare bodies or more | **Not met** in 4 of 6 runs: 30.0, 24.1, 20.5 and 27.6 s. 14.9 and 17.7 s in the other 2. Each time, the cause is a trip with food to the nest and the walk back to a new front (see [1](#1-one-slow-player-and-5-fast-clients)). No race for an open cell. |
| 5.3.1 No "stand" take in the 3 s after a crossing | **Met.** 0 in 6 runs. |
| 5.3.1 The reasons of all the food takes | 137 "guide" and 1 "stand" in 6 runs. The one "stand" take came from a picture of the test that stopped the page. |
| 4.2 A "stand" take with no crossing near it: its cause | **Found.** The picture of the test stopped the page while the body was on a pile. Now no stop, and 0 "stand" takes in the next 5 runs. |
| 5.3.2 The dead screen, seeds 11, 2027 and 42: the targets of plan 0006 | **Met.** 12 of 12. No lock for 5.6 s at the most, the body held 0.9 s at the most, no guide 0.4 s at the most. |
| 5.3.3 A new person: the title screen, "Play", and the first lock in 15 s or less | **Met.** 2.1 to 3.4 s after the tap. Pictures at 0, 2, 5 and 10 s. |
| 5.3.4 A lost connection: "Connecting" in 2 s or less, and it goes in 2 s or less | **Met.** 1.55 s and 0.46 s. |
| 5.3.4 Stopped for 40 s: "does not answer", and "Try again" works | **Met.** The screen after 30.1 s. "Try again" loads the page again; the same person plays again. |
| 5.3.5 Offline from the start: the screen of 4.3; online and "Try again" starts the game | **Met.** |
| 5.3.6 A slow phone: the median of the frame time 33 ms or less | **Not met as measured**: median 70.4 ms, 95th percentile 102.9 ms. The test machine has no graphics card: 37.7 ms of each frame is the read back of the software drawing. The work of the page is 18.2 ms in each frame (see [6](#6-a-slow-phone)). |
| 5.3.7 The apps: the screenshots of the Android emulator and of the iOS simulator (the title, the game, no network) | **Met.** Android: the title, the game and "No network.". iOS: the title, the game and "The game server does not answer.": the simulator cannot turn its network off. See [7](#7-the-apps). |
| 5.4 The install on a new Debian container: the service, `/health`, a client joins, the same world after a restart, a start from a copy | **Met.** Also `kill -9` and a reboot of the container. Debian 12 in Docker, not the LXC container of the owner. |
| 4.6 Web manifest, icons from one SVG, service worker | **Done.** `/manifest.webmanifest`, the icons from `priv/static/icon.svg` (192, 512, maskable 512, 1024, 1024 x 500), `/sw.js`. |
| 4.7 Signed builds with the keys in the secrets | **Not tested**: the repository has no keys. With no keys the workflows skip that step. |
| 4.8 Privacy text, "Forget me", `docs/store.md`, store pictures | **Done.** See [The pictures of the stores](#the-pictures-of-the-stores). |

## What these tests do not show

Read this first.

- **No real phone.** The Android app ran on the emulator of a GitHub runner, and the iOS
  app on the simulator of a macOS runner. Both draw with software. I did not install an
  app on a phone, and no person played it. The vibration, the share sheet, the screen that
  stays on and the safe areas of a real phone are in the code, but no test shows them.
- **No signed build.** The repository has no keys. The workflows build for the emulator
  and the simulator, and they skip the signed App Bundle and the upload to TestFlight. The
  steps that sign are not tested.
- **Not the machine of the server of the owner.** The install test ran in a Debian 12 container
  in Docker, with systemd as its first process, on the test machine. The machine of the
  owner (an LXC container on Proxmox) and the named tunnel of Cloudflare are not tested:
  the test machine cannot make a tunnel to a domain. The server did not run for 7 days.
- **A script played, not a person.** The scripts of plan 0006 played, with no change to
  how they play. The slow script waits 0.5 to 1.1 seconds before each tap.
- **The browser of the play tests is Chromium** at 390 x 844 with real touch events, on
  one machine with 4 cores. The server, the browser and the fast clients run on the same
  machine. Chromium draws with software: the frame times of the slow phone test are of
  this machine, not of a phone.
- **The pictures of the stores come from Chromium**, not from the apps. The apps show the
  same page, with no address bar.
- **The privacy text and the answers for the stores are not legal advice.** The owner must
  read them, and the consoles can ask new questions on the day.

## Things that can confuse a player

1. **A long walk after food.** After a lock, the new body comes out at the nest. When the
   colony has fewer spare bodies than players, the guide sends the body to a pile first
   ("share the work", plan 0005). The body brings the food back to the nest, and the
   colony then crosses. The walk to the new front is long: 20.5 to 30 seconds with no lock
   in 4 of 6 runs of the slow test. The guide shows a target all that time, but a person
   can feel that the game sends them far away from the bridge.
2. **The world behind the title moves, and the page plays no sound** until the person taps
   "Play": the browser does not permit sound before a tap.
3. **"Play as" and a name** on the title screen: a new person sees only "Play". After
   "Forget me", the name changes, and the person can think that the game lost their
   bodies. The text of "Forget me" says this.
4. **The screen "The game server does not answer" goes by itself** when the server comes
   back: the socket tries again each second. A person who looks away can think that
   nothing happened.
5. **The sign "Connecting" is at the top of the screen**, where the card of a crossing
   also shows. For a moment both can show at one place (picture `lost-connecting.jpg`).
6. **The ring of a claim** is thin. A person can see an open cell with a ring in another
   color, and not know that another player goes there. The guide does not show such a
   cell while a free one is there, thus the person rarely goes to it.
7. **Too many joins from one network**: a family or a school behind one address gets "Too
   many joins from this network" after 10 joins in one minute. A page that only looks
   (the title screen) also counts.
8. **The names of helpers and players can cover each other** when the bodies stand close
   together (the picture `play-phone-3-story.jpg`, at the top left).
9. **The title screen of an iPad** has the same sizes of text as on a phone: the words are
   small in the middle of a large screen (the pictures `ios-ipad-*.jpg`).

## The open items of the owner (section 3)

All the items of section 3 are still open. The build uses the defaults in brackets:

1. **The name of the game.** It is "Colony", in one place: `priv/static/js/version.js`.
2. **The machine of the server, the named tunnel and the domain.** Tested only in a Debian
   12 container on the test machine. Then put the address in `app/app.config.json`
   (now `https://colony.example.org`) and in `COLONY_HOST`.
3. **The developer accounts and the keys for signing**, in the secrets of the repository
   (names in `docs/store.md`, section 1). The workflows now skip the signed builds.
4. **The tag `v0.1.0` of `sntran/boids`.** The dependency stays on the commit `f9cabbc`.
5. **The email address for contact.** Now `privacy@example.com`, marked as a placeholder in
   `priv/static/privacy.html` and in `docs/store.md`.
6. **The forms of the stores, the testers, and the review.** The answers are in
   `docs/store.md`.
7. **A play on a phone.**

## 5.1 Automatic tests

`mix test`: 152 tests pass in about 240 seconds (1 slow test is excluded, as before). They
include the 8 models of the contracts (3,262 states) and the monitor of the contract.

| Test of the plan | File | Result |
|---|---|---|
| 1. Claims: the farther player gets another cell; a claim ends at a lock, at a change of the guide and after 8 s; the guide of the page and of the server are the same | `test/claims_test.exs` (7 tests), `test/guide_test.exs` (the guide of the page and of the server for 225 bodies, with claims) | **Met.** |
| 2. No "stand" take in the 3 s after a crossing | `test/food_test.exs` | **Met.** The count of the stand starts after the 3 seconds. |
| 3. An old version of the protocol gets `update` | `test/stores_test.exs` | **Met.** |
| 4. Person 21 gets `full` | `test/stores_test.exs` | **Met.** A page that only looks still gets in. |
| 5. After "Forget me" and a save, no file has the old name or the secret number, except the copies from before | `test/stores_test.exs` | **Met.** The world file, the records (JSON) and the next copy. |
| 6. Join 11 of one minute from one address is refused | `test/stores_test.exs` | **Met.** The answer is `limit`. |
| 7. The copies: one after an hour (a fast clock), the old copies go after their days, a server starts from a copy | `test/stores_test.exs` | **Met.** |
| 8. The tests of plan 0006, and the contracts | all | **Met.** |

The claims are not in the contracts: the contracts have no guide, and a claim changes only
the guide (decision 255).

## 5.2 Load test

`mix colony.load`: a world of 25 crossings and 2,000 locked bodies, 150 carriers, 200 spare
bodies, 20 clients and 8 helpers, 5 minutes, with `:cells`. The runs were one after the
other, with nothing else on the machine.

| | Plan 0006 | First version of the claims | `mix phx.server` | Release (`bin/server`) | Target |
|---|---|---|---|---|---|
| Ticks of the server | 3,000 in 300 s | 3,000 in 300 s | 3,000 in 300 s | 3,000 in 300 s | 10 each second |
| Tick time, median | 1.04 ms | 13.13 ms | 10.38 ms | 9.86 ms | |
| Tick time, 95th percentile | 2.53 ms | 45.78 ms | **21.9 ms** | **19.48 ms** | **Met**: 50 ms or less |
| Tick time, 99th percentile | 11.76 ms | 69.27 ms | 46.58 ms | 42.26 ms | |
| Tick time, maximum | 240 ms | 331 ms | 287 ms | 297 ms | (a crossing in the long world) |
| Memory of the VM, maximum | 213 MB | 199 MB | 208 MB | 171 MB | |
| Bytes each second for each client, maximum | 4,991 | 5,169 | **5,163** | **5,134** | **Met**: 30,000 or less |

**The claims cost time.** To give each open cell to the nearest player, the server must
know the guide of each player: a search on foot. In the long world of the load test, one
search visits about 950 cells, in about 0.9 ms. The first version searched in each tick
for each player whose cell, locks or claims changed: 13 to 17 searches in each tick. Now
the server makes 6 searches or fewer in each tick, and the claims of the other players
change the key of the guide only while an open cell has no claim (decision 256). The 95th
percentile went from 45.8 ms to 21.9 ms. It is still about 8 times the time of plan 0006,
but less than half of the target.

## 5.3 Play tests

All the play tests ran in Chromium at 390 x 844 with real touch events, with the scripts
of plan 0006, with no change to how they play. The pictures are in
[`0007/`](0007/).

### 1. One slow player and 5 fast clients

`FAST=5 TRACE=1 node test/play/run.mjs slow`: one slow new player in the browser, 5 fast
clients with no browser, 10 minutes, no helper. I ran the three seeds two times: the first
group before two fixes (the arrow at a crossing, decision 287, and the picture that stopped
the page, decision 288), the second group with the last code.

| Group | Seed | Slow player: locks | Crossings | Food at the nest | The longest time with no lock and 5 spare bodies or more | No guide and no bright button | Body held (stick pushes, body in 0.5 cells) |
|---|---|---|---|---|---|---|---|
| 1 | 2027 | 89 | 15 | 6,442 | **30.0 s** (to 134 s) | 2.9 s | 1.2 s |
| 1 | 11 | 100 | 16 | 7,182 | 14.9 s | 3.0 s | 1.4 s |
| 1 | 42 | 88 | 16 | 6,591 | **24.1 s** (to 179 s) | 0.4 s | 1.4 s |
| 2 | 2027 | 103 | 17 | 7,615 | 17.7 s | 0.4 s | 1.6 s |
| 2 | 11 | 100 | 16 | 7,022 | **20.5 s** (to 126 s) | 0.4 s | 1.2 s |
| 2 | 42 | 91 | 15 | 6,427 | **27.6 s** (to 182 s) | 0.5 s | 1.3 s |

Each fast client made 171 to 250 locks. **Never more than 20 s with no lock: not met in 4
of 6 runs.** Plan 0006 had 16.7, 31.5 and 26.8 s.

**The cause of each long time is the same, and it is not a race.** The trace has one line
each second. In each of the 4 runs:

1. The slow player locks at the front of the bridge. The new body comes out 15 to 20 rows
   back, where the spare bodies wait.
2. The colony has fewer spare bodies than players (6 players, 3 to 5 spare bodies). Thus
   "share the work" (plan 0005) puts the pile first: the guide shows the pile, and the
   body takes food 2 to 3 seconds later.
3. The guide shows the nest. The nest is at the foot of the last bridge, 15 to 20 rows
   further back. The walk with the food takes 5 to 6 seconds.
4. Meanwhile the spare bodies come out of the food, and the fast clients cross the river.
   The guide shows the next open cell, at the front, 35 to 60 rows to the north. The walk
   takes 11 to 19 seconds.

In seed 42 of group 2, for example: the lock at 155 s, the food at 158 s, the nest at
163 s, the walk to 182 s, then the lock. The guide showed one target for all that time
(0.5 s at the most with no guide), and the body was never held (1.3 s at the most).

**The fault of plan 0006 is gone.** In plan 0006, the guide of the slow player went from
one open cell to another one 20 rows back, and a fast client locked each one first. In
these traces, the target of the guide stays the same from the new body to the lock. The
claims work.

To meet the target, a rule must change, and the plan does not permit a new rule (section
7). These are my proposals, for the owner:

- "Share the work" does not send a body to a pile when the nest is farther than the open
  cell. Or the pile rule counts only the players near the pile.
- The new body comes out near the nest when the guide shows the pile.
- The measure does not count the time with food, as the plan 0007 goal says "with nothing
  to do".

**No "stand" take in the 3 seconds after a crossing: met** in the 6 runs. The server
logs each crossing (decision 289), and the test compares the ticks.

**The reasons of all the food takes** (the log of the server, all the players):

| Group | Seed | Guide | Stand | Food takes of the slow player |
|---|---|---|---|---|
| 1 | 2027 | 28 | 1 | 3: 1 "stand" (tick 241), 2 "guide" |
| 1 | 11 | 18 | 0 | 0 |
| 1 | 42 | 28 | 0 | 3 "guide" |
| 2 | 2027 | 16 | 0 | 1 "guide" |
| 2 | 11 | 19 | 0 | 2 "guide" |
| 2 | 42 | 28 | 0 | 3 "guide" |

**The "stand" take with no crossing near it (4.2).** One occurred, in the first run (seed
2027, tick 241, about 8 seconds after the crossing of river 2). Its cause is the test: the
first time that the body is on a pile with no food, the test made a picture with a stop of
the page of about 3 seconds (the trace has no line from 22.0 to 25.8 s). The page sends
no move during the stop, and the body stands on the pile for more than 1 second. Now the
test makes the picture with no stop (decision 288). In the 5 later runs: no "stand" take of
any player. The plan 0006 runs made the same picture, but only in seed 2027: thus this does
not explain the two "stand" takes of plan 0006 in seeds 11 and 42 (2 to 3 seconds after a
crossing). The pause of 4.2 covers those.

**The body never takes food while the guide does not show the pile** (plan 0005): met in 5
of 6 runs. The one take is the "stand" take above. **The fast clients never take food while
their guide does not show the pile**: met in 5 of 6 runs. In seed 42 of group 2, one fast
client took food with the reason "guide" of the server while the guide of its page showed
another target. The test did not print the details of that take; it prints them now.

### 2. The dead screen

`node test/play/run.mjs deadscreen`: 4 carriers, 3 spare bodies and one fast player, 3
minutes, with the last code. The targets of plan 0006.

| Seed | Locks | Crossings | Food | The longest time with no lock and 5 spare bodies or more | Body held | No guide and no bright button | Food takes |
|---|---|---|---|---|---|---|---|
| 2027 | 72 | 3 | 356 | 5.6 s | 0.9 s | 0.4 s | 3 "guide" |
| 11 | 81 | 4 | 512 | 4.2 s | 0.9 s | 0.4 s | 1 "guide" |
| 42 | 71 | 3 | 364 | 5.5 s | 0.9 s | 0.4 s | 1 "guide" |

**Met**: 12 of 12 targets. The first run, before the arrow at a crossing (decision 287),
had 3.1 s with no guide and no bright button in seed 42 (the target is less than 3 s): the
camera showed the bridge for 3 seconds with no arrow.

### 3. A new person

The test opens a new page (a new person, with no secret number), waits for the title
screen, and taps "Play". Then the script of the new player plays. The world has 2 helpers.

| Run | The first lock after the tap |
|---|---|
| Seed 2027 | 3.2 s |
| Seed 11 | 2.1 s |
| Seed 42 | 3.4 s |
| Seed 2027, with the pictures (each picture stops the script for a moment) | 8.0 s |

**Met**: 15 seconds or less. The title screen showed "Colony", "Bring the colony across the
rivers. Your body is the bridge." and "Play".

| Title | 0 s | 2 s | 5 s | 10 s |
|---|---|---|---|---|
| ![](0007/newperson-title.jpg) | ![](0007/newperson-00s.jpg) | ![](0007/newperson-02s.jpg) | ![](0007/newperson-05s.jpg) | ![](0007/newperson-10s.jpg) |

At 0 s the body is at the nest, and the arrow points to the open cell. At 5 s the body is
at the bank, next to Helper 2. At 10 s the first lock is done, and the new body comes.

### 4. A lost connection

| Step | Result |
|---|---|
| The server stops: the sign "Connecting" shows, and the world is dim | **Met.** 1.55 s after the start of the stop (target: 2 s or less). |
| The server answers again after 10 s: the sign goes | **Met.** 0.46 s (target: 2 s or less). |
| The server stops for 40 s: the screen "The game server does not answer." shows | **Met.** After 30.1 s. |
| "Try again" with the server still stopped | The page loads again (the service worker has the files), and the screen comes back after 5.05 s. |
| The server starts again; "Try again" | **Met.** The title shows "Play as Sunny Pebble 59". After "Play", the same person plays. |

In an earlier run, the page connected by itself before the test tapped "Try again": the
socket tries again each second. Both are correct.

| "Connecting" | "Does not answer" |
|---|---|
| ![](0007/lost-connecting.jpg) | ![](0007/lost-no-answer.jpg) |

### 5. No network

The page opened one time with the network (the service worker keeps the files). Then the
browser was offline, and the page opened again.

| Step | Result |
|---|---|
| Offline from the start: the screen of 4.3 shows, not a browser error | **Met.** "No network." with "Try again". |
| The network comes back; "Try again" | **Met.** The page loads again, the title shows, and "Play" starts the game. |
| The page has no error | **Met.** |

![](0007/offline-start.jpg)

In the first run, the words of the title showed through the screen. Now the screen hides
the title (decision 292).

### 6. A slow phone

`node test/play/run.mjs slowphone`: the processor of the page 4 times slower
(`Emulation.setCPUThrottlingRate`), 390 x 844, 19 fast clients and the person: 20 players.
The frame time is measured three times while the script plays, with 1 canvas pixel for
each page pixel.

| Measure | Median | 95th percentile |
|---|---|---|
| After 30 s | 59.4 ms | 76.0 ms |
| After 60 s | 76.8 ms | 105.1 ms |
| After 90 s | 70.4 ms | 102.9 ms |

**Not met as measured**: the median is 70.4 ms (target: 33 ms or less).

**The cause is the test machine.** It has no graphics card. Chromium then composites the
page with software: in each frame it reads back the picture of the WebGL canvas and waits
for the software drawing (decision 295). A trace of 52 frames:

| Part of each frame, main thread of the page | Time |
|---|---|
| All the work | 55.9 ms |
| The read back of the picture (`GLES2::ReadPixels`), with the wait for the software drawing | 37.7 ms |
| **The page** | **18.2 ms** |
| of that: the code of the page | 7.3 ms |
| of that: style and layout | 3.7 ms |
| of that: paint | 3.4 ms |

With the processor 4 times slower, the work of the page is 18.2 ms in each frame: less
than the 33 ms of the target. A phone composites with its GPU, with no read back. The
time of the GPU of a phone is not in this test. Without the slower processor, this
machine needs 38 to 50 ms for a frame at 1 pixel for each page pixel, and 21 to 23 ms with
a quarter of the pixels: the drawing with software is the large part.

I found and fixed one fault of the page with this test: `project` read the size of the
canvas after each change of a label, and the browser did the layout again for each label
(decision 294).

### 7. The apps

The workflows `android.yml` and `ios.yml` run in each push of the branch. Each makes the
Capacitor project (`npx cap add`), builds the app for the emulator or the simulator,
starts it with the game server of the branch (2 helpers), and makes 3 screenshots. The
test builds connect with no TLS to the server of the runner, draw fewer pixels on iOS
(`SCALE`), and tap "Play" by themselves (`PLAY_AFTER`).

| | Android | iOS |
|---|---|---|
| Runner | ubuntu-24.04, emulator API 35, Pixel 7 (1080 × 2400) | macos-26, simulator iOS 26.5, iPhone 17 (1206 × 2622) |
| Last run | Run 46465862769, commit `2b29284` (the second try of the job) | Run 46465862714, commit `2b29284` |
| Build | `assembleDebug`, target API 36 | `xcodebuild` for the simulator |
| Signed build | Skipped: no keys | Skipped: no keys (only on a start by hand) |

| Android: title | Android: game | Android: no network |
|---|---|---|
| ![](0007/apps/android-title.jpg) | ![](0007/apps/android-game.jpg) | ![](0007/apps/android-no-network.jpg) |

| iOS: title | iOS: game | iOS: the server does not answer |
|---|---|---|
| ![](0007/apps/ios-title.jpg) | ![](0007/apps/ios-game.jpg) | ![](0007/apps/ios-no-answer.jpg) |

The simulator of iOS cannot turn its network off: the third iOS picture is the screen of a
stopped server. The Android emulator turns on airplane mode, and a rule of its firewall
refuses the connection to the server (decision 291).

**The first runs found 6 faults**, now fixed:

1. The Android emulator said "no network" at each start while the socket was open. The page
   then showed "No network" and loaded again and again (decision 282).
2. The page showed the key help (W A S D) on the phone while it loaded (decision 286).
3. The words of the title showed through the screens of the connection (decision 292).
4. The emulator kept the connection to the server open with Wi-Fi and data off (decision
   291).
5. The launcher of the slow emulator stopped to answer, and the system put a dialog over
   the app (decision 293).
6. The iOS simulator of the runner is very slow: 1.5 to 9.5 minutes to start, and the
   start of the app came too early (decisions 290 and 297).

**Two faults of the runners stay.** Maven Central answered 429 (too many requests) to the
Android workflow in 3 of 6 runs, also after 3 tries in each run (decision 296). A second
try of the job passed in 2 of them.
The iOS simulator of the runner is slow: in the first iOS picture of an earlier run, the
sign "Connecting" showed, because the page got the ticks late.

## The pictures of the stores

`node test/play/store.mjs` makes the screenshots, and `mix colony.icons --out DIR` the icons
and the feature graphic. All are in [`0007/store/`](0007/store/). The sizes are those that
the consoles ask for on 30 November 2026 (`docs/store.md`, section 5):

| Store | Picture | Size (pixels) | Files |
|---|---|---|---|
| Google Play | App icon | 512 × 512 | `icon-512.png` |
| Google Play | Feature graphic | 1024 × 500 | `feature-1024x500.png` |
| Google Play | Phone screenshots | 1080 × 1920 | `play-phone-1-title.jpg`, `-2-game.jpg`, `-3-story.jpg` |
| Google Play | 10-inch tablet screenshots | 1440 × 2560 | `play-tablet-1-title.jpg`, `-2-game.jpg`, `-3-story.jpg` |
| App Store | App icon | 1024 × 1024 | `icon-1024.png` |
| App Store | iPhone 6.9-inch screenshots | 1320 × 2868 | `ios-iphone-1-title.jpg`, `-2-game.jpg`, `-3-story.jpg` |
| App Store | iPad 13-inch screenshots | 2064 × 2752 | `ios-ipad-1-title.jpg`, `-2-game.jpg`, `-3-story.jpg` |
| The web | Icons of the manifest and of iOS | 180, 192, 512, maskable 512 | `icon-180.png`, `icon-192.png`, `icon-maskable-512.png` |

The PNG files have no alpha, and the screenshots are JPEG files. The screenshots come from
Chromium at the size of each screen, not from the apps: the apps show the same page.

| Phone: title | Phone: game | Phone: story |
|---|---|---|
| ![](0007/store/play-phone-1-title.jpg) | ![](0007/store/play-phone-2-game.jpg) | ![](0007/store/play-phone-3-story.jpg) |

The first pictures showed the date 1/1/1970 in the story: the first person of a new world
got the date 0 (decision 298). Now the date is correct.

## 5.4 The install

A new Debian 12 container in Docker, with systemd as its first process, on the test
machine (Debian 13 does not start with systemd on the cgroup version 1 of this machine:
decision 273). The commit `26eb124`. The log of the steps:

| Step | Result |
|---|---|
| `sh scripts/install.sh` (port 4400) | **Met.** The packages, the user `colony`, beam.com with its SHA-256, the release, the settings, the service of systemd. Exit 0 in 27 seconds. |
| The service starts, and starts with the machine | **Met.** `active`, `enabled`. |
| `/health` answers | **Met.** `{"version":"0.1.0","tick":0,"last_copy":"2026-11-30T16:32:16Z","persons":0}`. The first copy was made at the start. |
| A client joins (`mix colony.join`, the WebSocket client of the load test) | **Met.** The join "ok", the name "Sandy Sprout 51", 80 ticks in 8 s. |
| The server stops and starts again with the same world | **Met.** "World saved", then "World loaded". A join after the restart got the next name ("Steady Leaf 89"): the person of the first join was still in the world. |
| `kill -9` of the server | **Met.** systemd started it again (`NRestarts=1`). |
| A reboot of the container | **Met.** The service was active again. |
| The server starts from a copy | **Met.** `copies/hours/2026-11-30T16.bin` to `world.bin`, then "World loaded". |
| The install script a second time | **Met.** Exit 0. The settings and the world stay; the release before is in `release.old`. |

The machine of the plan (an LXC container on Proxmox) and the named tunnel of Cloudflare
are not tested (see "What these tests do not show").
