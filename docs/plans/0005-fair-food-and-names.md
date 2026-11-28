# Plan 0005: Fair food and safe names

Read `docs/plans/0004-the-road-north.md`, `docs/playtests/0004-the-road-north.md` and `docs/decisions.md` first. This plan repairs faults of plan 0004. Where this plan says nothing, plan 0004 stays.

## 1. What the fourth prototype showed

All the checks of the report gave the same results on a second machine: 116 tests, 8 contracts, and the load test (2.8 ms and 5.4 KB each second for each client, on 2 processors). The report was correct.

These parts are good. Do not change how they work: the two kinds of workers, the nest that moves, the size of the piles (1.2), the guide, the button, my bodies after a new name and a new load of the page, and the world that stops when no player is in it.

A play test at phone size, on worlds with other seeds, showed these faults:

1. **The food trap.** A body that walks across a pile takes food, also when its guide shows an open cell. The body then cannot lock, and the guide sends it back to the nest. The pile is often on the straight line from the bridge to the open cells.
   - Alone in a browser, after river 5, it occurred 7 times in a row: about 100 seconds with no lock, while the spare bodies increased from 37 to 120.
   - In one run of 5 fast clients, no client locked in the last 60 seconds, with 188 spare bodies. A second run of the same seed did not stop.
2. **A page can send each name.** A changed page sent the name "I TYPED THIS 123", and all the bodies of that person got it. The server removes code from a name, so it is safe, but a rude word stays on a bridge for each player to see.
3. **The story of a long world cannot be read on a phone.** After 35 crossings, the end view is a thin strip in the middle of the screen. The picture is 5.4 MB.
4. **With nothing to do, the screen shows nothing.** This occurs only when the colony has too few spare bodies for a bridge (the test of the dead screen).
5. **The workflow has the input `workers`,** and the game does not use it now.

## 2. The goal

1. A body takes food only when the person wants it.
2. No person can put words of their own into the world.
3. The story of each world, also a long one, can be read and saved on a phone.

## 3. The rules

### 3.1 Food only on purpose

- A body of a player takes food from a pile only in one of these two cases:
  - The guide of that player shows the pile, and the body touches the pile.
  - The body stands on the pile for 1 second. While it stands, a ring around the body fills in 1 second, as the ring of a body that rests. Then the body takes food. Thus a person who wants to carry food can always do it.
- A body that walks across a pile takes nothing, and the pile does not stop it.
- The carriers do not change.
- A helper takes food only when its guide shows the pile.

### 3.2 The server makes all the names

- Move the two lists of words of `names.js` to the server. A name is a word of the first list, a word of the second list, and a number from 10 to 99, as now.
- The join has no name. The server gives a new person a random name that no other person has. A person who comes back (the same secret number) keeps the name.
- The message `name` has no text. It asks for a new random name. The server makes it, and all the bodies of the person get it, as now. A `name` message with text gets the reply `error`, and the name does not change. A person gets one new name each 2 seconds at the most.
- When the server loads a save, a person whose name the lists cannot make gets a new random name.
- The page keeps the secret number in its local storage, as now. It does not keep the name: the server sends it.
- The helpers keep their names ("Helper 1", and so on).

### 3.3 The story of a long world

- The end view fills the width of the screen: one land is as wide as the screen. The view starts at the newest land. One finger moves the view up and down.
- At the right edge, a thin strip shows all the world, with a mark where the view is. A tap on the strip moves the view there.
- The numbers of the old nests do not cover each other.
- The list of the names stays at the bottom, as now.
- The picture: at most 4,096 pixels high and at most 3 MB. In a world that is too long for that, the picture shows the newest 8 lands, with the strip of all the world at its side, and the names, the date and the totals as now.

### 3.4 Something to do at each time

- Rule 4 of the guide (nothing to do) shows the nest: the next spare body comes out there. The button shows the sign "wait", as now.

### 3.5 The workflow

- On `main`, in one commit that has only `.github/workflows/play-session.yml`: remove the input `workers`, and change the default of the input `branch` to `feat/0005-fair-food-and-names`.
- After the push, start the workflow one time for 5 minutes and tell me the result.

## 4. Tests that you must do

Do each test yourself. Find the bugs before I do.

### 4.1 Automatic tests

1. A body whose guide shows an open cell walks across a pile: it takes no food.
2. A body stands on a pile for 1 second: it takes food. For 0.9 seconds: it takes no food.
3. A body whose guide shows the pile touches the pile: it takes food.
4. A join with a name: the server does not use that name. A `name` message with text: the reply is `error`, and the name does not change. A `name` message with no text: a new name from the lists, on all the bodies of the person. Two `name` messages in 1 second: the second one does not change the name.
5. 1,000 new persons get 1,000 different names.
6. A save with a name that the lists cannot make: after the load, that person has a name from the lists, and their bodies have it.
7. Rule 4 of the guide shows the nest.
8. The contracts: `mix colony.contracts` must be correct.

### 4.2 Load test

The targets of plan 0001, as in plan 0004.

### 4.3 Play tests

Play in a real browser at 390 x 844 with real touch events. Use the same scripts as plan 0004: the script follows the mark of the guide, or the arrow, and taps the button when it is bright. **Do not make the script smarter.** Use three seeds or more for each test.

1. **One slow player, 10 minutes.** The script counts each time that the body takes food while the guide does not show the pile. Targets:
   - That count is 0.
   - After the first crossing, the player never has more than 20 seconds with no lock while the colony has 5 spare bodies or more.
   - Tell me the time of each crossing, and compare it with plan 0004.
2. **5 fast clients and 20 fast clients, 10 minutes each.** Targets:
   - No time of 30 seconds or more with no lock while the colony has 10 spare bodies or more.
   - The rivers that are crossed are not fewer than in plan 0004.
3. **A player who wants to carry food.** The body stands on a pile for 1 second, takes food, and brings it to the nest. The record counts it.
4. **Names.** A changed page sends a name with text: the name does not change. A tap on the button of a new name: all the bodies of the person get the new name, and a second browser sees it.
5. **The story of a long world** (35 crossings or more). Screenshots of the end view at 390 x 844: at the newest land, in the middle, and at the first land. Tell me the size of the picture in pixels and in MB.
6. **The session.** The result of section 3.5.

Make a screenshot of each of these: the ring of a body that stands on a pile, a body that walks across a pile with no food, the panel with a new name, and the three views of the story. Put them in `docs/playtests/0005/`.

## 5. Rules for the work

- Branch `feat/0005-fair-food-and-names`, from `feat/0004-the-road-north`. No pull request.
- The only change on `main` is the workflow file of section 3.5.
- Write each decision that this plan does not make in `docs/decisions.md`, from item 204.
- Write the report in `docs/playtests/0005-fair-food-and-names.md`. For each target, write "met" or "not met" first. Write what the tests do not show. Write each thing that can confuse a player.
- All the text obeys `CONTRIBUTING.md`.

## 6. Not in this plan

- Workers that move with the boids library. That comes in a later plan.
- Changes to the numbers of the piles, the workers or the rivers.
- Names that a person types, chat, and accounts.

## 7. This plan is done when

1. I play alone on my phone for 10 minutes, and my body never takes food when I do not want it.
2. When I want to carry food, I can.
3. No person can put their own words on a bridge.
4. I open the story of a long world on my phone, I can read it, and I save its picture.
