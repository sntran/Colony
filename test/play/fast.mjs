// Play test 2 of plan 0004: fast players with no browser.
//
//     node test/play/fast.mjs CLIENTS MINUTES SEED [PORT]
//
// The test starts a server with a new world of the seed on the port (4000 by default),
// runs the clients with the script of the new player, and writes the result to
// tmp/fast-CLIENTS-SEED.json. Each run uses a port of its own: runs can go at one time.

import { writeFileSync } from "node:fs";
import path from "node:path";

const [clients, minutes, seed, port = "4000"] = process.argv.slice(2);
process.env.PORT = port;
process.env.COLONY_URL = `http://localhost:${port}/`;
const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../..");
const { startServer } = await import("./server.mjs");
const { run } = await import("./crowd.mjs");

const save = path.join(root, `tmp/fast-${clients}-${seed}.bin`);
const server = await startServer({ seed: Number(seed), save, port });
try {
  const result = await run(Number(clients), Number(minutes), (...words) => console.log(`[${clients}/${seed}]`, ...words));
  result.seed = Number(seed);
  // The food takes of the players in the log of the server, with their reasons.
  result.foodTakes = { guide: 0, stand: 0 };
  for (const match of server.log().matchAll(/food take: tick \d+, player \d+, reason (guide|stand)/g)) result.foodTakes[match[1]]++;
  writeFileSync(path.join(root, `tmp/fast-${clients}-${seed}.json`), JSON.stringify(result, null, 1));
  console.log(`[${clients}/${seed}] done: ${result.crossed} crossings in ${result.seconds} s, ${result.noLock} clients with no lock, ${result.noTrip} with no trip, idle ${result.longestIdle} s, the longest time with no lock and 10 spare bodies or more ${result.longestNoLock} s (at ${result.noLockAt} s), the longest time with no lock and 5 spare bodies or more while the stick pushes ${JSON.stringify(result.longestHeld)}, food taken with no guide to the pile ${result.unwanted}, the reasons of the server ${JSON.stringify(result.foodTakes)}`);
} finally {
  await server.stop();
}
process.exit(0);
