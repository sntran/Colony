// The parts of the page around the game: the title screen, the screens of the connection,
// "About" and "Privacy", the settings, and the native parts of the app (vibration, share,
// network, a screen that stays on). The words come from words.js.
//
// In the app, Capacitor gives the native plugins. On the web, the page uses the API of the
// browser where it has one, and does nothing where it has none.

import { words } from "./words.js";
import { NAME } from "./version.js";

const W = words();
const $ = (id) => document.getElementById(id);

// The local storage can be missing or full: then the settings stay for this page only.
function load(key, fallback) {
  try {
    const value = localStorage.getItem(key);
    return value === null ? fallback : value;
  } catch (_) {
    return fallback;
  }
}

function save(key, value) {
  try {
    if (value === null) localStorage.removeItem(key);
    else localStorage.setItem(key, value);
  } catch (_) {
    // No local storage.
  }
}

// A native plugin of the app, or null on the web.
export function plugin(name) {
  const cap = window.Capacitor;
  if (!cap || !cap.isNativePlatform || !cap.isNativePlatform()) return null;
  if (cap.Plugins && cap.Plugins[name]) return cap.Plugins[name];
  return cap.registerPlugin ? cap.registerPlugin(name) : null;
}

export const inApp = () => plugin("App") !== null || Boolean(window.Capacitor && window.Capacitor.isNativePlatform && window.Capacitor.isNativePlatform());

export class Shell {
  // actions: { play(), forget() -> Promise<bool>, sound(on), soundOn() }
  constructor(actions) {
    this.actions = actions;
    this.vibrationOn = load("colony.vibration", "1") === "1";
    this.state = "ok";
    this.reason = null;
    this.wakeLock = null;
    this.fill();
    this.watchNetwork();
  }

  // The words of the page, and the buttons.
  fill() {
    document.title = NAME;
    $("titleName").textContent = W.title;
    $("titleGoal").textContent = W.goal;
    $("connecting").textContent = W.connecting;
    $("screenTry").textContent = W.tryAgain;
    $("tPrivacy").textContent = W.privacy;
    $("tAbout").textContent = W.about;
    $("aboutName").textContent = NAME;
    $("aboutVersion").textContent = W.version;
    $("aboutCredits").textContent = W.credits;
    $("aboutPrivacy").textContent = W.privacy;
    $("aboutForget").textContent = W.forgetMe;
    $("forgetText").textContent = W.forgetText;
    $("forgetSure").textContent = W.forgetSure;
    $("aboutClose").textContent = W.close;
    $("privacyClose").textContent = W.close;
    this.showSettings();

    $("play").addEventListener("click", () => this.actions.play());
    $("tSound").addEventListener("click", () => {
      this.actions.sound(!this.actions.soundOn());
      this.showSettings();
    });
    $("tVibration").addEventListener("click", () => {
      this.vibrationOn = !this.vibrationOn;
      save("colony.vibration", this.vibrationOn ? "1" : "0");
      this.showSettings();
      this.vibrate("lock");
    });
    $("tPrivacy").addEventListener("click", () => this.open("privacyBox"));
    $("tAbout").addEventListener("click", () => this.open("aboutBox"));
    $("aboutPrivacy").addEventListener("click", () => this.open("privacyBox"));
    $("aboutClose").addEventListener("click", () => this.open(null));
    $("privacyClose").addEventListener("click", () => this.open(this.from || null));
    $("aboutForget").addEventListener("click", () => {
      $("forgetText").hidden = false;
      $("forgetSure").hidden = false;
    });
    $("forgetSure").addEventListener("click", async () => {
      $("forgetSure").disabled = true;
      const done = await this.actions.forget();
      $("forgetText").textContent = done ? W.forgotten : W.noAnswer;
      $("forgetSure").hidden = true;
      if (done) setTimeout(() => location.reload(), 1500);
      else $("forgetSure").disabled = false;
    });
    $("screenTry").addEventListener("click", () => location.reload());
  }

  showSettings() {
    $("tSound").textContent = `${W.sound}: ${this.actions.soundOn() ? W.on : W.off}`;
    $("tVibration").textContent = `${W.vibration}: ${this.vibrationOn ? W.on : W.off}`;
  }

  // Opens a box ("aboutBox" or "privacyBox") over the title screen, or closes them.
  open(id) {
    this.from = id === "privacyBox" && !$("aboutBox").hidden ? "aboutBox" : null;
    for (const box of ["aboutBox", "privacyBox"]) $(box).hidden = box !== id;
    if (id === "privacyBox") {
      const frame = $("privacyFrame");
      if (!frame.src) frame.src = "privacy.html";
    }
    if (id !== "aboutBox") {
      $("forgetText").hidden = true;
      $("forgetSure").hidden = true;
    }
  }

  // The title screen. `name` is the name of the person who comes back, or "".
  showTitle(name) {
    document.body.classList.add("title");
    $("title").hidden = false;
    $("play").textContent = name ? `${W.playAs} ${name}` : W.play;
  }

  hideTitle() {
    document.body.classList.remove("title");
    $("title").hidden = true;
    this.open(null);
  }

  // The state of the connection: "ok", "connecting" (the world is dim, a small sign shows),
  // "noAnswer", "noNetwork" or a refusal of the server: "update", "full" or "limit".
  setConnection(state) {
    if (this.reason) state = this.reason;
    if (state === this.state) return;
    this.state = state;
    document.body.classList.toggle("offline", state !== "ok");
    $("connecting").hidden = state !== "connecting";
    const text = { noAnswer: W.noAnswer, noNetwork: W.noNetwork, update: W.update, full: W.full, limit: W.limit }[state];
    $("screen").hidden = !text;
    document.body.classList.toggle("screen", Boolean(text));
    if (text) $("screenText").textContent = text;
    // An app with an old protocol cannot play: "Try again" does not help there.
    $("screenTry").hidden = state === "update";
  }

  // The server refused the join: "update", "full" or "limit".
  refused(reason) {
    this.reason = reason;
    this.setConnection(reason);
  }

  // A short vibration: at each lock and at each crossing.
  vibrate(kind) {
    if (!this.vibrationOn) return;
    const haptics = plugin("Haptics");
    if (haptics) {
      haptics.impact({ style: kind === "crossing" ? "HEAVY" : "MEDIUM" }).catch(() => {});
    } else if (navigator.vibrate) {
      navigator.vibrate(kind === "crossing" ? [40, 60, 40] : 25);
    }
  }

  // The screen stays on while the person plays.
  async keepAwake(on) {
    const keep = plugin("KeepAwake");
    if (keep) {
      (on ? keep.keepAwake() : keep.allowSleep()).catch(() => {});
      return;
    }
    try {
      if (on && !this.wakeLock && navigator.wakeLock) this.wakeLock = await navigator.wakeLock.request("screen");
      if (!on && this.wakeLock) {
        await this.wakeLock.release();
        this.wakeLock = null;
      }
    } catch (_) {
      this.wakeLock = null;
    }
  }

  // Shares a picture: the share sheet of the phone in the app, the share of the browser if
  // it has one, else a download. `blob` is a JPEG file.
  async share(blob, fileName) {
    const files = plugin("Filesystem");
    const sheet = plugin("Share");
    if (files && sheet) {
      const data = await new Promise((resolve) => {
        const reader = new FileReader();
        reader.onload = () => resolve(String(reader.result).split(",")[1]);
        reader.readAsDataURL(blob);
      });
      const written = await files.writeFile({ path: fileName, data, directory: "CACHE" });
      await sheet.share({ title: NAME, files: [written.uri] }).catch(() => {});
      return;
    }
    const file = new File([blob], fileName, { type: blob.type });
    if (navigator.canShare && navigator.canShare({ files: [file] })) {
      await navigator.share({ files: [file], title: NAME }).catch(() => {});
      return;
    }
    const link = document.createElement("a");
    link.href = URL.createObjectURL(blob);
    link.download = fileName;
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 5000);
  }

  // The network of the phone, from the Network plugin of the app or from the browser.
  // It is only a hint: an emulator can say "no network" while the socket is open. The page
  // shows "No network" only while no message comes (watchConnection in main.js). When the
  // network comes back, the socket connects again by itself.
  watchNetwork() {
    this.offline = false;
    const network = plugin("Network");
    const set = (connected) => {
      this.offline = !connected;
    };
    if (network) {
      network.getStatus().then((status) => set(status.connected)).catch(() => {});
      network.addListener("networkStatusChange", (status) => set(status.connected));
    } else {
      set(navigator.onLine !== false);
      window.addEventListener("offline", () => set(false));
      window.addEventListener("online", () => set(true));
    }
  }
}

// The name that the server gave to this person, kept for the title screen: "Play as" and
// the name. The server makes the names: this is only for the title.
export function lastName() {
  return load("colony.lastName", "");
}

export function keepName(name) {
  if (name) save("colony.lastName", name);
}

// "Forget me": the page forgets the secret number and the name. The next load is a new person.
export function forgetLocal() {
  save("colony.secret", null);
  save("colony.lastName", null);
}
