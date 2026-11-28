# Play test 0005: Fair food and safe names

This is the report of the tests of [plan 0005](../plans/0005-fair-food-and-names.md),
section 4. The decisions that the plan does not make are items 204 to 224 of
[`docs/decisions.md`](../decisions.md).

## Summary

| Target | Result |
|---|---|
| 4.1 Automatic tests 1 to 7 | **Met.** 126 tests and the slow test of the table, all pass. |
| 4.1.8 `mix colony.contracts` is correct | **Met.** 8 models, 3,262 states, all rules hold. |
| 4.2 Load test: tick time, 95th percentile, 50 ms or less | **Met.** 2.57 ms. |
| 4.2 Load test: each client gets 30 KB each second or less | **Met.** 4,991 bytes at the most. |
| 1. Slow player: the body never takes food while the guide does not show the pile | **Met.** 0 times, 3 seeds. |
| 1. Slow player: after the first crossing, never more than 20 s with no lock while the colony has 5 spare bodies or more | **Met.** 18.6, 16.7 and 9.0 s. |
| 1. Slow player: the times of the crossings, compared with plan 0004 | River 5 at 347, 353 and 358 s (plan 0004: 362, 350, 363). River 6 at 549, 545 and 555 s (plan 0004: 677, 525, 599). |
| 2. Fast players: no time of 30 s or more with no lock while the colony has 10 spare bodies or more | **Met.** 20.9 s at the most. |
| 2. Fast players: the rivers crossed are not fewer than in plan 0004 | **Met.** 5 players: 15, 16, 15 (plan 0004: 15, 14, 12). 20 players: 21, 20, 20 (plan 0004: 19, 19, 20). |
| 3. A player who wants to carry food | **Met.** The body stood on the pile and took food after 1.0 to 1.1 s, with the guide on an open cell. The record counts the 10 units. |
| 4. Names: a name with text does not change the name | **Met.** The reply is "error", in 3 seeds. |
| 4. Names: a new name on all the bodies, and the second browser sees it | **Met.** 3 seeds. |
| 5. The story of a long world (35 crossings): the end view, the strip, the finger | **Met.** 3 seeds. |
| 5. The picture: 4,096 pixels high or less, 3 MB or less | **Met.** 780 x 3,144 pixels, 0.53 to 0.54 MB. |
| 6. The session: `main` changed, the workflow ran 5 minutes | **Met.** Run 46187399900, "success". |

I changed no number of the game.

## What these tests do not show

Read this first.

- **A script played, not a person.** The script is the script of plan 0004. It follows the
  mark or the arrow, and it never stops on a pile on purpose. Only test 3 stands on a
  pile, with a walk that I wrote for the test. No test tells if the ring around the body
  is clear to a person.
- **The slow player never needed food.** Alone, rule 2 comes first, and the colony always
  had spare bodies: the body took food 0 times in the 3 runs. Thus the count of test 1 is 0
  also because the guide never showed a pile. The fast clients carried food 357 times.
- **No real phone.** Chromium draws with software. The picture and the view of the story
  are correct at 390 x 844, but I did not use a phone with a finger.
- **The worlds of the story test come from a script** (`scripts/make_long_world.exs`): 6
  players lock fast, with no walk. A real world of 35 crossings looks the same, but its
  names and numbers are different.
- **The session ran with no player.** Nobody opened the address on a phone.
- **The fast clients and the browser tests ran at the same time** on one machine with 4
  cores, as in plan 0004. The load test ran alone.

## 4.1 Automatic tests

`mix test`: 126 tests pass, in about 200 seconds. `mix test --only slow` (the table of the
bridges with 200 runs) passes.

| # | Test | Result |
|---|---|---|
| 1 | A body whose guide shows an open cell walks across a pile | **Met.** No food, the pile keeps its units, and the body gets to the other side (`test/food_test.exs`). |
| 2 | A body stands on a pile for 1 second, and for 0.9 seconds | **Met.** 10 ticks after the first tick on the pile: food. 9 ticks: no food. A body that goes away and comes back starts again at 0. |
| 3 | A body whose guide shows the pile touches the pile | **Met.** It takes food in the tick when it touches the pile. |
| 4 | A join with a name; `name` with text; `name` with no text; two in 1 second | **Met.** The join with the name "I TYPED THIS 123" gets a name from the lists. Text, a number, an empty text and a payload that is not a map get "error". With no text: a new name on the bodies, the story and the panel. A second message in less than 2 seconds gets "error" (`test/channel_test.exs`, `test/person_test.exs`). |
| 5 | 1,000 new persons | **Met.** 1,000 different names, all from the lists. |
| 6 | A save with a name that the lists cannot make | **Met.** After the load, the person, the bodies, the record and the story have a name from the lists. The person comes back with the secret number and has that name. |
| 7 | Rule 4 of the guide | **Met.** With no spare body and no pile that a body can walk to, the guide shows the nest. A body with no way to the nest gets no target. The guide of the page is the same as the guide of the server in 225 cases. |
| 8 | The contracts | **Met.** See below. |

A test also shows that a helper takes no food, also when it stands on a pile for 2.5
seconds, while its guide shows an open cell.

## 4.2 Load test

`mix colony.load`, as in plan 0004: a world of 25 crossings and 2,000 locked bodies, then
150 carriers, 200 spare bodies, 20 clients and 8 helpers for 5 minutes.

| | Result | Target |
|---|---|---|
| Ticks of the server | 3,000 in 300 s: 10.0 each second | 10 |
| Tick time, median | 1.20 ms | |
| Tick time, 95th percentile | **2.57 ms** | **Met**: 50 ms or less |
| Tick time, 99th percentile | 14.52 ms | |
| Tick time, maximum | 254 ms: a crossing in the long world | |
| Memory of the VM, maximum | 201 MB | |
| Bytes each second for each client | **4,991** at the most | **Met**: 30,000 or less |

## 4.3 Play tests

`node test/play/run.mjs` does the browser tests in Chromium at 390 x 844 with real touch
events. `node test/play/fast.mjs` does test 2. Each test uses the seeds 2027, 11 and 42.
The pictures are in [`0005/`](0005/).

### 1. One slow player, 10 minutes

| Target | Seed 2027 | Seed 11 | Seed 42 | Result |
|---|---|---|---|---|
| Food while the guide does not show the pile | 0 | 0 | 0 | **Met** |
| The longest time with no lock while the colony has 5 spare bodies or more, after the first crossing | 18.6 s | 16.7 s | 9.0 s | **Met** |

The times of the crossings, in seconds from the load of the page:

| River | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Seed 2027, plan 0005 | 18 | 61 | 121 | 213 | 347 | 549 |
| Seed 2027, plan 0004 | 18 | 55 | 112 | 223 | 362 | 677 |
| Seed 11, plan 0005 | 18 | 51 | 97 | 195 | 353 | 545 |
| Seed 11, plan 0004 | 17 | 50 | 96 | 192 | 350 | 525 |
| Seed 42, plan 0005 | 22 | 48 | 108 | 227 | 358 | 555 |
| Seed 42, plan 0004 | 22 | 48 | 109 | 229 | 363 | 599 |

Rivers 1 to 5 come at about the same times. River 6 comes 128 s earlier for seed 2027 and
44 s earlier for seed 42; for seed 11 it comes 20 s later. In plan 0004, the body of
seed 2027 took food on the way to the open cells of river 6. With seed 2027 the body went
across a pile 2 times, and took no food: the picture is
[`walk-across-pile.jpg`](0005/walk-across-pile.jpg).

### 2. 5 and 20 fast clients, 10 minutes

| | Seed 2027 | Seed 11 | Seed 42 |
|---|---|---|---|
| 5 clients: rivers crossed (plan 0004) | 15 (15) | 16 (14) | 15 (12) |
| 5 clients: the longest time with no lock and 10 spare bodies or more | 15.6 s | 5.9 s | 10.0 s |
| 20 clients: rivers crossed (plan 0004) | 21 (19) | 20 (19) | 20 (20) |
| 20 clients: the longest time with no lock and 10 spare bodies or more | 14.4 s | 20.9 s | 20.5 s |

| Target | Result |
|---|---|
| No time of 30 s or more with no lock while the colony has 10 spare bodies or more | **Met.** 20.9 s at the most. |
| The rivers crossed are not fewer than in plan 0004 | **Met** for each seed. |

Each client locked and carried food in each run. The clients carried food 357 times.
**3 times, a client got food while its guide did not show a pile one step before**: one
time in each of the runs 5 clients seed 11, 20 clients seed 2027 and 20 clients seed 42. A
second run of 5 clients with seed 11, with a log of each such case, had none. I did not
find the cause. Two possible causes:

- The server and the page see the number of spare bodies at different moments. When the
  colony gets fewer spare bodies than players, the guide of the server shows the pile one
  tick before the guide of the page, and a body that touches the pile in that tick takes
  food.
- A body that stops on a pile for 1 second takes food by the rule. The script stops when
  its way is blocked, and it pushes to the side only after 1 second.

The locks and the food (units) of each client:

| Run | Locks | Food |
|---|---|---|
| 5 clients, seed 2027 | 231, 235, 215, 209, 193 | 40, 30, 40, 40, 30 |
| 5 clients, seed 11 | 250, 241, 228, 205, 202 | 20, 20, 30, 30, 30 |
| 5 clients, seed 42 | 244, 221, 213, 202, 178 | 60, 50, 50, 60, 60 |
| 20 clients, seed 2027 | 91, 86, 83, 89, 83, 87, 91, 81, 87, 82, 79, 70, 72, 73, 77, 73, 75, 75, 69, 74 | 50, 50, 50, 50, 40, 30, 30, 40, 30, 30, 40, 50, 50, 40, 30, 40, 30, 30, 50, 30 |
| 20 clients, seed 11 | 86, 84, 80, 85, 83, 87, 87, 80, 72, 77, 73, 68, 79, 67, 75, 67, 71, 69, 68, 71 | 60, 50, 50, 50, 60, 50, 50, 60, 50, 60, 60, 50, 50, 50, 50, 50, 50, 50, 50, 50 |
| 20 clients, seed 42 | 85, 84, 85, 80, 91, 77, 73, 83, 80, 69, 77, 68, 70, 72, 73, 71, 73, 73, 67, 67 | 70, 70, 60, 60, 50, 50, 70, 60, 50, 54, 50, 60, 60, 50, 50, 60, 50, 50, 60, 50 |

The clients carried less food than in plan 0004: for example 5 clients, seed 2027, 30 to
40 units each (plan 0004: 90 to 104), and 20 clients, seed 2027, 30 to 50 (plan 0004: 100
to 140). In plan 0004 a body also took food when it walked across a pile.

### 3. A player who wants to carry food

The script plays to the first crossing. Then the person walks to the nearest pile with
the way on foot of the page, not with the guide, and stands on it.

| Target | Seed 2027 | Seed 11 | Seed 42 | Result |
|---|---|---|---|---|
| The guide does not show the pile | open cell | open cell | open cell | |
| The body takes food after it stands 1 second | 1.0 s | 1.1 s | 1.1 s | **Met** |
| The body brings it to the nest, and the record counts it | 10 units | 10 units | 10 units | **Met** |

The time is from the first look of the test with the body on the pile to the first look
with food: the looks are 50 ms or more apart. The ring is in
[`stand-on-pile.jpg`](0005/stand-on-pile.jpg).

### 4. Names

| Target | Seed 2027 | Seed 11 | Seed 42 | Result |
|---|---|---|---|---|
| A changed page sends "I TYPED THIS 123": the reply is "error", and the name of the person and of the bodies does not change | yes | yes | yes | **Met** |
| The button of a new name: a new name from the lists, on all the bodies | Sunny Pebble 59 to Swift Bark 68 | Nimble Root 72 to Steady Thorn 68 | Tiny Root 73 to Amber Thorn 48 | **Met** |
| The second browser sees the new name on the bodies | 3 of 3 | 3 of 3 | 3 of 3 | **Met** |

The panel with the new name is in [`name-panel.jpg`](0005/name-panel.jpg). The automatic
test 4 also sends a name in the join.

### 5. The story of a long world

Three worlds of 35 crossings (seeds 2027, 11, 42): 1,277 rows and 2,645 to 2,665 locked
bodies.

| Target | Result |
|---|---|
| The end view fills the width of the screen and starts at the newest land | **Met.** [`story-newest.jpg`](0005/story-newest.jpg) |
| A tap on the strip moves the view: the middle, and the first land | **Met.** [`story-middle.jpg`](0005/story-middle.jpg), [`story-first.jpg`](0005/story-first.jpg) |
| One finger moves the view | **Met.** |
| The numbers of the old nests do not cover each other | **Met.** In the end view, two old nests are 60 pixels or more apart, and a label that covers an other label does not show. |
| The names stay at the bottom | **Met.** |
| The picture: 4,096 pixels high or less, 3 MB or less | **Met.** 780 x 3,144 pixels: 0.54, 0.53 and 0.53 MB. It shows the newest 8 lands with the strip of all the world: [`story-picture.jpg`](0005/story-picture.jpg). |

A world of about 20 crossings or fewer fits in the picture with one canvas pixel for each
page pixel or more: then the picture shows all the world.

### 6. The session

| Target | Result |
|---|---|
| On `main`, one commit with only the workflow file: no input `workers`, the default branch `feat/0005-fair-food-and-names` | **Met.** Commit 869a6c9. |
| Start the workflow one time for 5 minutes | **Met.** Run 46187399900, "success", about 5.5 minutes. |

The log of the run: the workflow gave only `MINUTES` and `HELPERS`, the server started
with the branch `feat/0005-fair-food-and-names` (commit 9a16fb8: the food and the names,
not yet the story), the tunnel answered, the time ran out after 5 minutes, and the
artifact was saved (1,314 bytes). Nobody joined, thus the world did not tick.

### The dead screen of plan 0004

Not a target of this plan, but section 3.4 is for it: 4 carriers, 3 spare bodies and one
fast player for 3 minutes.

| | Seed 2027 | Seed 11 | Seed 42 |
|---|---|---|---|
| The longest time with no guide and no bright button, run 1 | 0.7 s | 0.4 s | 2.4 s |
| The same, run 2 | | 0.4 s | 0.6 s |
| Plan 0004 | 9.4 s | 8.7 s | 8.7 s |

With nothing to do, the guide now shows the nest. The 2.4 s is most likely the moment of a
crossing, when the camera shows the full bridge, and the mark and the arrow do not show.
In run 1, seed 11 made only 17 locks and 1 crossing in 3 minutes. In run 2, and with no
browser, the same seed made 79 and 86 locks and 4 crossings, as in plan 0004 (76). I did
not find the cause of run 1.

### The screenshots

| Picture | What it shows |
|---|---|
| [`stand-on-pile.jpg`](0005/stand-on-pile.jpg) | The white ring around a body that stands on a pile, filled a part of the way. |
| [`walk-across-pile.jpg`](0005/walk-across-pile.jpg) | A body on a pile with no food: the arrow shows the way to an open cell. |
| [`name-panel.jpg`](0005/name-panel.jpg) | The panel with a new name. |
| [`story-newest.jpg`](0005/story-newest.jpg), [`story-middle.jpg`](0005/story-middle.jpg), [`story-first.jpg`](0005/story-first.jpg) | The end view of a world of 35 crossings: at the newest land, in the middle and at the first land, with the strip at the right edge. |
| [`story-picture.jpg`](0005/story-picture.jpg) | The picture of the same world: the newest 8 lands with the strip of all the world. |

## TLA+ contracts

`mix colony.contracts` checks 8 models in 1 minute and 52 seconds: Bridge 147 states,
BridgeWide 711, BridgeOpen 29, BridgeOneWide 8, BridgeTwoWide 3, BridgeThreeWide 4,
BridgeNineRows 632, Colony 1,728. All the rules hold.

The contract `Colony.tla` has the event "a player takes food". The contract does not have
the guide and the time, thus the event can come at each moment. The rule "food only on
purpose" is in the comment of the event and in the automatic tests 1 to 3. The names are
not in the contracts.

## Faults that I found and repaired

1. **The strip was at the left edge.** The style of all the canvas elements of the page
   put it there. The first look at the end view found it.
2. **The screenshot of the ring did not show the ring.** At full pixels the software
   renderer is slow: the picture was late, and the body had the food already. Now the
   function `freeze` of the tests holds the ticks of the server and the clock of the ring.
3. **The ring was yellow on a yellow pile.** It is white on a dark track now.
4. **The test of the player who wants food measured 2.0 seconds**: the screenshot in the
   middle of the measure stopped the test. Now the screenshot is in a second walk.

## Things that can confuse a player

1. **The ring shows only when the guide does not show the pile.** With the guide on the
   pile, the body takes food at once. A person can think that standing is always
   necessary.
2. **The guide changes when the number of spare bodies goes from 0 to 1 and back.** With
   very few spare bodies, the mark goes from the pile to an open cell and back. A body on
   the way to a pile can arrive when the guide shows an open cell: then it takes nothing,
   unless it stands for 1 second.
3. **A body that stops on a pile for 1 second takes food**, also when the person stopped
   only to look. Then it cannot lock until the food is at the nest.
4. **A tap on the button of a new name in less than 2 seconds does nothing.** The page shows
   no sign for it.
5. **The strip covers the right edge of the world** in the end view: 20 pixels. A bridge at
   the right edge is under it.
6. **The end view shows the river after the newest land** at the top, behind the buttons.
   That river has no bridge yet.
7. **The picture of a long world shows only the newest 8 lands.** The strip shows where
   they are, but the older bridges are not in the picture.
8. **A name changes for all the bodies, also on the bridges that other players see.** A
   person who taps the button many times makes the names of a bridge change many times.

## Numbers that I changed

None.

## What this version tells me about section 7

1. **Alone for 10 minutes, the body never takes food when I do not want it:** the slow
   script took food 0 times. It also never needed food. 3 times in 357 trips, a fast
   client got food one step after its guide showed an other target (test 2).
2. **When I want to carry food, I can:** stand on a pile for 1 second, in 3 seeds.
3. **No person can put their own words on a bridge:** the server makes all the names, and
   a message with text gets "error". A name from an older save file gets a new name.
4. **The story of a long world on a phone:** the end view, the strip and the finger work at
   390 x 844, and the picture is 0.54 MB. You must try it with your finger.
