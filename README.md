# Colony

Colony is a multiplayer game in a browser. Each player controls one small creature: a
**body**. One body cannot cross a river. Many bodies can: a body **locks** to the edge of
the land or to a locked body, and the locked bodies make a bridge.

This repo has the seventh version of the prototype. The name of the game ("Colony") and
its version are in one place: [`priv/static/js/version.js`](priv/static/js/version.js).

- **The players are the bridge.** When you lock your body, you leave it. The body stays in
  the bridge with your name. You then have the body of a **spare body** of the colony.
- **The world has no end.** It goes north: land, river, land, river. Each river is wider
  than the one before, up to 27 rows. The colony builds one bridge across each river, and
  the seasons change from land to land.
- The colony has two kinds of workers. **Carriers** are small and dark: they carry food
  from the piles to the nest, and a lock never uses them. **Spare bodies** are the size of
  the body of a player: they wait at the crossing place, and each lock uses one.
- **The guide** always shows one target: the nest if you carry food, the nearest open cell
  if the colony has a spare body, or the nearest pile with food.
- **A fair open cell.** In each tick, the server gives each open cell to one player at
  most: the nearest player whose guide shows it. The guides of the other players show
  another open cell, if one is free. A thin ring in the color of that player is on the
  cell.
- Players do not chat, and the screen of the game has no sentences: signs, numbers and
  names only. Words show only on the title screen, on the screens of the connection and
  in "About".
- **Ready for the stores.** The server runs as a service on a Debian machine
  ([`docs/deploy.md`](docs/deploy.md)), with copies of the world each hour. The page is a
  web app that opens with no network. The same page is an Android app and an iOS app
  ([`app/`](app/), [`docs/store.md`](docs/store.md)).
- A **crossing** is the moment when a bridge touches the next land. It makes a **record**
  of the bridge, with the names of its builders. The nest moves to the foot of the new
  bridge, and the next pile appears across the next river.
- **You are the same person for always** on your device: your bodies, your food and your
  name stay, also on a later day. The server makes all the names: no person can put words
  of their own into the world.
- **Food only on purpose.** A body takes food when its guide shows the pile, or when it
  stands on the pile for 1 second. A body that walks across a pile takes nothing.
- All things in the world come from code. There are no model, image, sound or font files.

| | Plan | Report of the tests |
|---|---|---|
| Seventh version | [`0007-ready-for-the-stores.md`](docs/plans/0007-ready-for-the-stores.md) | [`docs/playtests/0007-ready-for-the-stores.md`](docs/playtests/0007-ready-for-the-stores.md) |
| Sixth version | [`0006-no-body-held.md`](docs/plans/0006-no-body-held.md) | [`docs/playtests/0006-no-body-held.md`](docs/playtests/0006-no-body-held.md) |
| Fifth version | [`0005-fair-food-and-names.md`](docs/plans/0005-fair-food-and-names.md) | [`docs/playtests/0005-fair-food-and-names.md`](docs/playtests/0005-fair-food-and-names.md) |
| Fourth version | [`0004-the-road-north.md`](docs/plans/0004-the-road-north.md) | [`docs/playtests/0004-the-road-north.md`](docs/playtests/0004-the-road-north.md) |
| Third version | [`0003-the-crossing.md`](docs/plans/0003-the-crossing.md) | [`docs/playtests/0003-the-crossing.md`](docs/playtests/0003-the-crossing.md) |
| Second version | [`0002-players-are-the-bridge.md`](docs/plans/0002-players-are-the-bridge.md) | [`docs/playtests/0002-players-are-the-bridge.md`](docs/playtests/0002-players-are-the-bridge.md) |
| First version | [`0001-first-prototype.md`](docs/plans/0001-first-prototype.md) | [`docs/playtests/0001-first-prototype.md`](docs/playtests/0001-first-prototype.md) |

The decisions that the plans do not make are in [`docs/decisions.md`](docs/decisions.md).
The rules of the versions before are on the branches `feat/0001-first-prototype`,
`feat/0002-players-are-the-bridge`, `feat/0003-the-crossing` and
`feat/0004-the-road-north`.

## Start

The server needs Erlang/OTP and Elixir. I get them from
[BEAM.com](https://github.com/sntran/BEAM.com): one file that is Erlang/OTP and Elixir.
Get the file of the newest release, and make links to it with the names `mix` and `iex`:

```sh
mkdir -p ~/.local/beam && cd ~/.local/beam
curl -fLO https://github.com/sntran/BEAM.com/releases/download/v0.1.0-rc.8/beam.com
chmod +x beam.com
ln -s beam.com mix
ln -s beam.com iex
export PATH="$HOME/.local/beam:$PATH"
```

Then get the packages and start the server:

```sh
mix local.hex --force
mix deps.get
mix phx.server
```

Open <http://localhost:4000>. To use a different port, set `PORT`:

```sh
PORT=8080 mix phx.server
```

To play on a phone, open `http://ADDRESS:4000`, where `ADDRESS` is the address of the
computer on the network. For players on other networks, use a play session.

## A play session

The workflow [`play-session.yml`](.github/workflows/play-session.yml) starts the server on
a runner of GitHub and opens a quick tunnel of Cloudflare to it. The job gets no secret.
The workflow file is on the branch `main`: GitHub starts a workflow by hand only from the
default branch. The game comes from the branch that you give.

1. On GitHub, open "Actions", then "Play session", then "Run workflow".
2. Set the branch that has the game (for example `feat/0007-ready-for-the-stores`), the
   minutes (60 by default, 120 at most), the number of helpers, and how the workers move
   (`cells` by default, or `boids`). The config has the carriers and the spare bodies.
3. Open the summary of the job. After about one minute and a half it has two addresses:
   the game and the story. Give the address of the game to the players.
4. At the end, the artifact of the run has the world file, the records of the bridges and
   the story as JSON, and the log of the server.

After the tunnel answers, a test player joins through the address for 60 seconds
(`mix colony.join`), and the summary tells the ticks that it got.

[`scripts/play_session.sh`](scripts/play_session.sh) is the part that runs on the runner.
It also runs on a computer with Linux:

```sh
MINUTES=30 HELPERS=2 WORKER_MOVE=boids sh scripts/play_session.sh
```

## The server that is always on

[`docs/deploy.md`](docs/deploy.md) has all the steps: a Debian container, the install
script [`scripts/install.sh`](scripts/install.sh) (a release of `mix release` as a service
of systemd), a named tunnel of Cloudflare, the copies of the world, and the checks from
outside. In short, as root in a copy of the repository on a new Debian machine:

```sh
sh scripts/install.sh
curl -s localhost:4000/health
```

`GET /health` answers with the version, the tick, the persons and the time of the last
copy. The release starts with `bin/server` (not `bin/colony start`): see
`docs/decisions.md`.

## The apps

[`app/`](app/) is one Capacitor project for Android and iOS. The apps have the files of the
page, and they connect to the server in [`app/app.config.json`](app/app.config.json). The
workflows [`android.yml`](.github/workflows/android.yml) and
[`ios.yml`](.github/workflows/ios.yml) make the native projects, build the apps, start them
on the emulator and on the simulator with the game server of the branch, and make 3
screenshots. With the keys of the owner in the secrets, they also make signed builds. The
answers and the texts for the stores are in [`docs/store.md`](docs/store.md).

```sh
cd app && npm ci
node prepare.mjs web                   # the files of the page, with the server of app.config.json
npx cap add android                    # or ios
node prepare.mjs native
cd .. && mix colony.icons --native app/android
```

`mix colony.icons --out DIR` writes the icons and the pictures of the stores from
[`priv/static/icon.svg`](priv/static/icon.svg).

## Play

The title screen shows the name, the goal, and "Play" ("Play as" and your name when you
come back). The small buttons are Sound, Vibration, Privacy and About. "About" has the
version, the credits and "Forget me". The privacy text is at `/privacy`.

| | Keys | Touch |
|---|---|---|
| Move | Arrow keys or W, A, S, D | The stick below the left thumb |
| Lock | Space | The button with the two bodies that hold each other |
| Name, time and count of a locked body | Click the body | Tap the body |
| Your panel: your color, your name, your bodies, your food and the walks on your bodies | Click your name | Tap your name |
| A new random name from the server | Click the button with the two arrows in your panel | Tap the button with the two arrows in your panel |
| Food when the guide does not show a pile | Stand on the pile for 1 second | Stand on the pile for 1 second |
| The end of the story: move the view | The wheel of the mouse, or the strip at the right edge | One finger on the world, or a tap on the strip at the right edge |
| The story | Click the button with the bridge sign | Tap the button with the bridge sign |
| Sound on and off | Click the button with the speaker sign | Tap the button with the speaker sign |

The game has one stick and one button. Follow the mark of the guide: two rings in your
color on your target. When the target is not on the screen, the arrow at the edge shows
the way on foot, with the sign of the target.

- **The guide** takes the first rule that applies: you carry food: the nest. The colony
  has a spare body: the nearest open cell. A pile with food that you can walk to: the
  nearest pile. Nothing to do: the nest, where the next spare body comes out.
- **Share the work.** If the colony has fewer spare bodies than players and your last act
  was a lock, the pile comes before the open cell. After you bring food, the open cell
  comes first again. A player alone always has the open cell first.
- **The button** shows the first state that applies: the food sign (you carry food, and a
  body with food cannot lock), the body sign with 0 (the colony has no spare body), a ring
  that fills in 1 second (your new body rests), the lock sign bright (tap it), the lock
  sign not bright (your cell does not touch an open cell).
- An **open cell** is a river cell where a lock is possible and helps. When the bridge
  must get wider, the cells that help the most are bright, and the others are weak. With
  no spare body, the open cells have a weak grey edge.
- **The moment of a lock.** Your body goes down into the cell, and its legs go to the
  bodies and the land that it touches. A note plays. A point of light flies to your new
  body: the nearest spare body. The camera follows the light.
- **The top of the screen** shows the number of spare bodies and the food at the nest.
  5 units of food make 1 spare body.
- **Carry food.** When the guide shows a pile, go to it: your body takes 10 units when it
  touches the pile. When the guide shows something else and you want food, stand on the
  pile: a white ring around your body fills in 1 second, then your body takes the food. At
  the nest, the units go into the nest, and the new spare bodies come out.
- **A pile** pays for the next bridge. Until the crossing to its land, it loses 1 unit each
  second, down to its least number: its number is red. Thus a fast bridge gives more food.
- **The crossing.** The camera shows the full bridge, and the song of the bridge plays.
  The record shows the river, the bodies and the bodies of the best bridge, the names with
  their bodies and their food, the food that was left in the pile, and the seconds. The
  nest moves to the foot of the new bridge, the carriers carry white eggs there, and the
  old nest stays as a mark with the number of its land. The story button flashes.
- **The story** shows all the locked bodies again in the order of their times, then the
  world from above with the full width of the screen, from the newest land, with the
  names, their bodies, their food and the walks on their bodies. One finger moves the
  view. A thin strip at the right edge shows all the world: a tap on it moves the view
  there. A button saves a picture as a JPEG file of 3 MB or less. For a long world, the
  picture shows the newest 8 lands with the strip of all the world.
- **The world stops** when no player is in it. A page that only looks is not a player.

A **helper** is a body that the server controls with the rules of a player. It is grey,
and its name is "Helper 1", "Helper 2" and so on. `COLONY_HELPERS` sets the number.

### Options in the address

- `?story=1` shows the story with no body in the world.
- `?demo=1` shows the story one time, then the live world with a slow camera from the
  nest to the next river. It adds no helper.
- `?stats=1` shows the frames each second, the frame time, the number of bodies, the delay
  to the server, the bytes each second and the number of pixels.
- `?scale=1` sets the number of canvas pixels for each page pixel. Without it, the page
  uses 2 at most, and fewer if a frame takes more than 20 milliseconds for 2 seconds.

## Config

All the numbers of the game are in [`config/game.exs`](config/game.exs): the size of the
grid, the rivers, the nest, the table of the bridges, the piles, the support rule, the
carriers, the spare bodies, the helpers, the scent and the save file. Start the server
again after a change.

These values from the environment change the config for one run:

| Name | Meaning |
|---|---|
| `PORT` | The port of the server. The default is 4000. |
| `COLONY_CARRIERS` | The number of carriers at the start. The default is 12. |
| `COLONY_SPARE` | The number of spare bodies at the start. The default is 10. |
| `COLONY_HELPERS` | The number of helpers. The default is 0. |
| `COLONY_SEED` | The seed of the lands and of the rivers for a new world. |
| `COLONY_SAVE_FILE` | The path of the save file. |
| `COLONY_WORKER_MOVE` | How the workers move: `cells` (the default) or `boids`. |
| `COLONY_MAX_PLAYERS` | The most persons in the world. The default is 20. |
| `COLONY_JOINS_PER_MINUTE` | The most joins from one address in one minute. The default is 10. |
| `COLONY_COPY_DIR` | The folder of the copies of the world. With no folder, no copies. |
| `COLONY_HOST` | The name of the server in its addresses (the release only). |
| `SECRET_KEY_BASE` | A random key (the release only). `scripts/install.sh` makes it. |

### Workers that flock (a trial)

With `worker_move: :boids` in the config (or `COLONY_WORKER_MOVE=boids`), each worker is a
boid of the library [boids](https://github.com/sntran/boids): it has a position, and it
moves on a field of directions to its goal, with the rules of two streams in a narrow
way. The rules of the workers stay: what a carrier does with food, with eggs and at the
nest, what a spare body does, and when a lock uses a spare body. A lock uses the spare
body nearest to the open cell by its position. See `lib/colony/flock.ex` and plan 0006 in
`docs/decisions.md`. `boids_speed`, `boids_perception` and `boids_arrive` are the numbers
of the trial.

## Save

The server saves the world to `priv/data/world.bin` each 30 seconds, when the last player
goes, and when it stops. It saves all the world: the seed, the rivers, the locked bodies
with names, times, owners and walks, the nest and the old nests, the carriers and the
spare bodies, the scent, the piles, the food, the persons and their numbers, and the
records. It loads the file at the start.

A new world starts only with a new save file. The server does not load a save file of an
older version: it gives that file a new name, for example `world.bin.v4`, and starts a new
world.

Stop the server with the signal `TERM` (for example `kill PID`), and it saves first. Two
times Ctrl+C stops the VM immediately: the world is then as it was at the last save.

To print the records and the story of the save file as JSON:

```sh
mix colony.records
```

To start with a new world, stop the server, then:

```sh
mix colony.reset
```

To make the table of the bridges again (the bodies of a bridge across each width):

```sh
mix colony.table --runs 200
```

## Test

### Automatic tests

```sh
mix test
```

The tests run the world with no browser. They show the results of plans 0004 to 0007.
Plan 0007 (`test/claims_test.exs`, `test/stores_test.exs`, `test/food_test.exs`):

1. Two players whose guides show the same open cell: the nearer player gets the claim, and
   the guide of the other player shows another open cell. A claim ends at a lock, at a
   change of the guide and after 8 seconds.
2. No "stand" take in the 3 seconds after a crossing.
3. A join with another version of the protocol gets `update`.
4. A full world: person 21 gets `full`.
5. "Forget me": the world, the records and the next copy have the new name, and the secret
   number is gone.
6. The 11th join of one minute from one address gets `limit`.
7. The copies: with a fast clock, a copy each hour, the copies of the hours for 7 days and
   of the days for 90 days. The server starts from a copy.

Plan 0006:

1. A body on a locked cell with water on three sides, and a body in a pocket of the bank:
   the stick pushes at the mark of the guide, and the body gets to the open cell in 10
   seconds or less (`test/held_test.exs`: it runs `test/js/held.mjs` with Node.js).
2. The aim of a route is not in a straight line from the body: `around()` moves the body
   to the center of the next cell, or of its own cell.
3. With workers that flock (`test/flock_test.exs`): no worker is in water in 10 minutes
   with 5 helpers; the same seed gives the same positions after 1 minute; a save and a
   load keep each worker at its position; a client has the positions of the workers; the
   carriers go in the two directions, and no carrier with a goal stands still for 3
   seconds.

Plan 0005:

1. A body whose guide shows an open cell walks across a pile: it takes no food
   (`test/food_test.exs`).
2. A body stands on a pile for 1 second: it takes food. For 0.9 seconds: no food.
3. A body whose guide shows the pile touches the pile: it takes food.
4. A join with a name: the server does not use it. A `name` message with text gets
   "error". A `name` message with no text gives a new name from the lists to all the
   bodies. A second message in 1 second does not change the name (`test/person_test.exs`,
   `test/channel_test.exs`).
5. 1,000 new persons get 1,000 different names.
6. A save with a name that the lists cannot make: after the load, the person and the
   bodies have a name from the lists.
7. Rule 4 of the guide shows the nest (`test/guide_test.exs`).
8. The tests of plan 0004: the carriers and the food, the nest that moves, the piles, the
   world that stops with no player, the guide, a player with food cannot lock, 20 seeds
   with 20 rivers, the table of the bridges, the save, and the contracts.

### Contracts

The rules of the world are also in TLA+, in [`specs/`](specs/README.md). A TLA+ model
checker in Elixir ([accord](https://github.com/sntran/accord/tree/feat/native-tla-checker))
looks at all the states of small models of these contracts. Java is not necessary.

```sh
mix colony.contracts          # all the models, about 2 minutes
mix colony.contracts Bridge   # one model
```

`mix test` also puts a contract between a test player and the real world as a monitor.
Each message, each reply and each event of the world must be a step that the contract
permits. Two seeds of the monitor have workers that flock.

### Load test

```sh
mix colony.load
```

The task makes a long world first: 20 crossings or more and 2,000 locked bodies. Then it
runs 150 carriers, 200 spare bodies, 20 clients and 8 helpers for 5 minutes at 10 ticks
each second. It prints the tick time (median, 95th and 99th percentile), the memory, and
the bytes each second for each client. For a short run: `mix colony.load --seconds 30`. With
workers that flock: `COLONY_WORKER_MOVE=boids mix colony.load`. With the release:

```sh
MIX_ENV=prod mix release --overwrite
mix colony.load --release _build/prod/rel/colony
```

### Play test

Play in a real browser. The steps and the last results are in the report in
`docs/playtests/`.

The scripts in `test/play/` do the play tests of the plan. They need Node.js 22 or newer
and Playwright. Stop your server first: the scripts use port 4000.

```sh
npm install playwright
npx playwright install chromium
node test/play/run.mjs                 # all the browser tests
node test/play/run.mjs slow bodies     # some tests
node test/play/fast.mjs 20 10 2027     # 20 fast clients for 10 minutes, seed 2027
```

| Test | What it does |
|---|---|
| `slow` | One slow new player for 10 minutes: food only on purpose, and no long time with no lock (plan 0005, play test 1). With `FAST=5`, 5 fast clients play at the same time (plan 0006, play tests 3 and 4). |
| `bridge` | The body stands in the middle of bridge 1, and the page makes 10 screenshots 1 second apart (plan 0006, play test 5). |
| `fast.mjs` | 1, 5 or 20 fast new players with no browser for 10 minutes (play test 2). |
| `carry` | A player who wants to carry food stands on a pile (play test 3). |
| `names` | A changed page sends a name with text; a new name and a second browser (play test 4). |
| `longstory` | The story of a world with 35 crossings: the end view and the picture (play test 5). |
| `deadscreen`, `bodies`, `two`, `longworld`, `shots` | The tests of plan 0004. |
| `newperson` | The title screen, a tap on Play, and the first lock (plan 0007, play test 3). |
| `lost` | The server stops for 10 seconds, then for 40 seconds (plan 0007, play test 4). |
| `offline` | No network at the start, then the network comes back (plan 0007, play test 5). |
| `slowphone` | The processor 4 times slower, with 20 players: the frame time (plan 0007, play test 6). |
| `store.mjs` | The pictures of the stores at their sizes: `node test/play/store.mjs`. |

`SEEDS=2027,11,42` sets the seeds, `DEAD_RUNS=10` the runs of `deadscreen`, and
`WORKER_MOVE=boids` makes the workers flock. `PORT=4100 COLONY_URL=http://localhost:4100/`
runs a test on another port, so that two tests can run at one time. The browser tests run
in Chromium at 390 x 844, with
real touch events: one thumb stays on the stick while the other thumb taps the button.

**The new player** is the script [`test/play/newplayer.mjs`](test/play/newplayer.mjs). It
knows only what a person sees: if the button shows the bright lock sign, tap it. If not,
push the stick in a straight line to the mark of the guide if it is on the screen, or in
the direction of the arrow. If the body did not move for 1 second, push to one side for
0.5 seconds, then to the other side. The slow script waits 6 seconds at the start, 0.5 to
1.1 seconds before each tap and 0.3 to 0.6 seconds after it. The clients with no browser
use the same script, and the code of the page for the world, the guide and the button.

## The code

| Path | Contents |
|---|---|
| `config/game.exs` | All the numbers of the game. |
| `lib/colony/grid.ex` | The grid of hexagonal cells: the lands and the rivers. |
| `lib/colony/support.ex` | The support rule and the open cells. |
| `lib/colony/world.ex` | The state of the world and its step. It has no process and no clock. |
| `lib/colony/workers.ex` | The rules of the workers. |
| `lib/colony/flock.ex` | The workers that flock: the grid, the fields and the boids. |
| `lib/colony/helpers.ex` | The rules of the helpers. A helper obeys the guide. |
| `lib/colony/guide.ex` | The guide: the one target of a player. |
| `lib/colony/table.ex` | The table of the bridges: the bodies of a bridge across each width. |
| `lib/colony/protocol.ex` | The binary messages. |
| `lib/colony/store.ex` | The save file. |
| `lib/colony/server.ex` | The process that moves the world 10 times each second. It writes the world file and the copies. |
| `lib/colony/copies.ex`, `joins.ex`, `clock.ex` | The copies of the world, the limit of the joins, and the clock of the copies. |
| `lib/colony/icon.ex` | Draws `priv/static/icon.svg` into PNG files. |
| `lib/colony/version.ex` | Reads the name and the versions from `priv/static/js/version.js`. |
| `lib/colony_web/` | The Phoenix endpoint, the channel, `/health`, and the plug that sends the page, the icons, the manifest and the service worker. |
| `lib/mix/tasks/` | `mix colony.reset`, `mix colony.records`, `mix colony.load`, `mix colony.table`, `mix colony.contracts`, `mix colony.icons` and `mix colony.join` (one test player joins a world at an address). |
| `specs/` | The contracts of the world in TLA+, and their models. |
| `priv/static/` | The page: one HTML file and JavaScript modules. It has no build step. |
| `priv/static/js/state.js` | The world as the page knows it, from the messages. |
| `priv/static/js/guide.js`, `player.js` | The guide, the arrow, the button, the cell for a lock and the body of the player. They use no page. |
| `priv/static/js/render.js`, `geometry.js`, `fx.js` | The picture: WebGL2 and the shapes. |
| `priv/static/js/sound.js` | The sound: the Web Audio API. |
| `priv/static/js/story.js` | The story and its picture. |
| `priv/static/js/shell.js`, `words.js`, `version.js`, `config.js` | The title screen, the screens of the connection, the settings and the native parts of the apps; all the words; the name and the versions; the address of the server. |
| `priv/static/sw.js`, `privacy.html`, `icon.svg` | The service worker, the privacy text, and the one picture of the icons. |
| `app/` | The Capacitor project of the apps, with the scripts of the screenshots. |
| `rel/overlays/bin/server`, `scripts/install.sh`, `scripts/beam.sh` | The start of the release, the install on Debian, and beam.com for the workflows. |
| `scripts/play_session.sh` | The server and the tunnel of a play session. |
| `test/` | The automatic tests. `test/play/` has the play tests. |

The rules for a change are in [`CONTRIBUTING.md`](CONTRIBUTING.md).
