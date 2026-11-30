# Plan 0007: Ready for the stores

Read `docs/plans/0006-no-body-held.md`, `docs/playtests/0006-no-body-held.md` and `docs/decisions.md` first. This plan makes a build that I can put on Google Play and on the App Store. Where this plan says nothing, plan 0006 stays.

## 1. What the sixth prototype showed

I did the checks of the report again on a second machine:

- 139 tests and the 8 contracts pass.
- No body was held: in your 30 runs of the dead screen, and in my 10 runs with the same change.
- When I stop the server while a page plays and start it again, the page comes back with the same name.
- The page works in landscape and on a small phone (360 x 640).

These parts are good. Do not change how they work.

My decision on the boids: the release uses `worker_move: :cells`. The trial showed three things that a person sees: the crowd on a bridge of one cell looks like a heap, a carrier can run at 3 times the speed of a player, and the slow player locked 30 to 47 % fewer times. The setting `:boids` stays, with no change in this plan.

These are the faults and the gaps:

1. **Fast players take the open cells of a slow player.** With 5 fast clients, the slow player had 16.7 to 31.5 seconds with no lock and 5 spare bodies or more. Its guide goes from one open cell to another one 20 rows back, and a fast client locks each one first. On a public server, a slower person feels this as "the game does not let me play".
2. **The crossing.** For about 2 seconds the mark and the arrow do not show. A body that stops on a pile then takes food with the reason "stand". Two more "stand" takes have no known cause.
3. **A lost connection shows nothing.** The world stops, and no sign tells the person why. When the server comes back, the page continues.
4. **The first screen has no words.** A new person sees ants, numbers and two buttons: no name of the game, no goal, and no way to the privacy text.
5. **With the server down, the page is a browser error page.** In an app, that is a blank screen.
6. **No server is always on.** The game runs only in the play session of 5 minutes.
7. **No web manifest, no icons, no service worker.**
8. **The dependency on `boids` is a commit hash**, and a rewrite of the history of the library broke it one time.

## 2. The goal

A build that I can put on Google Play and on the App Store:

1. A new person knows in a few seconds what the game is, and locks a body in the first 15 seconds.
2. A slower person is never left with nothing to do for more than 20 seconds while the colony has spare bodies.
3. The server is always on, and the history of the world is never lost.
4. With no network, the app says so and comes back. It never shows a blank screen or a browser error.
5. The stores get all that they ask for: the privacy text, the answers of their forms, the icons and the pictures.

## 3. What I do

The builder does not wait for these items. Where an item is not done, use the default in brackets.

- I choose the name of the game. [The name is "Colony", in one place in the code.]
- I choose the machine of the server: a Debian LXC container on my Proxmox server at home, or a rented Linux machine. I make the named Cloudflare tunnel and the domain. [Test on a Debian container on your machine.]
- I make the developer accounts and the keys for signing, and I put them in the secrets of the repository. [The workflows build with no signing and skip the upload.]
- I make the tag `v0.1.0` of `sntran/boids` on the commit `f9cabbc`. [Keep `f9cabbc`.]
- I read the privacy text and give the email address for contact. [`privacy@example.com`, marked as a placeholder.]
- I fill the forms of the stores with the answers of 4.8, I find the testers, and I send the apps to review.
- I play on my phone.

## 4. The rules

### 4.1 A fair open cell

- **A claim.** In each tick, the server gives each open cell to one player at most: the player whose guide shows that cell and who is nearest to it in steps on foot. That player claims the cell.
- **The guide.** The guide of a player does not show a cell that another player claims, if an open cell with no claim is there. If each open cell has a claim, the guide works as now.
- **The end of a claim.** A claim ends when the player locks, when the guide of the player shows something else, or after 8 seconds.
- **A lock stays open to all.** Each player can still lock each open cell. The claim changes only the guides.
- **The page.** A cell that another player claims has a thin ring in the color of that player. The claims go to the page in the tick, so that the guide of the page and the guide of the server stay the same. The fast clients use the guide of the page, so they obey the claims too.
- Write in `docs/decisions.md` how you give the cells when two players are at the same distance.

### 4.2 The crossing

- In the 3 seconds after a crossing (the time that the camera shows the full bridge), a body does not take food by standing. The count of the stand starts again after that time. Use the time of the camera of the page, from one number in `config/game.exs`.
- Run the tests of 5.3.1 with the trace until a "stand" take with no crossing near it occurs, and find its cause. If none occurs in 6 runs, tell me.

### 4.3 The connection

- When no tick comes for 1.5 seconds, the page makes the world dim and shows a small sign with the word "Connecting". The sign goes when the ticks come back.
- After 30 seconds with no tick, the page shows "The game server does not answer" and a button "Try again".
- With no network when the page starts, the page shows the same screen, not a browser error page (4.6).
- The join message has the version of the protocol. When the server cannot speak to that version, it answers `update`, and the page shows "Update the app".
- When the world has `max_players` persons (default 20), the next person sees "The world is full. Try again in a few minutes." and a button "Try again".

### 4.4 The first minute

- A title screen comes before the game. It has:
  - the name of the game, large;
  - the live world behind it, dim;
  - one line that tells the goal: "Bring the colony across the rivers. Your body is the bridge.";
  - a large button "Play". A person who comes back sees "Play as" and the name. The tap also starts the sound, as the first touch does now;
  - small buttons: "Sound", "Vibration", "Privacy" and "About" (the version, the credits and "Forget me", see 4.8).
- No text tutorial. The guide stays the teacher. The title line is the only text about the goal.
- All the words of the page are in one file, `priv/static/js/words.js`. Then I can add Vietnamese later.
- The words of the game are short and simple. They obey `CONTRIBUTING.md`.

### 4.5 The server that is always on

- **A release.** `mix release`, with all the settings from environment variables: the port, the host, the save file, the secret key base and `max_players`.
- **The machine.** A script `scripts/install.sh` installs the release on a new Debian container as a systemd service that starts again after a crash or a reboot. `docs/deploy.md` tells each step: the container, the release, the service, and `cloudflared` as a service with a named tunnel. I make the tunnel and the domain (section 3).
- **The world is the history of the game.** Losing it is the worst fault.
  - The server writes the world file each minute and when it stops, as now.
  - Each hour, it copies the world file and the records to a second place: a folder that a setting gives (another disk, or a mounted bucket). It keeps the copies of each hour for 7 days and one copy of each day for 90 days.
  - `docs/deploy.md` tells how to start the server from a copy.
- **Health.** `GET /health` answers 200 with the tick, the number of persons and the time of the last copy. `docs/deploy.md` tells how I watch it from outside.
- **Limits.** At most 10 joins each minute from one address. The play session of the workflow stays for the tests.

### 4.6 The web app

- A web manifest: the name, the icons, the colors of the page, `display: fullscreen`, and both orientations.
- The icons are made by code from the look of the game: an ant on a bridge of hexagons. One SVG source, and a script that makes each PNG size: 192, 512 (also as a maskable icon), the 1,024 of iOS, and the picture of 1,024 x 500 of Google Play.
- A service worker keeps the files of the page. With no network, the page shows the screen of 4.3 with "Try again". The service worker never keeps a tick or a message of the game.

### 4.7 The two apps

- One Capacitor project (the current version) in `app/`, for Android and iOS. The files of the page are in the app. The app does not load the page from the site. It connects to the server address of its config.
- Native things that a person feels:
  - a short vibration at each lock and at each crossing, with the switch "Vibration" (on by default);
  - "Share" on the picture of the story opens the share sheet of the phone (save to the photos, send to a person);
  - a native screen when the phone has no network;
  - the screen stays on while the person plays;
  - the safe areas of the screen (the notch, the home bar) do not cover the buttons.
- **Android.** Target API level 36: Google Play asks it of each new app now. A GitHub workflow builds a signed App Bundle (`.aab`) when the keys are in the secrets. In each push, the workflow starts the app on an emulator and makes 3 screenshots: the title, the game and the screen with no network.
- **iOS.** I cannot use my work Mac, so a GitHub workflow on a macOS runner builds the app. In each push, it builds the app for the simulator, starts it and makes the same 3 screenshots. When I start the workflow and the keys are in the secrets, it sends a signed build to TestFlight.
- One version for the server, the page and the two apps.

### 4.8 Privacy and the pages of the stores

- The privacy text at `/privacy`, and in the app ("Privacy" on the title screen and in "About"). It says, with no legal words:
  - the phone keeps a secret number, and the server gives a name;
  - while a person plays, the server gets the positions of the body;
  - the history of each world keeps the names and the locks, as the story of that world;
  - the server logs keep the address of each connection for 14 days;
  - no ads, no tracking, no analytics of another company, and no data is sold;
  - "Forget me" and the email address for contact.
- **"Forget me"** in "About": the server changes the name of that person in the world, in the records and in each copy that it makes after that, to a new random name, and forgets the secret number. The page then starts as a new person. Copies made before stay for their days (4.5): the privacy text says so.
- `docs/store.md` has, from the code:
  - the answers for the age rating questions of Apple and of Google: no violence, no text from players, no chat, no purchases, no ads;
  - the answers for the data safety form of Google Play and the privacy labels of Apple;
  - a short and a long description of the game, for me to change;
  - the list of the pictures and their sizes.
- The pictures of the stores come from the play scripts, at the sizes that the two consoles ask for on the day. Write the sizes in the report.

## 5. Tests that you must do

Do each test yourself. Find the bugs before I do.

### 5.1 Automatic tests

1. **Claims.** Two players and one open cell: the guide of the player that is farther shows another cell. A claim ends at a lock, at a change of the guide, and after 8 seconds. With claims, the guide of the page and the guide of the server are the same (the test that compares them).
2. **The crossing.** No "stand" take in the 3 seconds after a crossing.
3. **The version.** An old version of the protocol gets `update`.
4. **A full world.** Person 21 gets `full`.
5. **Forget me.** After "Forget me" and a save, no file of the server has the old name or the secret number, except the copies made before.
6. **The join limit.** Join 11 of one minute from one address is refused.
7. **The copies.** A copy is there after one hour of game time (a fast clock in the test), the old copies go after their days, and a server starts from a copy.
8. All the tests of plan 0006, and the contracts.

### 5.2 Load test

The load test of plan 0006 with `:cells`, two times: with `mix phx.server`, and with the release. The targets of plan 0001.

### 5.3 Play tests

In Chromium at 390 x 844 with real touch events. Use the scripts of plan 0006. Do not make the scripts smarter.

1. **One slow player and 5 fast clients**, 10 minutes, seeds 2027, 11 and 42. Targets: never more than 20 seconds with no lock and 5 spare bodies or more; no "stand" take in the 3 seconds after a crossing. Tell me the reasons of all the food takes.
2. **The dead screen**, seeds 11, 2027 and 42, as in plan 0006. The targets of plan 0006.
3. **A new person.** From a new page: the title screen shows, the tap on "Play", and the first lock in 15 seconds or less. Screenshots at 0, 2, 5 and 10 seconds after the tap.
4. **A lost connection.** Stop the server for 10 seconds: the sign "Connecting" shows in 2 seconds or less, and it goes in 2 seconds or less after the server is back. Stop it for 40 seconds: the screen "does not answer" shows, and "Try again" works after the server starts.
5. **No network.** The browser is offline from the start: the page shows the screen of 4.3, not an error page. Then online, and "Try again" starts the game.
6. **A slow phone.** Chromium with the CPU 4 times slower, at 390 x 844, with 20 players: tell me the median and the 95th percentile of the time of a frame. Target: a median of 33 ms or less (30 frames each second).
7. **The apps.** The screenshots of the Android emulator and of the iOS simulator: the title, the game and the screen with no network.

### 5.4 The install

On a new Debian container on your machine: `scripts/install.sh`, then the service starts, `/health` answers, a client of the load test joins, the server stops and starts again with the same world, and the server starts from a copy.

## 6. Rules for the work

- Branch `feat/0007-ready-for-the-stores`, from `feat/0006-no-body-held`. No pull request.
- The only change on `main` is the workflow file of the play session, if it must change.
- Write each decision that this plan does not make in `docs/decisions.md`, from item 252.
- Write the report in `docs/playtests/0007-ready-for-the-stores.md`. For each target, write "met" or "not met" first. Write what the tests do not show. Write each thing that can confuse a player. Write the list of what I must do (section 3) that is still open.
- All the text obeys `CONTRIBUTING.md`.

## 7. Not in this plan

- Changes to the boids. The release uses `:cells`.
- More than one world, or a choice of worlds.
- Accounts with an email address or a sign-in.
- Purchases and ads.
- New rules of the game, other than the claims (4.1) and the crossing (4.2).
- Changes to the numbers of the piles, the workers or the rivers.
- The submission to the stores. I do it.

## 8. This plan is done when

1. I install the Android app from the closed test on my phone, see what the game is, tap "Play", and lock my first body in 15 seconds or less.
2. I play with 5 fast players, and I am never left with nothing to do for more than 20 seconds.
3. The server runs on its machine for 7 days with no stop, and the copies of the world are there.
4. I turn off the network: the app tells me, and it comes back when I tap "Try again".
5. `docs/store.md` and the pictures have all that the two consoles ask for.
