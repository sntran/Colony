// Prepares the Capacitor project of the two apps. See docs/store.md.
//
//     node prepare.mjs web [--server URL] [--play-after SECONDS] [--scale PIXELS]
//     node prepare.mjs native
//
// "web" copies the files of the page (priv/static) into www/, with the address of the
// server in www/js/config.js, and writes capacitor.config.json. The address comes from
// app.config.json, or from --server (a test build, for example http://10.0.2.2:4000).
// With --play-after, the title screen taps "Play" by itself some seconds after the world
// is ready, and
// --scale sets the canvas pixels for each page pixel: only for the screenshots of the
// workflows, on an emulator or a simulator with no graphics card.
//
// "native" runs after `npx cap add android` and `npx cap add ios`: it puts the version of
// the game (priv/static/js/version.js) and the build number (BUILD_NUMBER) into the two
// projects, and the color of the icon. `mix colony.icons --native` makes the pictures.

import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import path from "node:path";

const here = path.dirname(new URL(import.meta.url).pathname);
const root = path.resolve(here, "..");
const [step, ...args] = process.argv.slice(2);
const option = (name, fallback) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : fallback;
};

// The name and the version: one place, priv/static/js/version.js.
const versionText = readFileSync(path.join(root, "priv/static/js/version.js"), "utf8");
const NAME = versionText.match(/NAME = "([^"]+)"/)[1];
const VERSION = versionText.match(/VERSION = "([^"]+)"/)[1];
const config = JSON.parse(readFileSync(path.join(here, "app.config.json"), "utf8"));
const BUILD = Number(process.env.BUILD_NUMBER || 1);
// The color of the background of the icon: the color of the shape "bg" of icon.svg.
const ICON_COLOR = readFileSync(path.join(root, "priv/static/icon.svg"), "utf8").match(/id="bg"[^>]*fill="(#[0-9a-fA-F]{6})"/)[1];

function web() {
  const server = option("--server", config.server);
  const playAfter = Number(option("--play-after", 0));
  const scale = Number(option("--scale", 0));
  const www = path.join(here, "www");
  rmSync(www, { recursive: true, force: true });
  mkdirSync(path.join(www, "js"), { recursive: true });
  mkdirSync(path.join(www, "vendor"), { recursive: true });
  const statics = path.join(root, "priv/static");
  for (const name of ["privacy.html", "icon.svg"]) cpSync(path.join(statics, name), path.join(www, name));
  for (const name of readdirSync(path.join(statics, "js"))) cpSync(path.join(statics, "js", name), path.join(www, "js", name));
  cpSync(path.join(here, "node_modules/phoenix/priv/static/phoenix.mjs"), path.join(www, "vendor/phoenix.mjs"));
  // The app has no manifest and no icons of the web: the phone has the icons of the app.
  const index = readFileSync(path.join(statics, "index.html"), "utf8")
    .split("\n")
    .filter((line) => !/rel="(manifest|icon|apple-touch-icon)"/.test(line))
    .join("\n");
  writeFileSync(path.join(www, "index.html"), index);
  writeFileSync(
    path.join(www, "js/config.js"),
    `// Written by app/prepare.mjs: the address of the game server of this app.\nexport const SERVER = ${JSON.stringify(server)};\n` +
      `// Only for the screenshots of the workflows: the title screen taps "Play" this many seconds after the world is ready.\nexport const PLAY_AFTER = ${playAfter};\n` +
      `// Only for the screenshots of the workflows: the canvas pixels for each page pixel. 0: the page selects it.\nexport const SCALE = ${scale};\n`,
  );
  const capacitor = {
    appId: config.appId,
    appName: NAME,
    webDir: "www",
    server: { androidScheme: "https", cleartext: server.startsWith("http:") },
    // A test build talks to a server with no TLS (http): the page of the app is https.
    android: { allowMixedContent: server.startsWith("http:") },
    plugins: { SystemBars: { insetsHandling: "css", initialViewportFitValueHint: "cover" } },
  };
  writeFileSync(path.join(here, "capacitor.config.json"), JSON.stringify(capacitor, null, 2) + "\n");
  console.log(`web: ${NAME} ${VERSION}, the server ${server}${playAfter ? `, play after ${playAfter} s` : ""}${scale ? `, scale ${scale}` : ""}`);
}

function replace(file, pairs) {
  let text = readFileSync(file, "utf8");
  for (const [from, to] of pairs) {
    if (!from.test(text)) throw new Error(`${file}: no ${from}`);
    text = text.replace(from, to);
  }
  writeFileSync(file, text);
}

// The SHA-256 of each Gradle that the template of Capacitor can ask for: the wrapper
// compares the file that it gets with it.
const GRADLE = {
  "https\\://services.gradle.org/distributions/gradle-8.14.3-all.zip": "ed1a8d686605fd7c23bdf62c7fc7add1c5b23b2bbc3721e661934ef4a4911d7c",
};

function native() {
  const android = path.join(here, "android");
  if (existsSync(android)) {
    const wrapper = path.join(android, "gradle/wrapper/gradle-wrapper.properties");
    const url = readFileSync(wrapper, "utf8").match(/distributionUrl=(.*)/)[1].trim();
    if (!GRADLE[url]) throw new Error(`no SHA-256 for ${url}: add it to GRADLE in prepare.mjs`);
    if (!readFileSync(wrapper, "utf8").includes("distributionSha256Sum")) {
      writeFileSync(wrapper, readFileSync(wrapper, "utf8") + `distributionSha256Sum=${GRADLE[url]}\n`);
    }
    replace(path.join(android, "app/build.gradle"), [
      [/versionCode \d+/, `versionCode ${BUILD}`],
      [/versionName "[^"]*"/, `versionName "${VERSION}"`],
    ]);
    replace(path.join(android, "app/src/main/res/values/ic_launcher_background.xml"), [[/#[0-9A-Fa-f]{6}/, ICON_COLOR]]);
    const variables = readFileSync(path.join(android, "variables.gradle"), "utf8");
    const target = Number(variables.match(/targetSdkVersion = (\d+)/)[1]);
    if (target < 36) throw new Error(`the target API level is ${target}: Google Play asks for 36`);
    console.log(`android: version ${VERSION} (${BUILD}), target API level ${target}`);
  }
  const ios = path.join(here, "ios");
  if (existsSync(ios)) {
    replace(path.join(ios, "App/App.xcodeproj/project.pbxproj"), [
      [/MARKETING_VERSION = [^;]+;/g, `MARKETING_VERSION = ${VERSION};`],
      [/CURRENT_PROJECT_VERSION = [^;]+;/g, `CURRENT_PROJECT_VERSION = ${BUILD};`],
    ]);
    console.log(`ios: version ${VERSION} (${BUILD})`);
  }
}

if (step === "web") web();
else if (step === "native") native();
else {
  console.error("usage: node prepare.mjs web [--server URL] [--play-after SECONDS] | native");
  process.exit(1);
}
