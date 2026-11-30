// The play tests of plan 0005, section 4.3, and of plan 0004, section 5.3, in a browser.
//
//     node test/play/run.mjs [slow] [carry] [names] [longstory]
//     node test/play/run.mjs [deadscreen] [bodies] [two] [longworld] [shots]
//     node test/play/run.mjs [newperson] [lost] [offline] [slowphone]
//
// The last line has the new tests of plan 0007, section 5.3. The pictures go to SHOTS
// (docs/playtests/0007).
// The first line has the tests of plan 0005. With no name, the tests of plan 0005 run.
// Each test starts the server with a new world and stops it. Stop your server first: the
// tests use port 4000. The fast players with no browser are test/play/fast.mjs.
//
// The tests play in Chromium at 390 x 844 with real touch events. The script of the new
// player is in newplayer.mjs: it knows only what a person sees.

import { mkdirSync, writeFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import path from "node:path";
import { copyFileSync } from "node:fs";
import { startServer } from "./server.mjs";
import { launch, open, playNew } from "./browser.mjs";
import { run as crowd } from "./crowd.mjs";

const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../..");
const SHOTS = path.join(root, process.env.SHOTS || "docs/playtests/0007");
mkdirSync(SHOTS, { recursive: true });
const SEEDS = (process.env.SEEDS || "2027,11,42").split(",").map(Number);

// The food takes of the players in the log of the server: { guide, stand }.
export function foodTakes(log) {
  const takes = { guide: 0, stand: 0 };
  for (const match of log.matchAll(/food take: tick \d+, player \d+, reason (guide|stand)/g)) takes[match[1]]++;
  return takes;
}

// The "stand" takes of all the players in the log of the server, each with the time since
// the crossing before it, in seconds (null: no crossing before it). 10 ticks each second.
export function standTakes(log) {
  const crossings = [...log.matchAll(/crossing: tick (\d+), river (\d+)/g)].map((m) => Number(m[1]));
  return [...log.matchAll(/food take: tick (\d+), player (\d+), reason stand/g)].map((m) => {
    const tick = Number(m[1]);
    const before = crossings.filter((t) => t <= tick);
    const after = before.length > 0 ? (tick - Math.max(...before)) / 10 : null;
    return { tick, player: Number(m[2]), after };
  });
}

const results = [];
function check(test, text, ok, value = "") {
  results.push({ test, text, ok });
  console.log(`${ok ? "met     " : "NOT MET "} ${text}${value === "" ? "" : `: ${value}`}`);
}
const sleep = (time) => new Promise((resolve) => setTimeout(resolve, time));

// The frame time of a page: the median and the 90th percentile of 120 frames, in
// milliseconds, and the parts of the world that the page drew. The page draws with all
// its pixels for the measure. With `ground`, the page draws no body: only the ground, the
// water, the grass and the stones. Thus two worlds with different bodies near the camera
// give the same picture to compare.
async function frameTime(session, ground = false) {
  return session.page.evaluate(async (ground) => {
    const renderer = window.colony.renderer;
    const world = window.colony.world;
    const scale = renderer.scale;
    renderer.scale = 1;
    if (ground) {
      world.hideFree = true;
      world.storyLimit = 0;
    }
    const times = [];
    let last = performance.now();
    for (let i = 0; i < 121; i++) {
      await new Promise((resolve) => requestAnimationFrame(resolve));
      const now = performance.now();
      if (i > 0) times.push(now - last);
      last = now;
    }
    renderer.scale = scale;
    world.hideFree = false;
    world.storyLimit = Infinity;
    times.sort((a, b) => a - b);
    return { median: Number(times[60].toFixed(1)), p90: Number(times[108].toFixed(1)), p95: Number(times[114].toFixed(1)), parts: renderer.partsDrawn, all: renderer.parts.length, bodies: world.bodyCount };
  }, ground);
}

// The work of the main thread of a page in each frame, from a trace of 3 seconds. With no
// graphics card, Chromium composites the page with software: in each frame it reads back
// the picture of the WebGL canvas (ReadPixels) and waits for the software drawing. A phone
// composites with its GPU and has no such read. The result separates the two.
async function pageWork(session, cdp) {
  // The same pixels as frameTime().
  const scale = await session.page.evaluate(() => {
    const before = window.colony.renderer.scale;
    window.colony.renderer.scale = 1;
    return before;
  });
  const events = [];
  cdp.on("Tracing.dataCollected", (data) => events.push(...data.value));
  const done = new Promise((resolve) => cdp.once("Tracing.tracingComplete", resolve));
  await cdp.send("Tracing.start", { categories: "devtools.timeline,disabled-by-default-devtools.timeline,gpu", transferMode: "ReportEvents" });
  await sleep(3000);
  await cdp.send("Tracing.end");
  await done;
  await session.page.evaluate((before) => (window.colony.renderer.scale = before), scale);
  const threads = new Map();
  for (const e of events) if (e.name === "FireAnimationFrame") threads.set(`${e.pid}:${e.tid}`, (threads.get(`${e.pid}:${e.tid}`) || 0) + 1);
  const [main, frames] = [...threads].sort((a, b) => b[1] - a[1])[0];
  const sum = (names) => events.filter((e) => e.ph === "X" && e.dur && `${e.pid}:${e.tid}` === main && names.includes(e.name)).reduce((total, e) => total + e.dur / 1000, 0);
  // The busy time: the tasks of the main thread, with no task inside another one.
  const tasks = events.filter((e) => e.ph === "X" && e.dur && `${e.pid}:${e.tid}` === main && e.name === "RunTask").sort((a, b) => a.ts - b.ts);
  let busy = 0;
  let end = 0;
  for (const task of tasks) {
    if (task.ts >= end) {
      busy += task.dur / 1000;
      end = task.ts + task.dur;
    }
  }
  const each = (value) => Number((value / frames).toFixed(1));
  const read = sum(["GLES2::ReadPixels"]);
  return { frames, busy: each(busy), read: each(read), page: each(busy - read), script: each(sum(["FireAnimationFrame"])), layout: each(sum(["UpdateLayoutTree", "Layout"])), paint: each(sum(["Paint", "PrePaint"])) };
}

// The sizes of the messages that a page gets in its first seconds, in bytes.
function countMessages(session) {
  const sizes = [];
  const start = Date.now();
  return session.context.newCDPSession(session.page).then(async (cdp) => {
    await cdp.send("Network.enable");
    cdp.on("Network.webSocketFrameReceived", (event) => {
      if (Date.now() - start > 10000) return;
      const data = event.response.payloadData;
      sizes.push(event.response.opcode === 2 ? Math.floor((data.length * 3) / 4) : data.length);
    });
    return sizes;
  });
}

// A person who wants food walks to the nearest pile with the way on foot of the page (not
// with the guide) and stands on it. Returns the seconds from the moment when the body
// touches the pile to the moment when it has food, or null. With `shot`, it makes the
// screenshot of the ring.
async function standOnPile(session, shot) {
  const walk = await session.page.evaluate(() => {
    const { world, guide } = window.colony;
    const route = guide.route("pile", world.me.x, world.me.z);
    return route ? { cell: route.cell } : null;
  });
  if (!walk) return null;
  let arrived = null;
  let shotTaken = false;
  const t0 = Date.now();
  while (Date.now() - t0 < 60000) {
    const look = await session.page.evaluate((cell) => {
      const { world, guide, renderer } = window.colony;
      const grid = world.grid;
      const distance = Math.hypot(grid.x(cell) - world.me.x, grid.z(cell) - world.me.z);
      const route = guide.route("pile", world.me.x, world.me.z);
      const me = renderer.project(world.me.x, 0, world.me.z);
      const aim = route && distance > 0.25 ? renderer.project(route.aimX, 0, route.aimZ) : null;
      return { distance, me, aim, carry: world.me.carry, touch: world.foodTouch, ring: !document.getElementById("stand").hidden };
    }, walk.cell);
    if (look.carry) {
      await session.stick(0, 0);
      return arrived === null ? null : (Date.now() - arrived) / 1000;
    }
    if (look.distance <= look.touch && arrived === null) arrived = Date.now();
    if (process.env.CARRY_LOG) console.log(`    ${((Date.now() - t0) / 1000).toFixed(2)} s: distance ${look.distance.toFixed(2)}, ring ${look.ring}, carry ${look.carry}`);
    if (look.aim && look.me && look.distance > 0.25) {
      const dx = look.aim[0] - look.me[0];
      const dy = look.aim[1] - look.me[1];
      const length = Math.hypot(dx, dy) || 1;
      await session.stick(dx / length, -dy / length);
    } else {
      await session.stick(0, 0);
    }
    // The screenshot stops the time of the page, also the ticks of the server: the ring
    // stays as it is.
    if (shot && !shotTaken && arrived !== null && Date.now() - arrived > 400 && look.ring) {
      shotTaken = true;
      await session.shot(path.join(SHOTS, "stand-on-pile.jpg"));
    }
    await sleep(50);
  }
  await session.stick(0, 0);
  return null;
}

const tests = {
  // Plan 0005, play test 1: one slow player, 10 minutes. The script counts each time that
  // the body takes food while the guide does not show the pile, and the longest time with
  // no lock while the colony has 5 spare bodies or more, after the first crossing.
  // With FAST=N, N fast clients with no browser play at the same time (plan 0006, play
  // tests 3 and 4).
  async slow() {
    const minutes = Number(process.env.SLOW_MINUTES || 10);
    const fast = Number(process.env.FAST || 0);
    for (const seed of SEEDS) {
      const server = await startServer({ helpers: 0, seed });
      const browser = await launch();
      try {
        const session = await open(browser);
        // The log of the fast clients: only their food takes with no guide to the pile.
        const fastLog = (...words) => words[0] === "food with no guide to the pile" && console.log("  fast client:", ...words);
        const crowd = fast > 0 ? (await import("./crowd.mjs")).run(fast, minutes, fastLog) : null;
        const crossings = [];
        let stage = 1;
        let before = null;
        let unwanted = 0;
        let taken = 0;
        let across = 0;
        const gap = { from: null, locks: 0, longest: 0, at: 0 };
        const trace = { last: -1 };
        const final = await playNew(session, {
          slow: true,
          seed,
          limit: minutes * 60,
          done: () => false,
          each: async (state, seconds) => {
            for (; stage < state.stage; stage++) crossings.push({ river: stage, seconds: Math.round(seconds), spare: state.spare });
            // Food that the body took: the guide before it must show a pile.
            if (before && !before.carry && state.carry) {
              taken++;
              if (before.guide !== "pile") unwanted++;
            }
            // A body on a pile that does not take food: the guide shows an other target.
            const onPile = await session.page.evaluate(() => {
              const { world } = window.colony;
              const grid = world.grid;
              return [...world.piles.values()].some((pile) => pile.units > 0 && !pile.far && Math.hypot(grid.x(pile.cell) - world.me.x, grid.z(pile.cell) - world.me.z) <= world.foodTouch);
            });
            if (onPile && !state.carry && state.guide !== "pile") {
              across++;
              // A plain picture: session.shot stops the page for about 3 seconds, and the body
              // then stands on the pile and takes food (plan 0007, 4.2).
              if (across === 1 && seed === SEEDS[0]) await session.page.screenshot({ path: path.join(SHOTS, "walk-across-pile.jpg"), type: "jpeg", quality: 82 });
            }
            // With TRACE=1: one line each second about the slow player. It changes nothing
            // that the script does.
            if (process.env.TRACE && Math.floor(seconds) !== Math.floor(trace.last)) {
              trace.last = seconds;
              const look = await session.page.evaluate(() => {
                const { world, player } = window.colony;
                const current = player.current;
                const grid = world.grid;
                return { you: world.you, cell: grid.cellAt(world.me.x, world.me.z), target: current ? current.cell : null, open: world.open.size, button: window.colony.button() };
              });
              console.log(`    trace ${seconds.toFixed(1)} s: player ${look.you} at [${state.x.toFixed(2)}, ${state.z.toFixed(2)}] cell ${look.cell}, guide ${state.guide} to ${look.target}, button ${look.button}, ${look.open} open cells, ${state.spare} spare, ${state.locks} locks, carry ${state.carry}, helds ${state.helds}`);
            }
            // The time with no lock while the colony has 5 spare bodies or more.
            if (state.stage < 2 || state.locks !== gap.locks || state.spare < 5) {
              gap.locks = state.locks;
              gap.from = seconds;
            } else if (seconds - gap.from > gap.longest) {
              gap.longest = seconds - gap.from;
              gap.at = Math.round(seconds);
            }
            before = state;
          },
        });
        const firstFood = final.times.firstFood === null ? null : (final.times.firstFood - final.times.load) / 1000;
        if (crowd) {
          const result = await crowd;
          console.log(`  seed ${seed}: ${fast} fast clients: ${result.players.map((entry) => `${entry.locks} locks and ${entry.trips} trips`).join(", ")}, food taken with no guide to the pile ${result.unwanted}, the longest time with no lock and 5 spare bodies or more while the stick pushes ${JSON.stringify(result.longestHeld)}`);
          check("slow", `seed ${seed}: the fast clients never take food while the guide does not show the pile`, result.unwanted === 0, `${result.unwanted}`);
        }
        const takes = foodTakes(server.log());
        const food = (await session.state()).food;
        // With workers that flock: the numbers of the flock in the log of the server.
        const flock = [...server.log().matchAll(/flock: tick \d+, \d+ steps, (\d+) positions in water, the longest time that a carrier with a goal stood still ([\d.]+) s, moves on a bridge of one body: (\d+) north, (\d+) south/g)];
        if (flock.length > 0) {
          const wet = flock.reduce((sum, m) => sum + Number(m[1]), 0);
          const still = Math.max(...flock.map((m) => Number(m[2])));
          const north = flock.reduce((sum, m) => sum + Number(m[3]), 0);
          const south = flock.reduce((sum, m) => sum + Number(m[4]), 0);
          console.log(`  seed ${seed}: the flock: ${wet} positions in water, the longest time that a carrier with a goal stood still ${still} s, moves of carriers on a bridge of one body: ${north} north, ${south} south`);
          check("slow", `seed ${seed}: no worker in water`, wet === 0, `${wet}`);
          check("slow", `seed ${seed}: no carrier stands still for 3 seconds or more while it has a goal`, still < 3, `${still} s`);
          check("slow", `seed ${seed}: on a bridge of one body, carriers go in the two directions`, north > 0 && south > 0, `${north} north, ${south} south`);
        }
        // The food takes of the slow player in the log of the server.
        const you = await session.page.evaluate(() => window.colony.world.you);
        const mine = server.log().split("\n").filter((line) => line.includes(`food take:`) && line.includes(`player ${you},`));
        console.log(`  seed ${seed}: the food takes of the slow player (player ${you}) in the log of the server: ${mine.map((line) => line.replace(/^.*food take: /, "")).join("; ")}`);
        console.log(`  seed ${seed}: ${final.locks} locks, ${final.stage - 1} crossings, ${food} food at the nest, first food ${firstFood === null ? "none" : firstFood.toFixed(0) + " s"}, crossings ${JSON.stringify(crossings)}, food taken ${taken} times, ${unwanted} with no guide to the pile, the reasons of the server ${JSON.stringify(takes)}, ${across} looks with the body on a pile and no food, the longest time with no lock and 5 spare bodies or more ${gap.longest.toFixed(1)} s (at ${gap.at} s), with the stick pushing ${session.held.seconds} s at ${JSON.stringify(session.held.at)}, the longest time that the stick pushed to an open cell or a pile and the body stayed in 0.5 cells ${session.stuck.seconds} s at ${JSON.stringify(session.stuck.at)}, the held body went along the way ${final.helds} times, the longest time with no guide and no bright button ${session.longestIdle.toFixed(1)} s`);
        // Plan 0007, 4.2: no "stand" take in the 3 seconds after a crossing. A take later
        // than 10 seconds after the crossing has no crossing near it.
        const stands = standTakes(server.log());
        console.log(`  seed ${seed}: the "stand" takes of all the players: ${stands.length === 0 ? "none" : stands.map((t) => `tick ${t.tick}, player ${t.player}, ${t.after === null ? "no crossing before it" : `${t.after.toFixed(1)} s after a crossing`}`).join("; ")}`);
        const early = stands.filter((t) => t.after !== null && t.after < 3);
        check("slow", `seed ${seed}: no "stand" take in the 3 seconds after a crossing`, early.length === 0, `${early.length} of ${stands.length}`);
        const far = stands.filter((t) => t.after === null || t.after > 10);
        if (far.length > 0) console.log(`  seed ${seed}: "stand" takes with no crossing near them: ${far.map((t) => `tick ${t.tick}, player ${t.player}`).join("; ")}`);
        check("slow", `seed ${seed}: the body never takes food while the guide does not show the pile`, unwanted === 0, `${unwanted} of ${taken}`);
        check("slow", `seed ${seed}: after the first crossing, never more than 20 s with no lock while the colony has 5 spare bodies or more`, crossings.length > 0 && gap.longest <= 20, `${gap.longest.toFixed(1)} s`);
        check("slow", `seed ${seed}: the page has no error`, session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
      } finally {
        await browser.close();
        await server.stop();
      }
    }
  },

  // Plan 0005, play test 3: a player who wants to carry food. The body stands on a pile for
  // 1 second, takes food, and brings it to the nest. The record counts it.
  async carry() {
    for (const seed of SEEDS) {
      const server = await startServer({ helpers: 0, seed });
      const browser = await launch();
      try {
        const session = await open(browser);
        // The script plays to the first crossing: then a pile is on a land that a body can
        // walk to.
        await playNew(session, { limit: 120, done: (state) => state.stage >= 2 });
        await sleep(3000);
        const start = await session.state();
        // The person walks to the pile on purpose: the way on foot of the page, not the guide.
        const took = await standOnPile(session, false);
        // Then the script follows the guide to the nest, and plays to the next crossing.
        const person = start.person;
        const end = await playNew(session, { limit: 240, done: (state) => state.stage >= start.stage + 1 && !state.carry && state.records.some((record) => record.id === start.stage) });
        const record = end.records.find((r) => r.id === start.stage);
        const mine = record && record.names.find((entry) => entry.owner === person);
        // The screenshot of the ring: a second walk to a pile. Its time does not count: the
        // screenshot stops the page for a moment.
        if (seed === SEEDS[0]) await standOnPile(session, true);
        console.log(`  seed ${seed}: the guide showed "${start.guide}" before the walk, the body touched the pile and took food ${took === null ? "never" : took.toFixed(1) + " s later"}, the record of river ${start.stage}: ${JSON.stringify(mine)}`);
        check("carry", `seed ${seed}: the body stands on the pile and takes food after about 1 second`, took !== null && took >= 0.8 && took <= 1.6, took === null ? "no food" : `${took.toFixed(1)} s`);
        check("carry", `seed ${seed}: the guide did not show the pile`, start.guide !== "pile", `${start.guide}`);
        check("carry", `seed ${seed}: the record counts the food`, Boolean(mine) && mine.food >= 10, JSON.stringify(mine));
        check("carry", `seed ${seed}: the page has no error`, session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
      } finally {
        await browser.close();
        await server.stop();
      }
    }
  },

  // Plan 0005, play test 4: names. A changed page sends a name with text: the name does not
  // change. A tap on the button of a new name: all the bodies of the person get the new
  // name, and a second browser sees it.
  async names() {
    for (const seed of SEEDS) {
      const server = await startServer({ helpers: 0, seed });
      const browser = await launch();
      try {
        const one = await open(browser);
        const two = await open(browser);
        await playNew(one, { limit: 120, done: (state) => state.locks >= 3 });
        await sleep(1500);
        const { name, person } = await one.state();
        // The names of the bodies of the person, in a page.
        const bodies = (session) =>
          session.page.evaluate((person) => [...window.colony.world.locked.values()].filter((body) => body.owner === person && !body.helper).map((body) => body.name), person);
        // A changed page: the message "name" with text.
        const reply = await one.page.evaluate(() => window.colony.net.ask("name", { name: "I TYPED THIS 123" }));
        await sleep(1500);
        const afterText = { one: (await one.state()).name, bodies: await bodies(one), seen: await bodies(two) };
        // The button of a new name, in the panel. A person gets one new name each 2 seconds.
        await sleep(2000);
        await one.tapOn("me");
        await one.page.waitForFunction(() => !document.getElementById("panel").hidden);
        await one.tapOn("panelNew");
        await sleep(1500);
        const renamed = { one: (await one.state()).name, bodies: await bodies(one), seen: await bodies(two), panel: await one.page.evaluate(() => document.getElementById("panelName").textContent) };
        // For 2 seconds after the tap the button is dim, and a tap does nothing.
        const dim = () => one.page.evaluate(() => document.getElementById("panelNew").classList.contains("wait"));
        const dimAfter = await dim();
        await one.tapOn("panelNew");
        await sleep(300);
        const tapDim = (await one.state()).name;
        await sleep(800);
        const bright = !(await dim());
        console.log(`  seed ${seed}: the button 1.5 s after the tap: ${dimAfter ? "dim" : "bright"}; 2.6 s after the tap: ${bright ? "bright" : "dim"}`);
        check("names", `seed ${seed}: the button is dim for 2 seconds after a tap, and a tap on the dim button does not change the name`, dimAfter && bright && tapDim === renamed.one, JSON.stringify({ dimAfter, bright, tapDim }));
        if (seed === SEEDS[0]) await one.shot(path.join(SHOTS, "name-panel.jpg"));
        console.log(`  seed ${seed}: the name "${name}"; the reply to a name with text: ${JSON.stringify(reply)}; the new name "${renamed.one}"; the bodies in the second browser: ${renamed.seen.join(", ")}`);
        check("names", `seed ${seed}: a name with text gets "error", and the name does not change`, reply === null && afterText.one === name && afterText.bodies.every((other) => other === name) && afterText.seen.every((other) => other === name), JSON.stringify(afterText));
        check("names", `seed ${seed}: the new name comes from the lists, and all the bodies have it`, renamed.one !== name && /^[A-Z][a-z]+ [A-Z][a-z]+ [1-9][0-9]$/.test(renamed.one) && renamed.bodies.length >= 3 && renamed.bodies.every((other) => other === renamed.one), JSON.stringify(renamed));
        check("names", `seed ${seed}: the second browser sees the new name on the bodies`, renamed.seen.length === renamed.bodies.length && renamed.seen.every((other) => other === renamed.one), renamed.seen.join(", "));
        check("names", `seed ${seed}: the pages have no error`, one.errors.length + two.errors.length === 0, [...one.errors, ...two.errors].slice(0, 2).join(" | "));
      } finally {
        await browser.close();
        await server.stop();
      }
    }
  },

  // Plan 0005, play test 5: the story of a long world, 35 crossings or more. Screenshots of
  // the end view at the newest land, in the middle and at the first land. The size of the
  // picture. The world comes from scripts/make_long_world.exs.
  async longstory() {
    const rivers = Number(process.env.STORY_RIVERS || 35);
    for (const seed of SEEDS) {
      const file = path.join(root, `tmp/long-story-${seed}.bin`);
      const made = spawnSync("mix", ["run", "--no-start", "scripts/make_long_world.exs", String(rivers), file, String(seed)], { cwd: root, encoding: "utf8" });
      console.log(`  ${made.stdout.trim().split("\n").pop()}`);
      const server = await startServer({ save: file, keep: true });
      const browser = await launch();
      try {
        const session = await open(browser);
        await sleep(2000);
        await session.tapOn("storyButton");
        await session.page.waitForFunction(() => window.colony.story.state().phase === "play");
        await sleep(1500);
        await session.tapOn("storyClose");
        await session.page.waitForFunction(() => window.colony.story.state().phase === "end");
        await sleep(3500);
        const views = {};
        const look = async (name) => {
          views[name] = (await session.page.evaluate(() => window.colony.story.state())).view;
          if (seed === SEEDS[0]) await session.shot(path.join(SHOTS, `story-${name}.jpg`));
        };
        await look("newest");
        // A tap on the strip, in its middle and at its bottom.
        const strip = await session.page.evaluate(() => {
          const box = document.getElementById("storyStrip").getBoundingClientRect();
          return [box.left + box.width / 2, box.top, box.height];
        });
        await session.touch.tap(4, strip[0], strip[1] + strip[2] / 2);
        await sleep(800);
        await look("middle");
        await session.touch.tap(4, strip[0], strip[1] + strip[2] - 2);
        await sleep(800);
        await look("first");
        // One finger moves the view to the north.
        await session.touch.down(5, 200, 200);
        for (let i = 1; i <= 8; i++) await session.touch.move(5, 200, 200 + i * 30);
        await session.touch.up(5);
        await sleep(500);
        const moved = (await session.page.evaluate(() => window.colony.story.state())).view;
        const world = (await session.page.evaluate(() => window.colony.story.state())).world;
        const picture = await session.page.evaluate(async () => {
          const result = await window.colony.picture();
          return { data: result.data, bytes: result.bytes, pixels: result.pixels, parts: result.parts, whole: result.plan.whole };
        });
        if (seed === SEEDS[0]) writeFileSync(path.join(SHOTS, "story-picture.jpg"), Buffer.from(picture.data.split(",")[1], "base64"));
        const megabytes = picture.bytes / 1048576;
        console.log(`  seed ${seed}: the world from ${world.south.toFixed(0)} to ${world.north.toFixed(0)}; the views ${JSON.stringify(views)}; after the finger ${JSON.stringify(moved)}; the picture ${picture.pixels.join(" x ")} pixels, ${megabytes.toFixed(2)} MB, ${picture.parts} parts, ${picture.whole ? "all the world" : "the newest 8 lands and the strip"}`);
        check("longstory", `seed ${seed}: the end view starts at the newest land`, views.newest.top >= world.north - 2, `${views.newest.top.toFixed(0)} of ${world.north.toFixed(0)}`);
        check("longstory", `seed ${seed}: a tap on the strip moves the view to the middle and to the first land`, Math.abs((views.middle.top + views.middle.bottom) / 2 - (world.north + world.south) / 2) < 20 && views.first.bottom <= world.south + 2, `${JSON.stringify(views.middle)} ${JSON.stringify(views.first)}`);
        check("longstory", `seed ${seed}: one finger moves the view`, moved.top > views.first.top + 10, `${views.first.top.toFixed(0)} to ${moved.top.toFixed(0)}`);
        check("longstory", `seed ${seed}: the picture is 4,096 pixels high or less and 3 MB or less`, picture.pixels[1] <= 4096 && picture.bytes <= 3 * 1048576, `${picture.pixels.join(" x ")}, ${megabytes.toFixed(2)} MB`);
        check("longstory", `seed ${seed}: the page has no error`, session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
      } finally {
        await browser.close();
        await server.stop();
      }
    }
  },

  // The dead screen: 4 carriers, 3 spare bodies and one fast player for 3 minutes
  // (plan 0004, test 3; plan 0006, tests 1 and 2). `DEAD_RUNS` runs for each seed. The
  // target of plan 0006: no time of 30 s or more with no lock while the colony has 5 spare
  // bodies or more.
  async deadscreen() {
    const runs = Number(process.env.DEAD_RUNS || 1);
    for (const seed of SEEDS) {
      for (let run = 1; run <= runs; run++) {
        const server = await startServer({ carriers: 4, spare: 3, helpers: 0, seed });
        const browser = await launch();
        try {
          const session = await open(browser);
          const buttons = new Set();
          const gap = { from: 0, locks: -1, longest: 0, at: 0 };
          const final = await playNew(session, {
            limit: 180,
            done: () => false,
            each: async (state, seconds) => {
              buttons.add(state.button);
              if (state.locks !== gap.locks || state.spare < 5) {
                gap.locks = state.locks;
                gap.from = seconds;
              } else if (seconds - gap.from > gap.longest) {
                gap.longest = seconds - gap.from;
                gap.at = Math.round(gap.from);
              }
            },
          });
          const takes = foodTakes(server.log());
          console.log(`  seed ${seed}, run ${run}: ${final.locks} locks, ${final.stage - 1} crossings, ${final.food} food, buttons ${[...buttons].join(" ")}, the longest time with no lock and 5 spare bodies or more ${gap.longest.toFixed(1)} s (from ${gap.at} s), with the stick pushing ${session.held.seconds} s at ${JSON.stringify(session.held.at)}, the longest time that the stick pushed to an open cell or a pile and the body stayed in 0.5 cells ${session.stuck.seconds} s at ${JSON.stringify(session.stuck.at)}, the longest time with no guide and no bright button ${session.longestIdle.toFixed(1)} s, food takes ${JSON.stringify(takes)}, the held body went along the way ${final.helds} times`);
          check("deadscreen", `seed ${seed}, run ${run}: the body is never held: never 3 s or more with the stick pushing to an open cell or a pile and the body in 0.5 cells`, session.stuck.seconds < 3, `${session.stuck.seconds} s at ${JSON.stringify(session.stuck.at)}`);
          check("deadscreen", `seed ${seed}, run ${run}: no time of 30 s or more with no lock while the colony has 5 spare bodies or more`, gap.longest < 30, `${gap.longest.toFixed(1)} s, ${final.locks} locks, ${final.stage - 1} crossings`);
          check("deadscreen", `seed ${seed}, run ${run}: the player always has a guide or a bright button`, session.longestIdle < 3, `${session.longestIdle.toFixed(1)} s`);
          check("deadscreen", `seed ${seed}, run ${run}: the page has no error`, session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
        } finally {
          await browser.close();
          await server.stop();
        }
      }
    }
  },

  // Plan 0006, play test 5: what a person sees. The body stands in the middle of bridge 1
  // while the carriers go across it in the two directions. 10 screenshots 1 second apart.
  // WORKER_MOVE (cells or boids) tells how the workers move.
  async bridge() {
    const move = process.env.WORKER_MOVE || "cells";
    for (const seed of SEEDS.slice(0, 1)) {
      const server = await startServer({ helpers: 2, carriers: 30, seed });
      const browser = await launch();
      try {
        const session = await open(browser);
        await session.page.waitForFunction(() => window.colony.world.stage >= 2, null, { timeout: 180000 });
        // The middle cell of bridge 1 on the way to pile 1.
        const target = await session.page.evaluate(() => {
          const { world } = window.colony;
          const grid = world.grid;
          const cells = [...world.locked.keys()].filter((cell) => grid.river(cell) === 1).sort((a, b) => grid.z(a) - grid.z(b));
          return cells[Math.floor(cells.length / 2)];
        });
        const t0 = Date.now();
        while (Date.now() - t0 < 60000) {
          const look = await session.page.evaluate((cell) => {
            const { world, guide, renderer } = window.colony;
            const grid = world.grid;
            const distance = Math.hypot(grid.x(cell) - world.me.x, grid.z(cell) - world.me.z);
            const route = guide.route("pile", world.me.x, world.me.z);
            const me = renderer.project(world.me.x, 0, world.me.z);
            const to = distance < 2 || !route ? [grid.x(cell), grid.z(cell)] : [route.aimX, route.aimZ];
            const aim = renderer.project(to[0], 0, to[1]);
            return { distance, me, aim };
          }, target);
          if (look.distance < 0.3) break;
          const dx = look.aim[0] - look.me[0];
          const dy = look.aim[1] - look.me[1];
          const length = Math.hypot(dx, dy) || 1;
          await session.stick(dx / length, -dy / length);
          await sleep(50);
        }
        await session.stick(0, 0);
        // The carriers on bridge 1 that go to the north (to the pile) and to the south.
        const onBridge = () =>
          session.page.evaluate(() => {
            const { world } = window.colony;
            const w = world.workers;
            const grid = world.grid;
            let north = 0;
            let south = 0;
            for (let id = 0; id < world.workerEnd; id++) {
              if (!w.alive[id] || !w.carrier[id]) continue;
              const cell = grid.cellAt(w.x[id], w.z[id]);
              if (cell < 0 || grid.river(cell) !== 1) continue;
              if (w.carry[id]) south++;
              else north++;
            }
            return { north, south };
          });
        // Wait until carriers go in the two directions: the first carriers with food come
        // back from the pile.
        const waited = Date.now();
        for (;;) {
          const count = await onBridge();
          if ((count.north > 0 && count.south > 0) || Date.now() - waited > 40000) break;
          await sleep(250);
        }
        await session.page.evaluate(() => (window.colony.renderer.scale = 2));
        await sleep(1500);
        const counts = [];
        for (let i = 1; i <= 10; i++) {
          const started = Date.now();
          await session.page.screenshot({ path: path.join(SHOTS, `bridge-${move}-${String(i).padStart(2, "0")}.jpg`), type: "jpeg", quality: 80 });
          counts.push(await onBridge());
          await sleep(Math.max(0, 1000 - (Date.now() - started)));
        }
        await session.page.evaluate(() => (window.colony.renderer.scale = 0.5));
        console.log(`  ${move}, seed ${seed}: the carriers on bridge 1 in each screenshot (north with no food, south with food): ${counts.map((c) => `${c.north}/${c.south}`).join(" ")}`);
        check("bridge", `${move}: carriers on the bridge in the two directions`, counts.some((c) => c.north > 0) && counts.some((c) => c.south > 0), JSON.stringify(counts));
        check("bridge", `${move}: the page has no error`, session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
      } finally {
        await browser.close();
        await server.stop();
      }
    }
  },

  // 4. My bodies: a player locks 5 bodies, takes a new name, and loads the page again. All
  // 5 bodies have the new name, and the panel shows 5 bodies and the walks.
  async bodies() {
    for (const seed of SEEDS) {
      const server = await startServer({ helpers: 0, seed });
      const browser = await launch();
      try {
        const session = await open(browser);
        const before = await session.state();
        await playNew(session, { limit: 240, done: (state) => state.locks >= 5 });
        // The bodies of my person, as the page sees them.
        const mine = () =>
          session.page.evaluate(() => {
            const { world } = window.colony;
            return [...world.locked.values()].filter((body) => body.owner === world.person && !body.helper).map((body) => body.name);
          });
        const locked = await mine();
        // A tap on my name opens the panel. The button of the panel gives a new name.
        await session.tapOn("me");
        await session.page.waitForFunction(() => !document.getElementById("panel").hidden);
        await session.tapOn("panelNew");
        await sleep(800);
        const name = (await session.state()).name;
        // The page loads again, with the same local storage.
        await session.page.reload();
        await session.page.waitForFunction(() => window.colony && window.colony.world.ready);
        await sleep(1500);
        const after = await mine();
        const again = await session.state();
        await session.tapOn("me");
        await session.page.waitForFunction(() => document.getElementById("panelBodies").textContent !== "0", null, { timeout: 5000 }).catch(() => {});
        await sleep(2500);
        const panel = await session.page.evaluate(() => ({
          name: document.getElementById("panelName").textContent,
          bodies: Number(document.getElementById("panelBodies").textContent),
          food: Number(document.getElementById("panelFood").textContent),
          walks: Number(document.getElementById("panelWalks").textContent),
        }));
        if (seed === SEEDS[0]) await session.shot(path.join(SHOTS, "name-panel.jpg"));
        console.log(`  seed ${seed}: ${locked.length} bodies of "${before.name}", new name "${name}", after the load: ${after.length} bodies, the panel ${JSON.stringify(panel)}`);
        check("bodies", `seed ${seed}: the player locked 5 bodies`, locked.length >= 5, `${locked.length}`);
        check("bodies", `seed ${seed}: after the load, all the bodies have the new name`, after.length === locked.length && after.every((other) => other === name) && name !== before.name, after.join(", "));
        check("bodies", `seed ${seed}: the page has the new name after the load`, again.name === name, again.name);
        check("bodies", `seed ${seed}: the panel shows the bodies and the walks`, panel.name === name && panel.bodies === locked.length && panel.walks >= 0, JSON.stringify(panel));
        check("bodies", `seed ${seed}: the page has no error`, session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
      } finally {
        await browser.close();
        await server.stop();
      }
    }
  },

  // 5. Two browsers: the same records, the same story, and the same marks of the open cells.
  async two() {
    const server = await startServer({ helpers: 0, seed: SEEDS[0] });
    const browser = await launch();
    try {
      const one = await open(browser);
      const two = await open(browser);
      // The marks of the open cells: each open cell with its gain, and the cells that are bright.
      const marks = (session) =>
        session.page.evaluate(() => {
          const { world } = window.colony;
          const open = [...world.open].sort((a, b) => a[0] - b[0]);
          return { open, bright: open.filter(([, gain]) => gain >= world.openBest).map(([cell]) => cell), spare: world.spare };
        });
      let compared = 0;
      let same = 0;
      await Promise.all([
        playNew(one, { limit: 300, done: (state) => state.stage >= 3 }),
        playNew(two, {
          limit: 300,
          done: (state) => state.stage >= 3,
          each: async () => {
            const [a, b] = await Promise.all([marks(one), marks(two)]);
            compared++;
            if (JSON.stringify(a) === JSON.stringify(b)) same++;
          },
        }),
      ]);
      await sleep(1500);
      const [a, b] = [await one.state(), await two.state()];
      const record = a.records.find((other) => other.id === 1);
      for (const session of [one, two]) await session.tapOn("storyButton");
      await Promise.all([one, two].map((session) => session.page.waitForFunction(() => window.colony.story.state().phase === "play" && window.colony.story.info, null, { timeout: 10000 })));
      const stories = await Promise.all([one, two].map((session) => session.page.evaluate(() => window.colony.story.data())));
      // The walks on the bodies are a live number: the workers walk all the time, and the
      // two pages ask for the story at two moments. The story is the same without them.
      const walks = stories.map((story) => story.names.map((entry) => entry.walks));
      const still = stories.map((story) => ({ locks: story.locks, names: story.names.map(({ walks: _, ...entry }) => entry) }));
      console.log(`  the marks of the open cells were the same in ${same} of ${compared} looks`);
      check("two", "the two players see the same records", JSON.stringify(a.records) === JSON.stringify(b.records), a.records.map((r) => `river ${r.id}: ${r.names.map((n) => `${n.name} ${n.bodies}`).join(", ")}`).join("; "));
      check("two", "a record has the names of the two players", record && [a.name, b.name].every((name) => record.names.some((entry) => entry.name === name && entry.bodies > 0)));
      console.log(`  the walks of the players in the two stories: ${JSON.stringify(walks)}`);
      check("two", "the two players see the same story", JSON.stringify(still[0]) === JSON.stringify(still[1]), `${stories[0].locks.length} locks, ${stories[0].names.length} names`);
      // A look can fall between two messages of the server: one page has the new open
      // cells, the other not yet. Most of the looks must be the same.
      check("two", "the two players see the same marks of the open cells", compared > 0 && same / compared >= 0.9, `${same} of ${compared}`);
      check("two", "the pages have no error", one.errors.length + two.errors.length === 0, [...one.errors, ...two.errors].slice(0, 2).join(" | "));
    } finally {
      await browser.close();
      await server.stop();
    }
  },

  // 6. A long world: 20 fast clients for 20 minutes. Then a browser opens the game and the
  // story: the frame time, the size of the first messages and the size of the picture.
  async longworld() {
    const minutes = Number(process.env.LONG_MINUTES || 20);
    const server = await startServer({ helpers: 0, seed: SEEDS[0], save: path.join(root, "tmp/long-world.bin") });
    try {
      // The young world, for a comparison.
      let browser = await launch();
      let session = await open(browser);
      await sleep(3000);
      const young = { frames: await frameTime(session), ground: await frameTime(session, true), rivers: (await session.page.evaluate(() => window.colony.world.grid.rivers.length)) };
      await browser.close();

      const result = await crowd(20, minutes, (...words) => console.log("  ", ...words));
      console.log(`  20 fast clients, ${minutes} minutes: ${result.crossed} crossings`);

      browser = await launch();
      const sizes = [];
      session = await open(browser, "", false, null);
      // The page opened before the count: open it again with the count.
      const counter = await countMessages(session);
      await session.page.reload();
      await session.page.waitForFunction(() => window.colony && window.colony.world.ready);
      await sleep(4000);
      sizes.push(...counter);
      const world = await session.page.evaluate(() => ({ rivers: window.colony.world.grid.rivers.length, rows: window.colony.world.grid.rows, locked: window.colony.world.locked.size, stage: window.colony.world.stage }));
      const old = { frames: await frameTime(session), ground: await frameTime(session, true) };
      const largest = [...sizes].sort((a, b) => b - a);
      await session.tapOn("storyButton");
      await session.page.waitForFunction(() => window.colony.story.state().phase === "play");
      const story = await session.page.evaluate(() => window.colony.story.state());
      await session.tapOn("storyClose");
      await session.page.waitForFunction(() => window.colony.story.state().phase === "end");
      await sleep(3000);
      await session.shot(path.join(SHOTS, "story-long-world.jpg"));
      const picture = await session.page.evaluate(async () => {
        const result = await window.colony.picture();
        return { bytes: Math.floor(((result.data.length - result.data.indexOf(",") - 1) * 3) / 4), parts: window.colony.story.pictureParts, names: result.names.length };
      });
      console.log(`  the young world (${young.rivers} rivers): frame time ${JSON.stringify(young.frames)}, with no body ${JSON.stringify(young.ground)}`);
      console.log(`  the long world (${world.stage - 1} crossings, ${world.rivers} rivers, ${world.rows} rows, ${world.locked} locked bodies): frame time ${JSON.stringify(old.frames)}, with no body ${JSON.stringify(old.ground)}`);
      console.log(`  the first messages: ${largest.slice(0, 3).join(", ")} bytes, all ${sizes.reduce((a, b) => a + b, 0)} bytes in ${sizes.length} messages`);
      console.log(`  the story: ${story.total} bodies in ${story.seconds} s. The picture: ${picture.bytes} bytes, ${picture.parts} parts, ${picture.names} names`);
      check("longworld", "the colony crossed 20 rivers or more", result.crossed >= 20, `${result.crossed}`);
      // The same picture (no body) in the two worlds: the length of the world must not make
      // the frame slower. The bodies near the camera are different in the two worlds.
      check("longworld", "the frame time does not increase in the long world", old.ground.median <= young.ground.median * 1.25, `${young.ground.median} ms and ${old.ground.median} ms with no body`);
      check("longworld", "the story takes 40 seconds at the most", story.seconds <= 40, `${story.seconds} s`);
      check("longworld", "the page has no error", session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
      await browser.close();
    } finally {
      await server.stop();
    }
  },

  // The screenshots of section 5.3.
  async shots() {
    const shot = (session, name) => session.shot(path.join(SHOTS, `${name}.jpg`));
    const taken = new Set();
    const server = await startServer({ helpers: 0, seed: SEEDS[0] });
    const browser = await launch();
    try {
      const session = await open(browser);
      const once = async (name, ok) => {
        if (!ok || taken.has(name)) return;
        taken.add(name);
        await shot(session, name);
      };
      let stage = 1;
      let crossedAt = null;
      await playNew(session, {
        limit: Number(process.env.SHOT_SECONDS || 360),
        done: () => taken.size >= 12,
        each: async (state, seconds) => {
          const guide = await session.page.evaluate(() => {
            const current = window.colony.player.current;
            const { world } = window.colony;
            const gains = [...world.open.values()];
            return { kind: current ? current.kind : null, mark: Boolean(window.colony.view().mark), wider: gains.some((gain) => gain > 0) && gains.some((gain) => gain < world.openBest) };
          });
          await once("workers", seconds > 4 && state.carriers > 0 && state.spare > 0);
          await once(`button-${state.button}`, true);
          await once(`guide-${guide.kind}`, guide.kind !== null && guide.mark);
          await once("wider", guide.wider);
          if (state.stage > stage) {
            stage = state.stage;
            crossedAt = seconds;
          }
          // Some seconds after a crossing: the carriers carry the eggs to the new nest. The
          // camera looks at the new nest for the picture.
          if (crossedAt !== null && seconds - crossedAt > 4 && stage >= 2 && !taken.has("nest-move")) {
            const eggs = await session.page.evaluate(() => {
              const w = window.colony.world.workers;
              let count = 0;
              for (let id = 0; id < window.colony.world.workerEnd; id++) if (w.alive[id] && w.carry[id] === 2) count++;
              return count;
            });
            if (eggs >= 3) {
              taken.add("nest-move");
              await session.page.evaluate(() => {
                const { world, camera } = window.colony;
                window.colony.freeze(true);
                Object.assign(camera, { x: world.grid.x(world.nest), z: world.grid.z(world.nest) + 3 });
              });
              await shot(session, "nest-move");
              await session.page.evaluate(() => window.colony.freeze(false));
            }
          }
        },
      });
    } finally {
      await browser.close();
      await server.stop();
    }

    // Few workers: the colony has no spare body, and the guide shows a pile.
    const server3 = await startServer({ helpers: 0, carriers: 4, spare: 3, seed: SEEDS[0] });
    const browser3 = await launch();
    try {
      const session = await open(browser3);
      await playNew(session, {
        limit: 150,
        done: () => taken.has("button-none") && taken.has("guide-pile"),
        each: async (state) => {
          const guide = await session.page.evaluate(() => {
            const current = window.colony.player.current;
            return { kind: current ? current.kind : null, mark: Boolean(window.colony.view().mark) };
          });
          if (state.button === "none" && !taken.has("button-none")) {
            taken.add("button-none");
            await shot(session, "button-none");
          }
          if (guide.kind === "pile" && guide.mark && !taken.has("guide-pile")) {
            taken.add("guide-pile");
            await shot(session, "guide-pile");
          }
        },
      });
      console.log(`  screenshots: ${[...taken].sort().join(", ")}`);
    } finally {
      await browser3.close();
      await server3.stop();
    }

    // Lands 5 to 8 and the story of a world with 10 rivers: a world that the script
    // scripts/make_long_world.exs made. Without the file, these screenshots are not made:
    //     mix run --no-start scripts/make_long_world.exs 10 tmp/long10.bin 7
    const long = path.join(root, "tmp/long10.bin");
    const copy = path.join(root, "tmp/long10-play.bin");
    try {
      copyFileSync(long, copy);
    } catch (_) {
      console.log("  no tmp/long10.bin: no screenshot of lands 5 to 8 and of the story (see scripts/make_long_world.exs)");
      return;
    }
    const server2 = await startServer({ save: copy, keep: true });
    const browser2 = await launch();
    try {
      const session = await open(browser2);
      await sleep(2000);
      // The camera looks at lands 5 to 8 from high above.
      await session.page.evaluate(() => {
        const { world, camera } = window.colony;
        const grid = world.grid;
        const z = ((grid.rivers[5].start + grid.rivers[8].start) / 2) * 0.866;
        window.colony.freeze(true);
        Object.assign(camera, { x: 30, z: z - 4, height: 58, distance: 26, turn: 0 });
      });
      await session.shot(path.join(SHOTS, "lands-5-to-8.jpg"));
      await session.page.evaluate(() => window.colony.freeze(false));
      await session.tapOn("storyButton");
      await session.page.waitForFunction(() => window.colony.story.state().phase === "play");
      await sleep(6000);
      await session.shot(path.join(SHOTS, "story-10-rivers-play.jpg"));
      await session.tapOn("storyClose");
      await sleep(3500);
      await session.shot(path.join(SHOTS, "story-10-rivers.jpg"));
      console.log("  screenshots: lands-5-to-8, story-10-rivers-play, story-10-rivers");
    } finally {
      await browser2.close();
      await server2.stop();
    }
  },

  // Plan 0007, play test 3: a new person. The title screen shows; the person taps "Play".
  // The first lock must come 15 seconds or less after the tap. A first run makes the
  // pictures 0, 2, 5 and 10 seconds after the tap. Then one run for each seed with no
  // pictures measures the time.
  async newperson() {
    for (const [index, seed] of [SEEDS[0], ...SEEDS].entries()) {
      const pictures = index === 0;
      const server = await startServer({ helpers: 2, seed });
      const browser = await launch();
      try {
        const session = await open(browser, "", false);
        await session.page.waitForFunction(() => window.colony && window.colony.world.ready && !document.getElementById("title").hidden, null, { timeout: 30000 });
        const title = await session.page.evaluate(() => ({ name: document.getElementById("titleName").textContent, goal: document.getElementById("titleGoal").textContent, play: document.getElementById("play").textContent }));
        if (pictures) {
          await sleep(2000);
          await session.shot(path.join(SHOTS, "newperson-title.jpg"));
          await session.page.evaluate(() => (window.colony.renderer.scale = 2));
        }
        await session.tapOn("play");
        const tapped = Date.now();
        const marks = [0, 2, 5, 10];
        let first = null;
        await playNew(session, {
          limit: 30,
          seed,
          done: (state, seconds) => (pictures ? seconds >= 10.5 : state.locks > 0),
          each: async (state, seconds) => {
            if (state.locks > 0 && first === null) first = (Date.now() - tapped) / 1000;
            while (pictures && marks.length > 0 && seconds >= marks[0]) {
              const mark = marks.shift();
              await session.page.screenshot({ path: path.join(SHOTS, `newperson-${String(mark).padStart(2, "0")}s.jpg`), type: "jpeg", quality: 82 });
            }
          },
        });
        if (pictures) {
          console.log(`  the title: ${JSON.stringify(title)}; pictures at 0, 2, 5 and 10 s after the tap (with the pictures, the first lock after ${first === null ? "none" : first.toFixed(1) + " s"})`);
          check("newperson", "the title screen shows the name, the goal and Play", title.name === "Colony" && /Your body is the bridge/.test(title.goal) && title.play === "Play", JSON.stringify(title));
        } else {
          console.log(`  seed ${seed}: the first lock ${first === null ? "none in 30 s" : `${first.toFixed(1)} s after the tap`}`);
          check("newperson", `seed ${seed}: the first lock 15 s or less after the tap on Play`, first !== null && first <= 15, first === null ? "none" : `${first.toFixed(1)} s`);
        }
        check("newperson", `${pictures ? "pictures" : `seed ${seed}`}: the page has no error`, session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
      } finally {
        await browser.close();
        await server.stop();
      }
    }
  },

  // Plan 0007, play test 4: a lost connection. The server stops for 10 seconds: the sign
  // "Connecting" shows in 2 seconds or less, and it goes 2 seconds or less after the server
  // answers again. Then the server stops for 40 seconds: the screen "The game server does
  // not answer" shows, and "Try again" brings the person back into the game.
  async lost() {
    const save = path.join(root, "tmp/play-world-lost.bin");
    let server = await startServer({ helpers: 2, seed: SEEDS[0], save });
    const browser = await launch();
    try {
      const session = await open(browser);
      await playNew(session, { limit: 8, seed: 1, done: () => false });
      const name = (await session.state()).name;
      const look = () => session.page.evaluate(() => ({ connecting: !document.getElementById("connecting").hidden, screen: document.getElementById("screen").hidden ? null : document.getElementById("screenText").textContent, dim: document.body.classList.contains("offline") }));
      const until = async (test, limit) => {
        const start = Date.now();
        while (Date.now() - start < limit) {
          const now = await look();
          if (test(now)) return { seconds: (Date.now() - start) / 1000, look: now };
          await sleep(100);
        }
        return { seconds: null, look: await look() };
      };

      // 10 seconds. The time counts from the start of the stop of the server.
      const stopping = server.stop();
      const shown = await until((now) => now.connecting && now.dim, 5000);
      await stopping;
      await session.shot(path.join(SHOTS, "lost-connecting.jpg"));
      await sleep(Math.max(0, 10000 - (shown.seconds || 5) * 1000 - 1000));
      server = await startServer({ helpers: 2, seed: SEEDS[0], save, keep: true });
      const gone = await until((now) => !now.connecting && !now.dim && now.screen === null, 10000);
      console.log(`  10 s: "Connecting" after ${shown.seconds} s, gone ${gone.seconds} s after the server answered`);
      check("lost", "the server stops: the sign Connecting shows in 2 s or less, and the world is dim", shown.seconds !== null && shown.seconds <= 2, `${shown.seconds} s`);
      check("lost", "the server is back: the sign goes in 2 s or less", gone.seconds !== null && gone.seconds <= 2, `${gone.seconds} s`);
      await playNew(session, { limit: 5, seed: 2, done: () => false });

      // 40 seconds.
      const stopped = Date.now();
      const stopping2 = server.stop();
      const screen = await until((now) => now.screen !== null, 38000);
      await stopping2;
      await session.shot(path.join(SHOTS, "lost-no-answer.jpg"));
      // "Try again" while the server is still stopped: the page loads again (the service
      // worker has its files) and tries again: the screen comes back after 5 seconds.
      await session.tapOn("screenTry");
      await session.page.waitForFunction(() => window.colony && document.readyState === "complete", null, { timeout: 15000 });
      const again = await until((now) => now.screen !== null, 15000);
      await sleep(Math.max(0, 40000 - (Date.now() - stopped)));
      server = await startServer({ helpers: 2, seed: SEEDS[0], save, keep: true });
      // The server is back: the page connects by itself, or the person taps "Try again".
      const still = (await look()).screen !== null;
      if (still) await session.tapOn("screenTry");
      await session.page.waitForFunction(() => window.colony && window.colony.world.ready && !document.getElementById("title").hidden, null, { timeout: 30000 });
      await sleep(1000);
      const playText = await session.page.evaluate(() => document.getElementById("play").textContent);
      await session.tapOn("play");
      await session.page.waitForFunction(() => window.colony.world.me.alive && window.colony.net.look === false, null, { timeout: 20000 });
      const back = await session.state();
      console.log(`  40 s: the screen "${screen.look.screen}" after ${screen.seconds} s; a tap on Try again with no server: the page loaded again, and the screen "${again.look.screen}" came back after ${again.seconds} s; at the start of the server the screen ${still ? "was there, and the test tapped Try again" : "was not there: the page connected by itself"}; then the title "${playText}", and the body of ${back.name} (before: ${name})`);
      check("lost", "the server stops for 40 s: the screen The game server does not answer shows", screen.seconds !== null && /does not answer/.test(screen.look.screen), `after ${screen.seconds} s`);
      check("lost", "Try again loads the page again and tries again", again.seconds !== null, `the screen after ${again.seconds} s`);
      check("lost", "after the server is back, the same person plays again", back.name === name && playText.includes(name), `${playText}, ${back.name}`);
      // The browser writes an error for each refused connection while the server is
      // stopped: that is the test. Other errors count.
      const errors = session.errors.filter((text) => !/WebSocket connection to .* failed/.test(text));
      check("lost", "the page has no error", errors.length === 0, errors.slice(0, 2).join(" | "));
    } finally {
      await browser.close();
      await server.stop();
    }
  },

  // Plan 0007, play test 5: no network at the start. The person opened the game one time
  // before (the service worker keeps the files). With no network, the page shows the screen
  // of the connection. Then the network comes back, the person taps "Try again", and the
  // game starts.
  async offline() {
    const server = await startServer({ helpers: 2, seed: SEEDS[0] });
    const browser = await launch();
    try {
      let session = await open(browser);
      await session.page.waitForFunction(() => navigator.serviceWorker.controller !== null, null, { timeout: 20000 });
      const context = session.context;
      await session.page.close();
      await context.setOffline(true);
      const page = await context.newPage();
      const errors = [];
      page.on("pageerror", (error) => errors.push(error.message));
      await page.goto(`${process.env.COLONY_URL || "http://localhost:4000/"}?scale=0.5`).catch((error) => errors.push(error.message));
      const shown = await page.waitForFunction(() => !document.getElementById("screen").hidden, null, { timeout: 15000 }).then(() => true, () => false);
      const text = shown ? await page.evaluate(() => document.getElementById("screenText").textContent) : null;
      if (shown) await page.screenshot({ path: path.join(SHOTS, "offline-start.jpg"), type: "jpeg", quality: 82 });
      console.log(`  with no network: ${shown ? `the screen "${text}"` : "no screen"}`);
      await context.setOffline(false);
      // The screen can go by itself: the socket connects again each second. The test taps
      // the middle of "Try again" at once, as a person does.
      const box = await page.evaluate(() => {
        if (document.getElementById("screen").hidden) return null;
        const rect = document.getElementById("screenTry").getBoundingClientRect();
        return [rect.left + rect.width / 2, rect.top + rect.height / 2];
      });
      const still = box !== null;
      if (still) await page.touchscreen.tap(box[0], box[1]);
      await page.waitForFunction(() => window.colony && window.colony.world.ready && !document.getElementById("title").hidden, null, { timeout: 30000 });
      await page.click("#play", { timeout: 10000 });
      const played = await page.waitForFunction(() => window.colony.world.me.alive && window.colony.net.look === false, null, { timeout: 20000 }).then(() => true, () => false);
      console.log(`  with no network: the page ${shown ? `shows "${text}"` : "shows no screen"}; with the network: ${still ? "the test tapped Try again" : "the screen went by itself"}; the game ${played ? "started" : "did not start"}`);
      check("offline", "no network at the start: the page shows the screen of the connection with Try again", shown && /network|answer/.test(text), `${text}`);
      check("offline", "the network comes back: Try again starts the game", played);
      check("offline", "the page has no error", errors.length === 0, errors.slice(0, 2).join(" | "));
    } finally {
      await browser.close();
      await server.stop();
    }
  },

  // Plan 0007, play test 6: a slow phone. The processor of the browser is 4 times slower,
  // the screen is 390 x 844, and 19 fast clients with no browser play in the same world.
  // The frame time is measured three times while the person plays. The target: a median
  // of 33 ms or less.
  async slowphone() {
    const server = await startServer({ helpers: 0, seed: SEEDS[0] });
    const browser = await launch();
    try {
      const session = await open(browser);
      const cdp = await session.context.newCDPSession(session.page);
      await cdp.send("Emulation.setCPUThrottlingRate", { rate: 4 });
      const fast = crowd(19, 2.5, () => {});
      const samples = [];
      for (let i = 0; i < 3; i++) {
        await playNew(session, { limit: 30, seed: 3 + i, done: () => false });
        const players = await session.page.evaluate(() => window.colony.world.names.size);
        samples.push({ ...(await frameTime(session)), players });
      }
      const work = await pageWork(session, cdp);
      await cdp.send("Emulation.setCPUThrottlingRate", { rate: 1 });
      await session.shot(path.join(SHOTS, "slowphone.jpg"));
      await fast;
      const medians = samples.map((sample) => sample.median).sort((a, b) => a - b);
      console.log(`  the processor 4 times slower, 390 x 844, 20 players: ${samples.map((sample) => `median ${sample.median} ms, 95th percentile ${sample.p95} ms (${sample.players} names, ${sample.parts} of ${sample.all} parts)`).join("; ")}`);
      console.log(`  in a trace of ${work.frames} frames: the main thread of the page works ${work.busy} ms in each frame; of that, ${work.read} ms is the read back of the picture (ReadPixels), and ${work.page} ms is the page: its code ${work.script} ms, style and layout ${work.layout} ms, paint ${work.paint} ms`);
      check("slowphone", "the median frame time is 33 ms or less", medians[1] <= 33, `${medians[1]} ms`);
      check("slowphone", "the work of the page in each frame, with no read back of the picture, is 33 ms or less", work.page <= 33, `${work.page} ms`);
      check("slowphone", "the page has no error", session.errors.length === 0, session.errors.slice(0, 2).join(" | "));
    } finally {
      await browser.close();
      await server.stop();
    }
  },
};

const names = process.argv.slice(2).length > 0 ? process.argv.slice(2) : ["slow", "carry", "names", "longstory"];
for (const name of names) {
  if (!tests[name]) throw new Error(`There is no test "${name}".`);
  console.log(`\nTest "${name}"`);
  try {
    await tests[name]();
  } catch (error) {
    check(name, `the test runs to its end (${error.message.split("\n")[0]})`, false);
  }
}
const failed = results.filter((result) => !result.ok);
writeFileSync(path.join(root, `tmp/play-results-${names.join("-")}.json`), JSON.stringify(results, null, 1));
console.log(`\n${results.length - failed.length} of ${results.length} targets are met.`);
process.exit(failed.length === 0 ? 0 : 1);
