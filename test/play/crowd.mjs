// Clients with the script of a new player, and with no browser. Plan 0004, section 5.3.
//
// Start the server first, with a new world. Then:
//
//     node test/play/crowd.mjs [clients] [minutes]
//
// Each client is a real connection to the server. It uses the code of the page for the
// world, for the body of the player, for the guide and for the button (priv/static/js),
// and the script of the new player (newplayer.mjs). It has no picture: it calculates what
// a person sees on a screen of 390 x 844 from the camera of a player.

import { pathToFileURL } from "node:url";
import path from "node:path";
import { World } from "../../priv/static/js/state.js";
import { Guide } from "../../priv/static/js/guide.js";
import { Player } from "../../priv/static/js/player.js";
import { viewOf, project, PLAYER_CAMERA } from "../../priv/static/js/view.js";
import { NewPlayer } from "./newplayer.mjs";
import { PROTOCOL } from "../../priv/static/js/version.js";

const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../..");
const { Socket } = await import(pathToFileURL(path.join(root, "deps/phoenix/priv/static/phoenix.mjs")).href);

const BASE = (process.env.COLONY_URL || "http://localhost:4000/").replace(/^http/, "ws").replace(/\/$/, "");
const WIDTH = 390;
const HEIGHT = 844;

export class Client {
  // options: { slow, seed }: see newplayer.mjs.
  // `label` names the client in the logs. The server gives the name of the player.
  constructor(label, options = {}) {
    this.label = label;
    this.world = new World();
    this.guide = new Guide(this.world);
    this.script = new NewPlayer(options);
    this.stick = [0, 0];
    this.last = null;
    this.records = [];
    this.onRecord = null;
    // The longest time with no guide and no bright button, and when such a time started.
    this.idleFrom = null;
    this.longestIdle = 0;
    // The trips with food: the times that the food of the body got into the nest.
    this.trips = 0;
    this.carrying = false;
    // The times that the body took food while its guide did not show the pile.
    this.unwanted = 0;
    // The kind of the guide at the last step: "open", "pile", "nest" or null.
    this.guideKind = null;
    // The time of the last move of the body, and a function for a log of the food that the
    // body took while its guide did not show the pile.
    this.movedAt = 0;
    this.onUnwanted = null;
    // The longest time with no lock while the colony has 5 spare bodies or more and the
    // stick pushes, and the position of the body at its start.
    this.held = { from: null, locks: -1, at: null };
    this.longestHeld = { seconds: 0, at: null };
    this.socket = new Socket(`${BASE}/socket`, { transport: WebSocket });
    this.socket.connect();
    const secret = Array.from({ length: 24 }, () => "abcdefghijklmnopqrstuvwxyz0123456789"[Math.floor(Math.random() * 36)]).join("");
    this.channel = this.socket.channel("world", { secret, version: PROTOCOL });
    this.player = new Player(this.world, this.guide, {
      move: (buffer) => this.channel.push("m", buffer),
      lock: (cell, at) =>
        new Promise((resolve) => {
          this.channel
            .push("lock", { cell, at }, 3000)
            .receive("ok", (reply) => resolve(reply || {}))
            .receive("error", () => resolve(null))
            .receive("timeout", () => resolve(null));
        }),
    });
    this.channel.on("s", (buffer) => {
      this.world.snapshot(buffer);
      const mine = this.world.players.get(this.world.you);
      this.world.me.alive = Boolean(mine);
      if (mine) this.player.place(mine.tx, mine.tz);
    });
    this.channel.on("t", (buffer) => this.world.applyTick(buffer));
    this.channel.on("you", (message) => {
      if (typeof message.x === "number") this.player.correct(message, performance.now());
    });
    this.channel.on("record", (record) => {
      if (record.first && this.onRecord) this.onRecord(record);
      this.records = [record, ...this.records.filter((other) => other.id !== record.id)];
    });
    this.channel.join();
  }

  // What a person sees on the screen of a phone.
  view(now) {
    const { world, guide, player } = this;
    const me = world.me;
    const camera = { ...PLAYER_CAMERA, x: me.x, z: me.z + PLAYER_CAMERA.ahead };
    const { matrix } = viewOf(camera, WIDTH / HEIGHT);
    const onPage = (x, y, z) => {
      const at = project(matrix, x, y, z);
      return at ? [(at[0] * 0.5 + 0.5) * WIDTH, (0.5 - at[1] * 0.5) * HEIGHT] : null;
    };
    const arrow = guide.arrow(me, player.current, onPage, WIDTH, HEIGHT);
    return guide.view(me, player.button(now), player.current, arrow, onPage, WIDTH, HEIGHT);
  }

  // One frame of the page: 30 frames each second.
  frame(dt, now) {
    const { world, player } = this;
    if (!world.ready || !world.me.alive) return;
    world.update(dt);
    world.takeNews();
    player.step(dt, this.stick[0], this.stick[1]);
    player.send(now);
    if (this.carrying && !world.me.carry) this.trips++;
    // The body took food: the guide before it must show a pile.
    if (!this.carrying && world.me.carry && this.guideKind !== "pile") {
      this.unwanted++;
      if (this.onUnwanted) this.onUnwanted({ label: this.label, guide: this.guideKind, still: (now - this.movedAt) / 1000, spare: world.spare, players: world.players.size, last: player.last });
    }
    this.carrying = world.me.carry;
    this.guideKind = player.current ? player.current.kind : null;
  }

  // The script: 10 times each second.
  think(now) {
    const { world, player } = this;
    if (!world.ready || !world.me.alive) return;
    const me = world.me;
    const moved = this.last === null || Math.hypot(me.x - this.last[0], me.z - this.last[1]) > 0.03;
    this.last = [me.x, me.z];
    if (moved) this.movedAt = now;
    const view = this.view(now);
    // A time with no guide and no bright button.
    if (!player.current && !view.lock && now - this.script.started > 6500) {
      if (this.idleFrom === null) this.idleFrom = now;
      this.longestIdle = Math.max(this.longestIdle, (now - this.idleFrom) / 1000);
    } else {
      this.idleFrom = null;
    }
    const action = this.script.step(view, moved, now);
    this.stick = action.stick;
    const held = this.held;
    const pushes = Math.hypot(action.stick[0], action.stick[1]) > 0.01;
    if (!pushes || world.spare < 5 || player.locks !== held.locks || held.from === null) {
      held.from = now;
      held.locks = player.locks;
      held.at = [Number(me.x.toFixed(2)), Number(me.z.toFixed(2))];
    } else if ((now - held.from) / 1000 > this.longestHeld.seconds) {
      this.longestHeld = { seconds: Number(((now - held.from) / 1000).toFixed(1)), at: held.at };
    }
    if (action.tap) player.lock(now, () => performance.now());
  }

  story() {
    return new Promise((resolve) => {
      this.channel.push("story", {}, 5000).receive("ok", resolve).receive("error", () => resolve(null)).receive("timeout", () => resolve(null));
    });
  }

  close() {
    this.socket.disconnect();
  }
}

// Runs the clients for some minutes. Returns the result.
export async function run(count, minutes, log = console.log, options = {}) {
  const clients = [];
  for (let n = 1; n <= count; n++) clients.push(new Client(`New ${String(n).padStart(2, "0")}`, { slow: options.slow, seed: n * 7919 + (options.seed || 0) }));
  const start = performance.now();
  const crossings = [];
  // The longest time with no lock of any client while the colony has 10 spare bodies or
  // more (plan 0005, play test 2).
  const gap = { from: performance.now(), longest: 0, at: 0, locks: 0 };
  for (const client of clients) {
    client.onUnwanted = (event) => log("food with no guide to the pile", JSON.stringify({ ...event, seconds: Math.round((performance.now() - start) / 1000) }));
  }
  clients[0].onRecord = (record) => {
    const seconds = Math.round((performance.now() - start) / 1000);
    crossings.push({ river: record.id, seconds, bodies: record.bodies, best: record.best, width: record.width, left: record.left, size: record.size, spare: clients[0].world.spare });
    log("crossing", JSON.stringify(crossings[crossings.length - 1]));
  };

  let last = performance.now();
  let firstFood = null;
  const frames = setInterval(() => {
    const now = performance.now();
    const dt = Math.min(0.25, (now - last) / 1000);
    last = now;
    for (const client of clients) client.frame(dt, now);
    const world = clients[0].world;
    if (world.ready && firstFood === null && world.foodNest > 0) firstFood = (now - start) / 1000;
    const locks = clients.reduce((sum, client) => sum + client.player.locks, 0);
    if (locks !== gap.locks || !world.ready || world.spare < 10) {
      gap.locks = locks;
      gap.from = now;
    } else if ((now - gap.from) / 1000 > gap.longest) {
      gap.longest = (now - gap.from) / 1000;
      gap.at = Math.round((now - start) / 1000);
    }
  }, 33);
  const thoughts = setInterval(() => {
    const now = performance.now();
    for (const client of clients) client.think(now);
  }, 100);
  const prints = setInterval(() => {
    const world = clients[0].world;
    const seconds = Math.round((performance.now() - start) / 1000);
    const locks = clients.reduce((sum, client) => sum + client.player.locks, 0);
    const trips = clients.reduce((sum, client) => sum + client.trips, 0);
    log(`  ${seconds} s: river ${world.stage}, ${locks} locks, ${trips} trips, ${world.spare} spare, ${world.carriers} carriers, ${world.foodNest} food`);
  }, 60000);

  await new Promise((resolve) => {
    const check = setInterval(() => {
      if (performance.now() - start > minutes * 60000) {
        clearInterval(check);
        resolve();
      }
    }, 200);
  });
  clearInterval(frames);
  clearInterval(thoughts);
  clearInterval(prints);

  const seconds = Math.round((performance.now() - start) / 1000);
  const story = await clients[0].story();
  const food = new Map((story ? story.names : []).map((entry) => [entry.name, entry.food]));
  const players = clients.map((client) => ({
    name: client.world.me.name,
    label: client.label,
    locks: client.player.locks,
    trips: client.trips,
    food: food.get(client.world.me.name) || 0,
    longestIdle: Number(client.longestIdle.toFixed(1)),
    corrections: client.player.corrections,
    unwanted: client.unwanted,
    held: client.longestHeld,
    helds: client.player.helds,
  }));
  const world = clients[0].world;
  const result = { clients: count, stage: world.stage, crossed: world.stage - 1, seconds, firstFood, crossings, players, noLock: players.filter((entry) => entry.locks === 0).length, noTrip: players.filter((entry) => entry.trips === 0).length, longestIdle: Math.max(...players.map((entry) => entry.longestIdle)), longestNoLock: Number(gap.longest.toFixed(1)), noLockAt: gap.at, unwanted: players.reduce((sum, entry) => sum + entry.unwanted, 0), longestHeld: players.reduce((best, entry) => (entry.held.seconds > best.seconds ? entry.held : best), { seconds: 0, at: null }) };
  for (const client of clients) client.close();
  return result;
}

if (process.argv[1] && process.argv[1].endsWith("crowd.mjs")) {
  const result = await run(Number(process.argv[2] || 20), Number(process.argv[3] || 10));
  console.log(JSON.stringify(result, null, 1));
  process.exit(0);
}
