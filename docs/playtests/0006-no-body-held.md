# Play test 0006: No body is held, and workers that flock

This is the report of the tests of [plan 0006](../plans/0006-no-body-held.md), section 5.
The decisions that the plan does not make are items 225 to 251 of
[`docs/decisions.md`](../decisions.md).

## Summary

| Target | Result |
|---|---|
| 5.1.1 A body on a locked cell with water on three sides gets to the open cell in 10 s or less | **Met.** 36 places, 1.9 s at the most. With the code of plan 0005, 29 of the 72 places of tests 1 and 2 do not get there. |
| 5.1.2 A body in a pocket of the bank, the same | **Met.** 36 places, 2.1 s at the most. |
| 5.1.3 An aim that is not in a straight line: `around()` goes to the center of the next cell or of its own cell | **Met.** |
| 5.1.4 Boids: no worker in water in 10 minutes with 5 fast players | **Met.** 0 positions in water in 6,000 ticks with 5 helpers, and 0 in the play tests with 5 fast clients. |
| 5.1.4 Boids: the same seed gives the same positions after 1 minute | **Met.** All the positions are equal, to the last bit. |
| 5.1.4 Boids: a save and a load keep each worker at its position | **Met.** |
| 5.1.5 The tests of plan 0005 and the contracts | **Met.** 139 tests pass. 8 models, 3,262 states. The monitor of the contract runs 2 more seeds with boids. |
| 5.2 Load test with `:cells`: p95 of the tick 50 ms or less, 30 KB each second or less | **Met.** 2.53 ms, 4,991 bytes each second. |
| 5.2 Load test with `:boids` | **Met.** 19.17 ms, 25,054 bytes each second. |
| 5.3.1 Dead screen, seed 11, 10 runs: no time of 30 s or more with no lock and 5 spare bodies or more | **Met.** 7.2 s at the most. 10 more runs: 7.0 s at the most, and the body was never held for 1 s or more (0.9 s at the most). |
| 5.3.2 Dead screen, seeds 2027 and 42, 5 runs each | **Met.** 6.4 s at the most. |
| 5.3.3 One slow player and 5 fast clients, `:cells`: the body never takes food while the guide does not show the pile | **Not met.** 1 take in 2 of 3 seeds (seeds 11 and 42), reason "stand", 2 to 3 seconds after a crossing. Seed 2027 met it. |
| 5.3.3 The same: never more than 20 s with no lock and 5 spare bodies or more | **Not met.** 16.7 s (seed 2027), 31.5 s (seed 11) and 26.8 s (seed 42). |
| 5.3.4 The same with `:boids`: the targets of test 3 | **Not met.** 57.6 to 69.1 s with no lock, and 1 take with the reason "stand" in 3 of 4 runs. |
| 5.3.4 Boids: the food at the nest is 90 % or more of the food with `:cells` | **Not met.** 83 % and 93 % (seed 2027, two runs), 101 % (seed 11), 78 % (seed 42). With 5 helpers in place of the scripts: 101 %, 99 % and 94 %. |
| 5.3.4 Boids: no carrier with a goal stands still for 3 s or more | **Met.** 0.3 s at the most, 3 seeds. |
| 5.3.4 Boids: on a bridge of one cell, carriers go in the two directions | **Met.** 9,684 to 12,396 moves to the north and 5,151 to 8,386 to the south in 10 minutes, 3 seeds. |
| 5.3.5 Pictures of a bridge with carriers in the two directions, `:cells` and `:boids` | See [5. What a person sees](#5-what-a-person-sees). |
| 4.4 The session runs the last commit of the branch, and one person joins it | **Not met: no person joined.** Run 46360471522 ran the commit 4534cfd, and a test player joined through the tunnel and got 600 ticks in 60 s. See [The session](#the-session). |
| 4.4 The button of a new name is dim for 2 s; the strip of the story is 44 pixels wide for a finger | **Met.** The test `names`: dim 1.5 s after the tap, bright after 2.6 s, and a tap on the dim button does not change the name. The test `longstory`: the taps on the strip move the view, as before. |

One number of the plan changed: the largest speed of a boid is 12 cells each second (the
plan says 4). The arrival stays 0 (in a cell of the goal). See
[The speed of the boids](#the-speed-of-the-boids).

**The library `boids` needs no change.** I measured with the commit `58fd763`, the head of
`main` when I started. Later the history of `main` was written again, and a new clone
cannot get `58fd763`. The dependency is now `f9cabbc`: the same merge in the new history,
with the same tree, thus the same code (decision 233).

## What these tests do not show

Read this first.

- **A script played, not a person.** The scripts are the scripts of plan 0005. At a
  crossing, the camera shows the full bridge and the mark and the arrow do not show for
  about 2 seconds: the script then does not push the stick. A person can push on. This is
  the cause of 3 of the 5 food takes with the reason "stand" (see test 3).
- **The targets of the slow player are from plan 0005, where it played alone.** With 5
  fast clients, the fast clients lock most of the open cells. The slow script waits 0.5 to
  1.1 seconds before each tap, and it loses the race for each cell that a fast client
  also goes to.
- **The food of boids against cells changes much from run to run.** Seed 2027 with boids
  gave 5,859, 6,507 and 6,646 food in three runs. With cells, 7,024 and 7,035. With
  helpers (the same moves in each run), the food is 94 % to 101 % of cells.
- **No real phone.** Chromium draws with software at 390 x 844, on one machine with 4
  cores. The server, the browser and the fast clients run on the same machine.
- **The page draws a worker on a straight line between two positions.** In one look of 90
  seconds, one worker of 48 was on the water on the screen for a moment. Most likely the
  line between two positions on land went across a corner of water. The server counts its
  own positions, and they were never in water.
- **The window of the grid of the boids** was 98 rows at the most in the world that I
  measured (5 crossings). The later rivers are 27 rows wide: by my count the window is
  then about 115 rows. No test came to the limit of 148 rows.
- **No person joined the session.** A test player joined through the address of the
  tunnel and got all the ticks. See [The session](#the-session).

## 5.1 Automatic tests

`mix test`: 139 tests pass, in 170 to 220 seconds (1 slow test is excluded, as before).

| # | Test | Result |
|---|---|---|
| 1 | A body on a locked cell with water on three sides (`test/held_test.exs`) | **Met.** 3 worlds, 36 places on circles around the cell. All get to the open cell in 1.93 s or less. In 2 places, the rule of a held body moved the body. |
| 2 | A body in a pocket of the bank | **Met.** 3 worlds, 36 places. All get there in 2.13 s or less. In 2 places, the rule of a held body moved the body. |
| 3 | The aim of the route is not in a straight line from the body | **Met.** The line from the body to the aim goes across the water (3 or more of 20 points). `around()` moves the body nearer to the center of the next cell or of its own cell, and the body stays on one of the two cells. |
| 4 | Boids (`test/flock_test.exs`) | **Met.** 10 minutes, 5 helpers (seed 5): 6 crossings, 318 locked bodies, 60 carriers, 1,735 food, 0 positions in water, and each position is on the cell of the worker. Two worlds of seed 9 with 3 helpers have the same positions after 600 ticks. A save after 400 ticks and a load: each worker has its position, its kind and its load, and the boids start there. The cells of the grid of the boids have the centers of the cells of Colony (to 1e-9). A client that reads each tick has each position to 0.0011. |
| 5 | The tests of plan 0005 and the contracts | **Met.** |

The tests 1 to 3 run the code of the page in Node.js (`test/js/held.mjs`) on small worlds.
With the code of plan 0005, 29 of the 72 places of tests 1 and 2 did not get to the open
cell in 10 seconds.

### Contracts

`mix colony.contracts` checks 8 models: Bridge 147 states, BridgeWide 711, BridgeOpen 29,
BridgeOneWide 8, BridgeTwoWide 3, BridgeThreeWide 4, BridgeNineRows 632, Colony 1,728.
All the rules hold. No rule of a contract changed (decision 245): the contract does not
have the places of the workers, and a boid is only on cells where a body can be. The
monitor of the contract runs seeds 5 and 6 with boids, and they obey the contract.

## 5.2 Load test

`mix colony.load`: a world of 25 crossings and 2,000 locked bodies, 150 carriers, 200 spare
bodies, 20 clients and 8 helpers, 5 minutes. The two runs were one after the other, with
nothing else on the machine.

| | `:cells` | `:boids` | Target |
|---|---|---|---|
| Ticks of the server | 3,000 in 300 s | 3,000 in 300 s | 10 each second |
| Tick time, median | 1.04 ms | 10.37 ms | |
| Tick time, 95th percentile | **2.53 ms** | **19.17 ms** | **Met**: 50 ms or less |
| Tick time, 99th percentile | 11.76 ms | 30.29 ms | |
| Tick time, maximum | 240 ms | 231 ms | (a crossing in the long world) |
| Memory of the VM, maximum | 213 MB | 243 MB | |
| Bytes each second for each client, maximum | **4,991** | **25,054** | **Met**: 30,000 or less |
| Food at the nest at the end | 12,125 | 11,927 | |

With boids, a client gets about 20 KB more each second: the positions of the workers that
moved. The numbers of the workers did not change.

## 5.3 Play tests

`node test/play/run.mjs` in Chromium at 390 x 844 with real touch events. The scripts are
the scripts of plan 0005.

### 1 and 2. The dead screen

4 carriers, 3 spare bodies, no helper, one fast player, 3 minutes. Seed 11 ran 10 times,
and seeds 2027 and 42 ran 5 times each (the two tests at one time, on two ports).

| Seed | Run | Locks | Crossings | Food | The longest time with no lock and 5 spare bodies or more | The same, with the stick pushing | The longest time with no guide and no bright button | Food takes (server) | Held body moved |
|---|---|---|---|---|---|---|---|---|---|
| 11 | 1 | 80 | 4 | 474 | 3.6 s (from 118 s) | 3.2 s | 0.4 s | guide 1 | 5 |
| 11 | 2 | 79 | 3 | 424 | 3.3 s (from 166 s) | 2.9 s | 0.4 s | guide 1 | 5 |
| 11 | 3 | 84 | 4 | 525 | 7.2 s (from 108 s) | 7.0 s | 0.4 s | guide 2 | 5 |
| 11 | 4 | 83 | 4 | 498 | 6.4 s (from 108 s) | 6.4 s | 0.4 s | guide 2 | 7 |
| 11 | 5 | 80 | 4 | 442 | 3.7 s (from 167 s) | 3.3 s | 0.4 s | guide 1 | 4 |
| 11 | 6 | 81 | 4 | 487 | 3.2 s (from 169 s) | 2.9 s | 0.4 s | guide 1 | 5 |
| 11 | 7 | 77 | 4 | 432 | 3.3 s (from 154 s) | 3.0 s | 0.4 s | guide 1 | 2 |
| 11 | 8 | 80 | 4 | 462 | 2.9 s (from 175 s) | 2.5 s | 0.5 s | guide 1 | 2 |
| 11 | 9 | 81 | 4 | 457 | 3.1 s (from 162 s) | 2.8 s | 0.4 s | guide 1 | 3 |
| 11 | 10 | 81 | 4 | 482 | 2.9 s (from 169 s) | 2.5 s | 0.4 s | guide 1 | 6 |
| 2027 | 1 | 66 | 3 | 326 | 3.9 s (from 64 s) | 3.9 s | 0.7 s | guide 3 | 3 |
| 2027 | 2 | 64 | 3 | 310 | 2.8 s (from 167 s) | 2.6 s | 0.7 s | guide 1 | 2 |
| 2027 | 3 | 67 | 3 | 335 | 4.3 s (from 64 s) | 4.3 s | 0.6 s | guide 3 | 5 |
| 2027 | 4 | 71 | 3 | 356 | 5.4 s (from 63 s) | 5.4 s | 0.5 s | guide 3 | 4 |
| 2027 | 5 | 66 | 3 | 334 | 3.5 s (from 64 s) | 3.5 s | 0.4 s | guide 3 | 2 |
| 42 | 1 | 72 | 3 | 364 | 5.2 s (from 78 s) | 5.2 s | 2.6 s | guide 1 | 5 |
| 42 | 2 | 71 | 3 | 364 | 4.8 s (from 78 s) | 4.8 s | 0.7 s | guide 1 | 6 |
| 42 | 3 | 71 | 3 | 351 | 4.8 s (from 78 s) | 4.8 s | 2.4 s | guide 1 | 6 |
| 42 | 4 | 71 | 3 | 368 | 4.9 s (from 78 s) | 4.9 s | 2.4 s | guide 1 | 8 |
| 42 | 5 | 68 | 3 | 343 | 6.4 s (from 141 s) | 6.4 s | 2.4 s | guide 1 | 6 |

All 60 targets are met (30 in each file): no time of 30 seconds, the player always has a
guide or a bright button (less than 3 s), and the page has no error. Plan 0005 had 4 runs
of 13 with a held body on seed 11, with 17 locks in such a run. Now seed 11 makes 77 to 84
locks and 4 crossings in 9 runs, as in the appendix of the plan (81 to 85 locks, 4
crossings). Run 2 made 79 locks and 3 crossings: the fourth crossing did not come in the 3
minutes. The rule of a held body moved the body 2 to 8 times in each run.

**Is the body ever held?** (section 8, item 1) The numbers above show it only through
the time with no lock. Thus I added a direct measure (decision 249): the longest time that
the stick pushes to an open cell or a pile and the body stays less than 0.5 cells from one
point. I ran seed 11 ten more times with it:

| Run | Locks | Crossings | Food | The longest time with no lock and 5 spare bodies or more | The longest time that the stick pushed and the body stayed in 0.5 cells | No guide and no bright button | Held body moved |
|---|---|---|---|---|---|---|---|
| 1 | 84 | 4 | 538 | 7.0 s | 0.9 s at [32.80, 67.96] | 0.4 s | 7 |
| 2 | 85 | 4 | 538 | 6.5 s | 0.9 s at [37.29, 46.32] | 0.4 s | 7 |
| 3 | 77 | 4 | 434 | 3.3 s | 0.8 s at [32.70, 68.40] | 0.4 s | 3 |
| 4 | 82 | 4 | 487 | 5.5 s | 0.9 s at [36.86, 24.69] | 0.4 s | 7 |
| 5 | 77 | 4 | 410 | 4.4 s | 0.9 s at [33.90, 64.55] | 0.4 s | 3 |
| 6 | 77 | 4 | 421 | 5.0 s | 0.9 s at [40.72, 42.85] | 0.4 s | 3 |
| 7 | 78 | 3 | 425 | 4.0 s | 0.9 s at [39.96, 42.03] | 0.4 s | 6 |
| 8 | 76 | 4 | 397 | 6.9 s | 0.9 s at [38.50, 44.37] | 0.4 s | 8 |
| 9 | 84 | 4 | 498 | 6.0 s | 0.9 s at [37.97, 45.23] | 0.4 s | 6 |
| 10 | 81 | 4 | 442 | 3.2 s | 0.9 s at [38.47, 44.43] | 0.4 s | 5 |

All 40 targets are met: **the body was never held** for 1 second or more (the target is
less than 3 seconds). 0.9 seconds is the time that the script pushes into the water
beside an open cell before its tap, or the 0.6 seconds of the rule of a held body and the
first step along the way. The first 10 runs of this measure counted also the wait at the
nest when the guide shows the nest (rule 4): up to 5 seconds at the center of the nest.
That is not a held body: the mark is on the body, and the script pushes a little to it.
The measure now counts only a push to an open cell or a pile.

### 3 and 4. One slow player and 5 fast clients, 10 minutes

The slow player is the browser, and the 5 fast clients run in the same world with no
browser. I ran each seed two times: first `:cells` and `:boids` at one time on two ports,
then each run alone. The table has the runs alone. The food takes are from the log of the
server: the reason "guide" (the guide of the server shows the pile) or "stand" (the body
stood on the pile for 1 second).

| | Seed 2027, cells | Seed 2027, boids | Seed 2027, boids, again | Seed 11, cells | Seed 11, boids | Seed 42, cells | Seed 42, boids |
|---|---|---|---|---|---|---|---|
| Locks of the slow player | 100 | 53 | 70 | 95 | 63 | 91 | 50 |
| Locks of the 5 fast clients | 1,053 | 954 | 1,110 | 1,038 | 1,089 | 1,054 | 868 |
| Crossings | 16 | 14 | 16 | 16 | 16 | 16 | 13 |
| Food at the nest | 7,024 | 5,859 (83 %) | 6,507 (93 %) | 6,747 | 6,832 (101 %) | 6,912 | 5,378 (78 %) |
| Food takes of the slow player with no guide to the pile | 0 | 0 | 1 | 1 | 1 | 1 | 1 |
| Food takes of all the players: guide, stand | 22, 0 | 29, 0 | 25, 1 | 26, 1 | 13, 1 | 23, 1 | 24, 1 |
| The longest time with no lock and 5 spare bodies or more | 16.7 s | **66.0 s** | **57.6 s** | **31.5 s** | **69.1 s** | **26.8 s** | **64.6 s** |
| The same, with the stick pushing | 16.2 s | 56.6 s | 47.2 s | 31.2 s | 46.1 s | 26.8 s | 44.6 s |
| The longest time with the stick pushing and the body in 0.5 cells | | | 1.4 s | | 1.9 s | 1.0 s | 1.7 s |
| Positions of boids in water | | | 0 | | 0 | | 0 |
| The longest time that a carrier with a goal stood still | | | 0.3 s | | 0.3 s | | 0.3 s |
| Moves of carriers on a bridge of one body: north, south | | | 9,684, 5,151 | | 10,533, 5,827 | | 12,396, 8,386 |

The first run of seed 2027 had the trace, and it did not have the numbers of the flock and
of a held body yet: I ran boids on seed 2027 again. An empty place is a number that the
run did not measure.

The runs at one time on two ports gave: cells 15.9, 24.2 and 14.4 s, boids 88.5, 62.8 and
68.1 s; food with boids 94 %, 102 % and 82 % of cells.

**The food takes with the reason "stand".** With the trace (`TRACE=1`) on seed 42 I saw
the moment: at 41 s a crossing came, the camera showed the full bridge, and the mark and
the arrow did not show. The script did not push, the body was on a pile, and after 1
second it took food. 3 of the 5 "stand" takes of the runs alone came 2 to 3 seconds after
a crossing (seed 11 with cells: take at 210.7 s, crossing at 208 s; seed 42 with cells:
take at 41.8 s, crossing at 39 s; seed 42 with boids: take at 40.9 s, crossing at 38 s).
For the other 2 takes (seed 11 with boids at 11.5 s, and the second run of seed 2027 with
boids at 37.2 s), no crossing was near, and I did not find the cause. With 5 fast clients,
a crossing comes each 40 seconds, and the way to the next crossing place goes across the
newest pile. Alone (plan 0005), the slow player crossed fewer rivers, and this did not
occur.

**The long times with no lock.** The body was never held: with the stick pushing, the body
stayed in 0.5 cells for 1.9 seconds at the most. The trace of seed 2027 with boids shows
the cause there: the fast clients build a wide bridge, and the guide of the slow player
goes from an open cell at the tip of the bridge (row 285) to an open cell that makes the
bridge wider, 20 rows back (row 263), and back. Each time that the body comes near its
cell, a fast client locks it first, because the slow script waits 0.5 to 1.1 seconds
before a tap. The body walks to and fro for a minute. With cells, the times were shorter
(16.7 to 31.5 s). In the trace of seed 42 with cells, the 30 seconds were a walk to a new
crossing place far away, and the food of a "stand" take that the body carried to the
nest. Why boids make the slow player lose more races, I did not prove. One difference:
with boids, a lock gives the body of the spare body nearest to the open cell by its
position, and that spare body is always at the front, so a fast client gets its next
body at the front. With helpers in place of the scripts, the two moves give the same
crossings and the same locks (below).

**The food with boids.** With 5 helpers in place of the browser and the fast clients (the
same moves in each run, 10 minutes):

| Seed | Cells: crossings, locks, food | Boids: crossings, locks, food | Boids / cells |
|---|---|---|---|
| 2027 | 5, 165, 900 | 5, 176, 913 | 101 % |
| 11 | 5, 182, 1,063 | 5, 182, 1,049 | 99 % |
| 42 | 5, 184, 1,127 | 5, 185, 1,064 | 94 % |

Thus the carriers of boids bring the food of cells with the same players. In the play
tests, the scripts made fewer locks with boids on seeds 2027 and 42, then the colony
crossed fewer rivers and got fewer carriers.

No worker was stranded: in a world of seed 42 with boids, at each minute, 0 workers had no
way to the nest and 0 were outside the window of the grid.

### 5. What a person sees

The test `bridge` (seed 2027, 30 carriers, 2 helpers): the body walks to the middle of
bridge 1 just after the first crossing and stands there. When carriers go in the two
directions, the page makes 10 screenshots 1 second apart. The numbers are the carriers on
bridge 1 in each screenshot: to the north with no food / to the south with food.

| Move | The 10 screenshots | Carriers on the bridge |
|---|---|---|
| `:cells` | [`bridge-cells-01.jpg`](0006/bridge-cells-01.jpg) to [`bridge-cells-10.jpg`](0006/bridge-cells-10.jpg) | 8/17, 5/20, 17/0, 14/8, 0/1, 8/18, 5/20, 10/1, 20/8, 22/1 |
| `:boids` | [`bridge-boids-01.jpg`](0006/bridge-boids-01.jpg) to [`bridge-boids-10.jpg`](0006/bridge-boids-10.jpg) | 0/21, 1/18, 9/0, 22/1, 12/2, 4/7, 1/17, 3/17, 7/8, 11/2 |

**Met** for the two moves: carriers in the two directions, and no error on the page.

What I see: with cells, the carriers go in one line, one cell after the other, from the
pile down to the bridge. With boids, the carriers come from the pile in a wide group and
go across the land on many lines. On the bridge, the stream to the north comes as a crowd
of carriers and spare bodies (`bridge-boids-04.jpg`: 22 carriers to the north): the
bodies are very near each other, and some cover a part of others. The carriers with food
go through that crowd to the south. In the first pictures of cells, the card of the
crossing covers the top of the screen.

## The speed of the boids

With the rules of the plan and the largest speed of 4 cells each second, the carriers
brought half of the food of cells: on saves of 3 crossings with 36 carriers, 72 of 144,
72 of 144 and 66 of 108 in 60 seconds (seeds 2027, 11 and 42). A single carrier went at
2.9 cells each second on average. The rule `flow` gives the wanted velocity minus the
velocity, thus a boid gets near its largest speed in about 1 second, and it is slower at
each turn and at each goal. In a crowd, the `separation` of radius 0.35 takes 30 % more:
with only `flow` and `walls`, the carriers brought 108 of 144.

| Largest speed, arrival | Seed 2027 (cells 144) | Seed 11 (cells 144) | Seed 42 (cells 108) |
|---|---|---|---|
| 4, 0 | 72 | 72 | 66 |
| 6, 0 | 88 | 90 | 74 |
| 8, 0 | 106 | 108 | 92 |
| 10, 0 | 129 | 130 | 105 |
| 10, 3 | 138 | 139 | 106 |
| **12, 0** | **137** | **143** | **107** |
| 12, 3 | 144 | 144 | 110 |

I use **12 cells each second and the arrival 0** (a worker gets to its goal in a cell of
the goal: the cell and the open cells beside it). The mean speed of the carriers is then
3.2 to 4.8 cells each second on the save of seed 2027: near the 4 cells each second of the
workers of now. An
arrival of 3 cells gives food to a carrier 3 cells from the pile, and a person sees that.

## Faults that I found and repaired

1. **The snapshot read the positions of the workers also with no flock**, and the server
   stopped at the first join. The full `mix test` found it.
2. **The store did not know the new atoms of a save** (`positions` and the modes of the
   workers): a server could not read such a file. A test of the save found it.
3. **A worker that the nest made in a tick had no position until the next tick.** Now a
   new worker gets its position at once.
4. **The test of the pictures of the bridge was late**: with 30 carriers, pile 1 was empty
   before the body got to the bridge, and the pictures had no carrier. Now the test waits
   for carriers in the two directions.
5. **Two play tests at one time used one save file.** Now each port has its own file.
6. **The play session could not get the library** after the history of `boids` was written
   again, and **the quick tunnel can be refused** for a time. See [The session](#the-session).

## Things that can confuse a player

1. **At a crossing, the mark and the arrow do not show for about 2 seconds.** A body that
   stops on a pile then takes food that the person did not want (reason "stand").
2. **With many fast players, the mark goes from the tip of the bridge to a cell 20 rows
   back and back again**, each time that an other player locks the cell first. The body
   walks to and fro.
3. **The rule of a held body can turn the body back to the center of its cell** for a
   moment, before it goes along the way.
4. **With boids, a worker can run at up to 12 cells each second** on a long straight way:
   three times the speed of the body of a player. The mean is 3 to 5.
5. **With boids, the workers do not walk on the lines of the cells.** The carriers go
   across the land on many lines, and the spare bodies make a crowd around the crossing
   place, not a line of one body on each cell. A person who knows the game with cells
   sees a different colony.
6. **With boids, the page can draw a worker on the water for a moment**, at a corner of
   the bank.
7. **With boids, a crowd on a bridge of one cell looks like a heap**: the bodies cover a
   part of each other (the separation of the carriers is 0.35 cells).
8. **The button of a new name is dim for 2 seconds** after a tap. It shows no time.
9. **The strip of the story takes the taps of the 44 pixels at the right edge**: a tap
   there on the view moves the view.

## Numbers that I changed

- `boids_speed`: 12 cells each second (the plan: 4). See [The speed of the boids](#the-speed-of-the-boids).
- `boids_arrive`: 0 (the plan: in the cell of the goal). Not changed.
- `boids_perception`: 1.5 cells. The plan has no number (decision 237).

No other number of the game changed.

## The session

| Target | Result |
|---|---|
| On `main`, one commit with only the workflow file: the input `worker_move` with `cells` as the default | **Met.** Commit a0ff1fe. It also changes the default branch to `feat/0006-no-body-held`. |
| The session runs the last commit of the branch | **Met.** Run 46360471522, "success", on the commit 4534cfd with `worker_move: boids`. |
| One person joins it | **Not met.** A test player joined, not a person (see below). |

Three runs were necessary:

1. **Run 46359554728 failed in 2 seconds.** The runner could not get the commit `58fd763`
   of `boids`: the history of `main` of the library was written again, and that commit is
   on no branch now. My machine had it from before. The dependency is now `f9cabbc`, with
   the same tree (decision 233).
2. **Run 46359930388 failed after 2 minutes.** The server started with boids, but the
   service of quick tunnels answered "429". The script now tries the tunnel 3 times, 30
   seconds apart.
3. **Run 46360471522 succeeded.** The tunnel answered at the first try. Then a test player
   (`mix colony.join`, new in this plan) joined through the address of the tunnel for 60
   seconds: the server gave it the name "Nimble Reed 74", and it got 600 ticks in 60
   seconds, the ticks 1 to 600 of the world. After 5 minutes the time was at its end, and
   the artifact has the world file, the records and the log of the server.

**No person joined.** I cannot read the address of the tunnel while a job runs: the log
of a job is there only at its end. A quick tunnel from my machine was also refused (429).
Thus the player that joined is the test player of the script, through the same address
and the same TLS connection as a phone. The commits after 4534cfd change only the report.

## What this version tells me about section 8

1. **"In 10 runs of the dead screen of seed 11, the body is never held":** yes. In 20 runs
   the time with no lock was 7.2 seconds at the most, and in the last 10 runs the body
   never stayed in 0.5 cells for 1 second while the stick pushed to its target.
2. **"I play on my phone, I push at the mark, and my body always gets there":** you must
   try it. The automatic tests put the body in 72 hard places by hand, and it got to the
   open cell from each of them in 2.2 seconds or less.
3. **"With boids, I see the carriers go across a bridge in two streams, the game keeps its
   pace, and the load test meets its targets":** the two streams and the load test, yes.
   The pace: with helpers, boids give the same crossings and 94 % to 101 % of the food.
   With the scripts of 5 fast clients and a slow player, the slow player locked 30 to 47 %
   fewer times, and two of four runs had less than 90 % of the food. I do not know yet if
   a person sees this.
