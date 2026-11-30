// All the words of the page, in one place. The game screen has signs, numbers and names
// only. Words show on the title screen, on the screens of the connection, and in "About".
// The privacy text is in /privacy.html.
//
// To add a language, add an object with the same keys, and select it in `words()`.

import { NAME, VERSION } from "./version.js";

const ENGLISH = {
  title: NAME,
  goal: "Bring the colony across the rivers. Your body is the bridge.",
  play: "Play",
  playAs: "Play as",
  sound: "Sound",
  vibration: "Vibration",
  privacy: "Privacy",
  about: "About",
  close: "Close",
  on: "On",
  off: "Off",
  connecting: "Connecting",
  noAnswer: "The game server does not answer.",
  noNetwork: "No network.",
  update: "Update the app.",
  full: "The world is full. Try again in a few minutes.",
  limit: "Too many joins from this network. Try again in a minute.",
  tryAgain: "Try again",
  version: `Version ${VERSION}`,
  credits: "All the ants, the lands and the sounds come from code. Made with Elixir, Phoenix and WebGL.",
  forgetMe: "Forget me",
  forgetText: "The server gives your bodies a new random name, and forgets this phone. You start again as a new person.",
  forgetSure: "Forget me now",
  forgotten: "Done. You are a new person.",
  share: "Share",
};

// The words in the language of the phone, if the page has them. Now only English.
export function words() {
  return ENGLISH;
}
