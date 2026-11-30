// The screenshots for the stores (docs/store.md, section 5), at the sizes that the consoles
// ask for. The script starts a server with 4 helpers, waits until the colony crossed a
// river, and then opens the game in Chromium at each size:
//
// 1. "title": the title screen, with the live world behind it.
// 2. "game": the game, after the script of the new player played for 25 seconds.
// 3. "story": the story of the world.
//
//     node test/play/store.mjs [OUT]
//
// OUT is the folder of the pictures, by default docs/playtests/0007/store.

import { mkdirSync } from "node:fs";
import path from "node:path";
import { launch, open, playNew } from "./browser.mjs";
import { startServer } from "./server.mjs";

const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../..");
const OUT = path.resolve(process.argv[2] || path.join(root, "docs/playtests/0007/store"));

// The size of the screen in points, and the pixels for each point. The picture has
// width × scale by height × scale pixels.
const DEVICES = [
  { name: "play-phone", width: 360, height: 640, scale: 3 }, // 1080 × 1920
  { name: "play-tablet", width: 720, height: 1280, scale: 2 }, // 1440 × 2560
  { name: "ios-iphone", width: 440, height: 956, scale: 3 }, // 1320 × 2868
  { name: "ios-ipad", width: 1032, height: 1376, scale: 2 }, // 2064 × 2752
];

const sleep = (time) => new Promise((resolve) => setTimeout(resolve, time));

// A picture of one moment, with all the pixels of the screen.
async function picture(session, device, name) {
  await session.page.evaluate((scale) => {
    window.colony.freeze(true);
    window.colony.renderer.scale = scale;
  }, device.scale);
  await session.page.waitForTimeout(1000);
  const file = path.join(OUT, `${device.name}-${name}.jpg`);
  await session.page.screenshot({ path: file, type: "jpeg", quality: 90 });
  await session.page.evaluate(() => {
    window.colony.renderer.scale = 0.5;
    window.colony.freeze(false);
  });
  console.log(`  ${path.relative(root, file)}: ${device.width * device.scale} × ${device.height * device.scale}`);
}

mkdirSync(OUT, { recursive: true });
const server = await startServer({ helpers: 4, seed: 2027 });
const browser = await launch();
try {
  // The colony crosses the first river after about 20 seconds with 4 helpers.
  console.log("Waiting for the first crossing.");
  await sleep(40000);
  for (const device of DEVICES) {
    console.log(`${device.name}:`);
    const session = await open(browser, "", false, null, device);
    await session.page.waitForFunction(() => window.colony && window.colony.world.ready && !document.getElementById("title").hidden);
    await sleep(3000);
    await picture(session, device, "1-title");
    await session.tapOn("play");
    await session.page.waitForFunction(() => window.colony.world.me.alive && window.colony.net.look === false, null, { timeout: 20000 });
    await playNew(session, { limit: 25, done: () => false, seed: 7 });
    await sleep(1500);
    await picture(session, device, "2-game");
    await session.tapOn("storyButton");
    await session.page.waitForFunction(() => window.colony.story.state().phase === "play");
    await sleep(6000);
    await picture(session, device, "3-story");
    if (session.errors.length > 0) console.log(`  errors of the page: ${session.errors.slice(0, 3).join(" | ")}`);
    await session.context.close();
  }
} finally {
  await browser.close();
  await server.stop();
}
