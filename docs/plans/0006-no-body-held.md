# Plan 0006: No body is held, and workers that flock

Read `docs/plans/0005-fair-food-and-names.md`, `docs/playtests/0005-fair-food-and-names.md` and `docs/decisions.md` first. This plan repairs one fault of plans 0004 and 0005, and starts the workers that move with my library `sntran/boids`. Where this plan says nothing, plan 0005 stays.

## 1. What the fifth prototype showed

I did the checks of the report again on a second machine (2 processors):

- 127 tests and the 8 contracts pass.
- A body that walks across a pile takes no food. The ring flashes for a moment, because the body is on the pile for about 0.3 seconds. A body that stands on a pile takes food after about 1 second, and brings it to the nest.
- A name with text gets "error". The server makes each name. A second browser sees the new name, and a new load of the page keeps it.
- The story of a world of 70 crossings works on a phone: the end view, the move with a finger, and the strip. The picture is 780 x 3,144 pixels and 0.58 MB, with the newest 8 lands and the strip, as the plan said. The report tested only 35 crossings, where all the world fits.
- Rule 4 of the guide: in the test of the dead screen, the longest time with nothing to do went from about 9 seconds to 0.4 seconds.

These parts are good. Do not change how they work.

These are the faults:

1. **A body is held at the foot of a bridge.** This is the run of seed 11 with 17 locks that the report could not explain. It is not chance.
   - In the test of the dead screen (seed 11, 4 carriers, 3 spare bodies, one fast player, 3 minutes), the body stops at the foot of the second bridge after about 60 seconds. It stays there for 2 minutes, while the colony has 6 or 7 spare bodies and the guide shows an open cell 8 steps away.
   - It occurred in 4 of 13 runs on the branch of plan 0005, and in 2 of 3 runs on the branch of plan 0004. So plan 0005 did not make it. The second run of the report, with 79 locks, was good luck.
   - The test of the dead screen did not see it, because it asks only "does the screen show a guide?", and not "does the player get somewhere?"
2. **The three food takes with no guide to the pile** are probably not a fault. The server decides with its own guide, and the page draws its own guide a moment later. When the last spare body goes, the guide of the server goes to the pile one tick before the guide of the page. But no log tells it.
3. **Small things:**
   - A second tap on "new name" in 2 seconds does nothing, and the page does not show why.
   - The strip of the story is 20 pixels wide. That is narrow for a finger.
   - The session ran the code before the last commit, and nobody joined. It shows only that the server starts.

## 2. Why the body is held

I found two causes in `priv/static/js/player.js` and `priv/static/js/guide.js`.

1. **`around()` runs only when no slide moves the body.** In a pocket of the bank, or on a locked cell with water on three sides, a slide at 0.9 or 1.3 radians moves the body a small distance along the edge. The next step pushes it back. The body thus moves at each step, but it does not get anywhere, and `around()` never runs.
2. **The aim of the route is for another place.** `along()` and `route()` give the aim for the position where the guide looked, and the guide keeps the route for each cell (`openCache`). From another place in the same cell, the straight line to the aim can cross water. I measured it on a held body: in 0.58 seconds it moved 0.018 cells, and 10 of 21 points of the line from it to the aim were in water. `around()` goes only toward the aim, so it cannot move the body.

I measured the second cause directly. I saw the first one as a body that moved to and fro by about 0.3 cells for 2 minutes. I tested the two changes of 4.1 together, not each one alone.

## 3. The goal

1. A body that pushes at the mark of the guide always gets to it, also around a corner of the bank or from a locked cell at the side of a bridge.
2. The carriers and the spare bodies move with `sntran/boids`, as a trial behind a setting. I decide after the trial whether it stays.

## 4. The rules

### 4.1 The body goes around

- **A held body goes along the way.** When the stick pushes in one direction (the directions differ by less than 0.9 in the dot product) for 0.6 seconds or more, and the body went less than 0.25 of the distance that its speed gives in that time, `around()` runs, also if a slide moved the body. The held body goes along the way for 0.5 seconds, as after a corner now.
- **`around()` has three points.** It tries the aim of the route first. If the body cannot move toward it, it tries the center of the next cell of the way, and then the center of the cell of the body. A hexagon is convex: from each place in it, the straight line to its center stays in it. From the center, the line to the center of a neighbor goes across only the two cells. The routes of `guide.js` thus give the center of the first cell of the path too.
- **I tested these two changes.** The diff is in section 2 of the appendix, and the results in section 1. Use the diff, or make a better change that meets the targets of section 5.
- Do not change the server: a position that the page sends after `around()` is a position that a body can walk to.

### 4.2 A test that sees a held body

- The tests of the dead screen and of the slow player count the time with no lock while the colony has 5 spare bodies or more, and the stick pushes. They write the position of the body at the start of the longest such time.
- The fast clients (`crowd.mjs`) use the same `player.js`. Their reports have the same count.

### 4.3 The reason of each food take

- The server writes one line for each food take of a player: the tick, the reason (`guide` or `stand`), and the number of spare bodies. The play tests count the reasons. Thus the cases of fault 2 have an answer.

### 4.4 The small things

- After a tap on "new name", the button is dim for 2 seconds.
- The strip of the story is 44 pixels wide or more for a finger, and stays thin on the screen if you want: the area that takes a tap can be larger than what the page draws.
- The session runs the last commit of the branch, and one person joins it.

### 4.5 Workers that flock (a trial)

The setting `worker_move` in `config/game.exs`: `:cells` (the default, the workers of now) or `:boids`. The workflow of the session gets the input `worker_move`, with `cells` as the default. All the rules of the game stay: what a carrier does (food, eggs, the nest), what a spare body does, when a lock uses a spare body. Only the move changes.

What I measured with a script on a save of 3 crossings (`boids` at commit `58fd763`, 2 processors, 60 seconds at 10 steps each second):

| | 36 carriers (the save) | 150 carriers and 200 spare bodies (the most) |
|---|---|---|
| A step of the boids | 0.73 ms (median), 0.87 ms (95th percentile) | 9.5 ms, 12.5 ms |
| Positions in water | 0 | 0 |
| Carriers that stood still for 3 seconds | 0 | 0 |
| Food at the nest | 204 (the workers of now: 276) | 634 |
| A lock: the grid and a new field of the crossing place | 1.9 ms | 2.0 ms |
| Positions to each page | 2.3 KB each second | 20 KB each second |

The rules of the trial:

- **The dependency.** `{:boids, github: "sntran/boids", ref: "58fd763..."}` (the full hash of `main` when you start). Tell me if you need a change of the library: I put it in an issue of that repository.
- **The grid.** `boids_grid:new/1` with `shape => {hex, pointy, odd}` and `cell_size => 1.0`. The grid of Colony is exactly that layout. The grid has a window of the rows of the world: from an even row R0, 8 rows or more below the nest, the piles that the carriers use and the old nest, to 6 rows above the crossing place. The origin is `{-0.5, R0 * sqrt(3) / 2 - 1 / sqrt(3)}`: then the cell `{C, R - R0}` of the grid is the cell of Colony in the column C and the row R, with the same center. I checked the centers to 1e-9. A cell is open when it is land or a locked cell.
- **A change.** A lock: `boids_grid:set_cost/3` for that cell, then `boids:set_grid/3`, then a new field for each goal whose way changes. A crossing: a new window, and new fields. A boid keeps its position when the grid changes.
- **The fields.** One field for each goal: the nest, each pile with food that a body can walk to, the crossing place, and the old nest (for the eggs). The goal of a field is its cell and the open cells beside it. Use `margin => [2]`. A field of the window took 2 to 9 ms.
- **The rules of a carrier.** `{flow, 1.0, #{field => {named, Goal}}}`, `{separation, 1.5, #{radius => 0.35, oncoming => false}}`, `{dodge, 4.0, #{groups => [Other], brake => false}}` and `{walls, 1.0}`. The group of a carrier is its goal, and `Other` is the goal of the carriers that come back. The library documents this pair of rules for two streams in a narrow way.
- **The rules of a spare body.** `{flow, 1.0, #{field => {named, front}}}`, `{separation, 2.0, #{radius => 0.45}}` and `{walls, 1.0}`.
- **The step.** `tick => manual` for each boid, and one `boids:step/2` with `1 / rate` in each tick of the world. The seed of each boid comes from the seed of the world and the number of the worker. The same seed thus gives the same world.
- **The speed.** The largest speed of a boid is the speed of the workers of now (4 cells each second). A worker gets to its goal when its position is in the cell of the goal.
- **A lock** uses the spare body nearest to the open cell, by its position.
- **The save** has the position of each worker. A load starts each boid at its position.
- **The page.** A new section of the tick has the position of each worker that moved: the number of the worker and the two coordinates, with the step of 1/500 of the messages of the players. Two bytes at that step hold 131 cells, so a position along the rows is from the first row of the window. The page draws each worker between its last two positions, as it draws the other players.
- **The contracts.** The contracts see a worker on the cell of its position. Write in `docs/decisions.md` each rule of a contract that changes, and why.
- **The food.** With 36 carriers, the boids brought 26 % less food than the workers of now. With fewer food, the colony makes fewer spare bodies. Change only the speed or the distance of the arrival to get the same food, and tell me the values.

## 5. Tests that you must do

Do each test yourself. Find the bugs before I do.

### 5.1 Automatic tests

1. A body on a locked cell with water on three sides, with the mark of the guide across the water: the stick pushes at the mark, and the body gets to the open cell in 10 seconds or less.
2. A body in a pocket of the bank, in the same way.
3. The aim of a route is not in a straight line from the body: `around()` moves the body to the center of the next cell, or of its own cell.
4. With `worker_move: :boids`: no worker is in water in 10 minutes of a world with 5 fast clients; the same seed gives the same positions after 1 minute; a save and a load keep each worker at its position.
5. All the tests of plan 0005 and the contracts.

### 5.2 Load test

The load test of now (`mix colony.load`: 150 carriers, 200 spare bodies and 20 clients), with the targets of plan 0001: the 95th percentile of the tick time is 50 ms or less, and each client gets 30 KB each second or less. Do it two times: with `worker_move: :cells` and with `worker_move: :boids`. My script needed 20 KB each second for the positions of 350 workers. With 1,000 workers in the same window, a step took 57 ms (median) and 80 ms (95th percentile), and the positions needed 59 KB each second. So do not increase the largest numbers of workers with `:boids`.

### 5.3 Play tests

Play in a real browser at 390 x 844 with real touch events. Use the same scripts as plan 0005. **Do not make the script smarter.**

1. **The dead screen, seed 11, 10 runs.** Target: in each run, no time of 30 seconds or more with no lock while the colony has 5 spare bodies or more. Tell me the locks and the crossings of each run.
2. **The dead screen, seeds 2027 and 42, 5 runs each.** The same target.
3. **One slow player and 5 fast clients, 10 minutes, three seeds, with `worker_move: :cells`.** The targets of plan 0005. Tell me the reasons of the food takes (4.3).
4. **The same with `worker_move: :boids`.** Targets:
   - The targets of test 3.
   - The food at the nest in 10 minutes is 90 % or more of the food with `worker_move: :cells`, for the same seed and the same players.
   - No carrier stands still for 3 seconds or more while it has a goal.
   - On a bridge of one cell, carriers go in the two directions.
5. **What a person sees.** A video of 20 seconds, or 10 screenshots 1 second apart, of a bridge with carriers in the two directions, with `:cells` and with `:boids`. Put them in `docs/playtests/0006/`.

## 6. Rules for the work

- Branch `feat/0006-no-body-held`, from `feat/0005-fair-food-and-names`. No pull request.
- The only change on `main` is the workflow file of section 4.5.
- Write each decision that this plan does not make in `docs/decisions.md`, from item 225.
- Write the report in `docs/playtests/0006-no-body-held.md`. For each target, write "met" or "not met" first. Write what the tests do not show. Write each thing that can confuse a player.
- All the text obeys `CONTRIBUTING.md`.

## 7. Not in this plan

- The bodies of the players with the library. A body of a player moves on the page, so that it obeys the finger at once. The library runs on the server.
- The helpers with the library. They walk from the center of a cell to the center of the next one, so they are not held.
- A default of `worker_move: :boids`. I decide after the report.
- Changes to the numbers of the piles, the workers or the rivers, other than the speed or the arrival of the boids in 4.5.

## 8. This plan is done when

1. In 10 runs of the dead screen of seed 11, the body is never held.
2. I play on my phone, I push at the mark, and my body always gets there.
3. With `worker_move: :boids`, I see the carriers go across a bridge in two streams, the game keeps its pace, and the load test meets its targets.

## Appendix

### 1. The test of the change of 4.1

The test of the dead screen of plan 0004 and plan 0005: seed 11, 4 carriers, 3 spare bodies, no helper, one fast player with `newplayer.mjs`, 180 seconds, on the branch of plan 0005 with the diff.

| | Runs | Runs with a held body | Locks | Crossings |
|---|---|---|---|---|
| Plan 0004 | 3 | 2 | 17 in the two runs with a held body | 1 |
| Plan 0005 | 13 | 4 | 17 in the runs with a held body, about 80 in the others | 1 with a held body, 4 in the others |
| Plan 0005 with the diff | 10 | 0 | 81 to 85 | 4 in each run |

With the diff, the longest time with nothing to do was 0.3 to 0.4 seconds, and no food take was without a guide to the pile. `test/guide_test.exs` and `test/helpers_test.exs` pass (13 tests).

### 2. The diff that I tested

```diff
--- a/priv/static/js/guide.js
+++ b/priv/static/js/guide.js
@@ -141,7 +141,9 @@
       aimX = grid.x(target);
       aimZ = grid.z(target);
     }
-    return { cell: target, x: grid.x(target), z: grid.z(target), aimX, aimZ, steps: path.length };
+    // `next` is the center of the first cell of the path: a neighbor of the cell of the body.
+    const first = path.length > 0 ? path[0] : target;
+    return { cell: target, x: grid.x(target), z: grid.z(target), aimX, aimZ, nextX: grid.x(first), nextZ: grid.z(first), steps: path.length };
   }
 
   // The number of steps on foot from each cell to the nearest place of a goal, or -1.
@@ -200,6 +202,7 @@
     let aimZ = grid.z(cell);
     let looked = 0;
     let clear = true;
+    let first = cell;
     while (field.steps[cell] > 0) {
       let next = -1;
       for (let direction = 0; direction < 6 && next < 0; direction++) {
@@ -207,6 +210,7 @@
         if (other >= 0 && field.steps[other] === field.steps[cell] - 1) next = other;
       }
       cell = next;
+      if (looked === 0) first = cell;
       if (clear && looked < LOOK_STEPS) {
         looked++;
         if (this.clear(x, z, grid.x(cell), grid.z(cell))) {
@@ -223,7 +227,7 @@
       aimX = grid.x(end);
       aimZ = grid.z(end);
     }
-    return { cell: end, x: grid.x(end), z: grid.z(end), aimX, aimZ, steps: total };
+    return { cell: end, x: grid.x(end), z: grid.z(end), aimX, aimZ, nextX: grid.x(first), nextZ: grid.z(first), steps: total };
   }
 
   // True if a body can walk in a straight line from a point to a point.
--- a/priv/static/js/player.js
+++ b/priv/static/js/player.js
@@ -11,6 +11,11 @@
 const SLIDE = [0, 0.45, -0.45, 0.9, -0.9, 1.3, -1.3];
 // The longest step of the body in one calculation. Small steps keep the body on its cells.
 const STEP_TIME = 1 / 30;
+// The stick pushes in one direction for this many seconds, and the body is still near
+// where it was: the body is held, and goes along the way on foot.
+const HELD_TIME = 0.6;
+// The body is held when it went less than this part of the distance of its speed.
+const HELD_PART = 0.25;
 // A position in a message has a step of 1 / 500. The body is always at such a position:
 // the page and the server then find the same cell for it.
 const round = (value) => Math.round(value * 500) / 500;
@@ -41,6 +46,9 @@
     // The time that the body continues around a corner, and the push that started it.
     this.aroundLeft = 0;
     this.aroundPush = [0, 1];
+    // The positions of the body while the stick pushes in one direction: { t, x, z, nx, nz }.
+    this.pushed = [];
+    this.clock = 0;
     // Numbers for the tests.
     this.locks = 0;
     // The locks that the server refused.
@@ -103,6 +111,15 @@
       const around = this.aroundLeft > 0 && nx * this.aroundPush[0] + nz * this.aroundPush[1] > 0.8;
       this.aroundLeft = around ? this.aroundLeft - dt : 0;
       let moved = around && this.around(nx, nz, step);
+      // A slide can move the body to and fro along an edge, in a pocket of the bank or on
+      // a cell of a bridge that has water on three sides. The body then moves at each
+      // step, but it does not get anywhere. Then it goes along the way on foot too.
+      if (!moved && !around && this.held(nx, nz, dt) && this.around(nx, nz, step)) {
+        moved = true;
+        this.aroundLeft = 0.5;
+        this.aroundPush = [nx, nz];
+        this.pushed = [];
+      }
       for (let i = 0; i < SLIDE.length && !moved; i++) {
         const cos = Math.cos(SLIDE[i]);
         const sin = Math.sin(SLIDE[i]);
@@ -117,10 +134,26 @@
       while (turn < -Math.PI) turn += 2 * Math.PI;
       me.heading += turn * Math.min(1, dt * 14);
       me.phase += step * 13;
+    } else {
+      this.pushed = [];
     }
     me.y += (world.heightAt(me.x, me.z) - me.y) * Math.min(1, dt * 12);
   }
 
+  // True when the stick pushed in the direction (nx, nz) for HELD_TIME seconds or more,
+  // and the body went less than HELD_PART of the distance that its speed gives.
+  held(nx, nz, dt) {
+    const me = this.me;
+    this.clock += dt;
+    const first = this.pushed[0];
+    if (first && nx * first.nx + nz * first.nz < 0.9) this.pushed = [];
+    this.pushed.push({ t: this.clock, x: me.x, z: me.z, nx, nz });
+    while (this.pushed.length > 1 && this.clock - this.pushed[0].t > HELD_TIME) this.pushed.shift();
+    const start = this.pushed[0];
+    if (this.clock - start.t < HELD_TIME - 2 * STEP_TIME) return false;
+    return Math.hypot(me.x - start.x, me.z - start.z) < this.world.speed * HELD_TIME * HELD_PART;
+  }
+
   // Moves the body to a point, if a body can stand there. Returns true if the body moved.
   moveTo(x, z) {
     const me = this.me;
@@ -144,16 +177,28 @@
     if (!route || route.steps === 0) return false;
     // Only if the goal is in front of the push, not behind it.
     if ((route.x - me.x) * dx + (route.z - me.z) * dz <= 0) return false;
-    const ax = route.aimX - me.x;
-    const az = route.aimZ - me.z;
-    const distance
```
