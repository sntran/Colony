// The connection to the server: one Phoenix channel.
//
// The server sends binary messages. lib/colony/protocol.ex tells the format.

import { Socket } from "/vendor/phoenix.mjs";
import { PROTOCOL } from "./version.js";
import { SERVER } from "./config.js";

export class Net {
  // handlers: snapshot(buffer), tick(buffer), you(message), records(list), record(record),
  // connection(open), refused(reason). `reason` is "update", "full" or "limit".
  // `look` is true for a client that only looks: it gets no body. `secret` is the secret
  // number of this page, or null. The join has no name: the server gives the name.
  constructor(look, handlers, secret = null) {
    this.handlers = handlers;
    this.secret = secret;
    this.bytes = 0;
    this.delay = 0;
    this.ready = false;
    this.channel = null;

    const base = SERVER ? `${SERVER.replace(/^http/, "ws").replace(/\/$/, "")}/socket` : "/socket";
    // After a lost connection, the socket and the channel try again each second.
    this.socket = new Socket(base, { reconnectAfterMs: () => 1000, rejoinAfterMs: () => 1000 });
    this.socket.onOpen(() => handlers.connection(true));
    this.socket.onError(() => handlers.connection(false));
    this.socket.onClose(() => {
      this.ready = false;
      handlers.connection(false);
    });
    this.socket.connect();
    this.join(look);
  }

  // Joins the world: to look (the title screen, the story), or to play.
  join(look) {
    if (this.channel) this.channel.leave();
    this.look = look;
    this.ready = false;
    const params = { version: PROTOCOL, ...(look ? { look: true } : this.secret ? { secret: this.secret } : {}) };
    const channel = this.socket.channel("world", params);
    this.channel = channel;
    const handlers = this.handlers;
    // Each message has about 13 bytes more than its data: the headers of the channel and of
    // the WebSocket frame. The count of bytes includes them.
    channel.on("s", (buffer) => {
      this.bytes += buffer.byteLength + 13;
      this.ready = true;
      handlers.snapshot(buffer);
    });
    channel.on("t", (buffer) => {
      this.bytes += buffer.byteLength + 13;
      handlers.tick(buffer);
    });
    channel.on("you", (message) => handlers.you(message));
    channel.on("records", (message) => handlers.records(message.records));
    channel.on("record", (record) => handlers.record(record));
    channel.onError(() => {
      this.ready = false;
    });
    channel.join().receive("error", (reply) => {
      // A refusal of the server: the channel does not try again.
      const reason = reply && reply.reason;
      if (reason === "update" || reason === "full" || reason === "limit") {
        channel.leave();
        if (this.channel === channel) this.channel = null;
        handlers.refused(reason);
      }
    });
  }

  // Leaves the world as a viewer, and joins it to play.
  play() {
    this.join(false);
  }

  // Asks the server to forget the person of the secret number. The reply is {} or null.
  forget() {
    return this.ask("forget", { secret: this.secret });
  }

  // Sends the position of the body. `move` is an ArrayBuffer of 7 bytes.
  move(buffer) {
    if (this.ready) this.channel.push("m", buffer);
  }

  // Sends a question and returns a promise of the reply, or of null.
  ask(event, payload) {
    return new Promise((resolve) => {
      if (!this.ready) return resolve(null);
      this.channel
        .push(event, payload, 3000)
        .receive("ok", (reply) => resolve(reply || {}))
        .receive("error", () => resolve(null))
        .receive("timeout", () => resolve(null));
    });
  }

  // Asks for a lock. The reply is the new body of the player, or null if the lock is not
  // possible: { x, z, worker } for the body of a worker, { wait } with no free worker.
  lock(cell, at) {
    return this.ask("lock", { cell, at });
  }

  // Asks for the data of a locked body: { name, helper, time, crossings }, or null.
  body(cell) {
    return this.ask("body", { cell });
  }

  // Asks the server for a new random name. The reply is { name, wait }, or null. `wait` is
  // the time in seconds until the server gives a new name again.
  rename() {
    return this.ask("name", {});
  }

  // The numbers of this person: { name, bodies, food, walks }, or null.
  me() {
    return this.ask("me", {});
  }

  // The players with their bodies and their food, for the story.
  story() {
    return this.ask("story", {});
  }

  // Measures the time of a message to the server and back.
  ping() {
    if (!this.ready) return;
    const start = performance.now();
    this.channel.push("ping", {}, 5000).receive("ok", () => {
      this.delay = performance.now() - start;
    });
  }

  // The bytes from the server after the last call of this function.
  takeBytes() {
    const bytes = this.bytes;
    this.bytes = 0;
    return bytes;
  }
}
