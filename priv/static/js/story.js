// The story of the colony: all the locked bodies appear in the order of their times, from
// the nest to the north. At the end, the page shows the world from above with the full
// width of the screen, from the newest land. One finger moves the view to the south and
// back. A thin strip at the right edge shows all the world. A button saves a picture: all
// the world, or for a long world the newest 8 lands with the strip of all the world.

import { ROW_STEP } from "./hex.js";
import { colorOf, cssColor, HELPER_COLOR } from "./names.js";
import { SEASONS, seasonOf } from "./geometry.js";

// The story takes 0.25 seconds for each body: 6 seconds at the least and 40 at the most.
const LEAST_SECONDS = 6;
const MOST_SECONDS = 40;
const SECONDS_EACH_LOCK = 0.25;
// The picture has this many pixels in its length at the most, and this many bytes.
const PICTURE_HIGH = 4096;
const PICTURE_BYTES = 3 * 1024 * 1024;
// A long world: the picture shows the newest lands, this many.
const PICTURE_LANDS = 8;
// The end view: the buttons are this many pixels at the top of the screen.
const VIEW_TOP = 64;
// The camera goes from the play view to the view from above in this many seconds.
const TURN_SECONDS = 2.2;
const NAME_SECONDS = 2.6;

const mix = (a, b, t) => a + (b - a) * t;
const smooth = (t) => t * t * (3 - 2 * t);

export class Story {
  // parts: { world, renderer, sound, net, canvas }.
  constructor(parts) {
    Object.assign(this, parts);
    // "off", "play" (the bodies appear), or "end" (the world from above).
    this.phase = "off";
    this.time = 0;
    this.shown = 0;
    this.locks = [];
    this.names = [];
    this.labels = [];
    this.info = null;
    this.onChange = () => {};
    // How many times the story played to its end. A test reads it.
    this.plays = 0;
    // The end view: the z of the camera, or null before the end.
    this.view = null;
    this.strip = null;
    // The order of the bodies that appeared in the last play. A test reads it.
    this.order = [];
  }

  get running() {
    return this.phase !== "off";
  }

  // All the locks in the order of their times, and the players. The page has the locks:
  // the server sends each one. The server gives the food of each player.
  data() {
    const locks = [...this.world.locked.values()]
      .sort((a, b) => a.n - b.n)
      .map((body) => ({ n: body.n, cell: body.cell, name: body.name, helper: body.helper, river: body.river, row: body.row }));
    return { locks, names: this.names };
  }

  // The players with their bodies, their food and the walks on their bodies. The bodies
  // come from the locks that the page has. The food and the walks come from the server.
  count(info) {
    const players = new Map();
    const key = (name, helper) => `${helper ? 1 : 0}:${name}`;
    for (const body of this.world.locked.values()) {
      const id = key(body.name, body.helper);
      if (!players.has(id)) players.set(id, { name: body.name, helper: body.helper, bodies: 0, food: 0 });
      players.get(id).bodies++;
    }
    for (const entry of info && info.names ? info.names : []) {
      const id = key(entry.name, entry.helper);
      if (!players.has(id)) players.set(id, { name: entry.name, helper: entry.helper, bodies: 0, food: 0 });
      players.get(id).food = entry.food;
      // The walks on the bodies of the player: the server counts them.
      players.get(id).walks = entry.walks || 0;
    }
    return [...players.values()].sort((a, b) => b.bodies - a.bodies || b.food - a.food || (a.name < b.name ? -1 : 1));
  }

  // Starts the story. It works at each time, also before the world is complete.
  async open() {
    if (this.running || !this.world.ready) return;
    this.phase = "play";
    this.time = 0;
    this.shown = 0;
    this.order = [];
    this.labels = [];
    this.view = null;
    this.locks = [...this.world.locked.values()].sort((a, b) => a.n - b.n);
    this.seconds = Math.max(LEAST_SECONDS, Math.min(MOST_SECONDS, this.locks.length * SECONDS_EACH_LOCK));
    this.named = new Set();
    this.world.storyLimit = 0;
    this.world.hideFree = true;
    this.names = this.count(null);
    this.onChange();
    this.info = await this.net.story();
    this.names = this.count(this.info);
    this.onChange();
  }

  // Goes to the end of the story immediately: the world from above.
  skip() {
    if (this.phase !== "play") return;
    this.time = this.seconds + 1;
  }

  close() {
    if (!this.running) return;
    this.phase = "off";
    this.world.storyLimit = Infinity;
    this.world.hideFree = false;
    this.labels = [];
    this.onChange();
  }

  // The time when the body number `index` appears.
  at(index) {
    const count = this.locks.length;
    return 1 + ((this.seconds - 2.5) * index) / Math.max(1, count - 1);
  }

  // Moves the story. `camera` is the camera of the page: the story sets it.
  update(dt, camera) {
    if (!this.running) return;
    const world = this.world;
    const grid = world.grid;
    this.time += dt;

    if (this.phase === "play") {
      while (this.shown < this.locks.length && this.time >= this.at(this.shown)) {
        const body = this.locks[this.shown++];
        // The body goes down into its cell, as at its lock, and its note plays.
        body.start = world.time;
        body.from = null;
        world.storyLimit = body.n;
        this.order.push(body.n);
        this.sound.lock(body.river, body.row, 0.7, "story");
        this.wave(body);
        // The first body of each player shows the name.
        const id = `${body.helper ? 1 : 0}:${body.name}`;
        if (!this.named.has(id)) {
          this.named.add(id);
          this.labels.push({ name: body.name, helper: body.helper, x: body.x, z: body.z, until: this.time + NAME_SECONDS });
        }
      }
      this.labels = this.labels.filter((label) => label.until > this.time);

      // The camera goes from the nest to the north, with the bodies.
      const last = this.shown > 0 ? this.locks[this.shown - 1] : null;
      const next = this.shown < this.locks.length ? this.locks[this.shown] : last;
      const x = next ? next.x : grid.x(world.nest);
      const z = next ? next.z : grid.z(world.nest);
      const follow = 1 - Math.exp(-dt * 1.6);
      if (this.time < 0.05) {
        camera.x = grid.x(world.nest);
        camera.z = grid.z(world.nest);
      }
      camera.x += (x - camera.x) * follow;
      camera.z += (z + 1 - camera.z) * follow;
      const tall = this.canvas.clientWidth < this.canvas.clientHeight ? 1.25 : 1;
      camera.turn = 0.18 * Math.sin(this.time * 0.25);
      camera.height = 12 * tall;
      camera.distance = 9 * tall;
      camera.fov = (52 * Math.PI) / 180;
      camera.far = 140;
      if (this.time >= this.seconds) {
        this.phase = "end";
        this.endTime = this.time;
        this.from = { ...camera };
        world.storyLimit = Infinity;
        world.hideFree = false;
        this.labels = [];
        this.plays++;
        this.onChange();
      }
    } else {
      // The world from above, with the full width of the screen. The north is up.
      if (this.view === null) this.startView();
      const to = this.endCamera();
      const part = smooth(Math.min(1, (this.time - this.endTime) / TURN_SECONDS));
      for (const name of ["x", "z", "turn", "height", "distance", "fov"]) camera[name] = mix(this.from[name], to[name], part);
      camera.far = to.far;
    }
  }

  // A ring on the water where a body appears. The page gives this function.
  wave() {}

  // The world that the story shows: from the south edge to the north end of the newest
  // land, the land of the pile across the river of the next bridge. The rivers after it
  // do not show. Returns { south, north, newest } with the z of the edges.
  known() {
    const world = this.world;
    const grid = world.grid;
    const newest = Math.max(0, Math.min(world.stage, grid.rivers.length));
    const end = newest < grid.rivers.length ? grid.rivers[newest].start : grid.rows;
    return { south: -2.5, north: (end - 1) * ROW_STEP + 1.5, newest };
  }

  // The z of the south edge of land `k`: the north edge of river `k` where it is narrow.
  landSouth(k) {
    if (k <= 0) return -2.5;
    const river = this.world.grid.rivers[k - 1];
    return (river.start + Math.min(...river.widths)) * ROW_STEP - 0.5;
  }

  // The camera from above that shows the full width of the world on the screen. Returns
  // { height, length, fov, far }: `length` is the part of the world along its length on
  // the height of the screen.
  lens() {
    const grid = this.world.grid;
    const width = grid.width + 3;
    const aspect = this.canvas.clientWidth / this.canvas.clientHeight;
    const fov = (26 * Math.PI) / 180;
    const tan = Math.tan(fov / 2);
    const height = width / 2 / (tan * aspect);
    return { height, length: 2 * height * tan, fov, far: height * 1.3 + 50 };
  }

  // The page gives the top of the list of the names, in page pixels.
  listTop() {
    return this.canvas.clientHeight * 0.62;
  }

  // The part of the world that the end view shows above the list: { top, bottom } in z.
  viewArea() {
    const { length } = this.lens();
    const h = this.canvas.clientHeight;
    const bottom = Math.max(VIEW_TOP + 40, this.listTop());
    return { top: this.view + length * (0.5 - VIEW_TOP / h), bottom: this.view + length * (0.5 - bottom / h) };
  }

  // The end view starts at the newest land: its north end is at the top of the view.
  startView() {
    const { north } = this.known();
    const { length } = this.lens();
    this.view = north + 1 - length * (0.5 - VIEW_TOP / this.canvas.clientHeight);
    this.clampView();
  }

  // The view does not go past the ends of the world.
  clampView() {
    const { south, north } = this.known();
    const area = this.viewArea();
    const span = area.top - area.bottom;
    if (span >= north - south + 2) {
      this.view += north + 1 - area.top;
    } else if (area.top > north + 1) {
      this.view -= area.top - (north + 1);
    } else if (area.bottom < south - 1) {
      this.view += south - 1 - area.bottom;
    }
  }

  // One finger moves the view: `dy` page pixels down moves the view to the north.
  pan(dy) {
    if (this.phase !== "end" || this.view === null) return;
    this.view += (dy * this.lens().length) / this.canvas.clientHeight;
    this.clampView();
  }

  // Moves the view: the middle of the view is at `z`.
  moveTo(z) {
    if (this.phase !== "end" || this.view === null) return;
    const area = this.viewArea();
    this.view += z - (area.top + area.bottom) / 2;
    this.clampView();
  }

  // The camera of the end view.
  endCamera() {
    const { height, fov, far } = this.lens();
    return { x: (this.world.grid.width - 0.5) / 2, z: this.view, turn: 0, height, distance: 0.01, fov, far };
  }

  // -------------------------------------------------------------------------
  // The strip of all the world

  // Draws all the known world in a thin strip, the north at the top: the lands in the
  // colors of their seasons, the rivers, the bridges and the nests. `mark` is [top, bottom]
  // in z: the part that the view or the picture shows.
  drawStrip(g, x, y, w, h, mark) {
    const world = this.world;
    const grid = world.grid;
    const { south, north } = this.known();
    const key = `${w}x${h}:${world.locked.size}:${world.stage}:${world.nest}`;
    if (!this.strip || this.strip.key !== key) {
      const image = new ImageData(Math.max(1, Math.round(w)), Math.max(1, Math.round(h)));
      const data = image.data;
      const rgb = (c) => c.map((v) => Math.round(Math.max(0, Math.min(1, v)) * 255));
      const land = SEASONS.map((season) => rgb(season.grass));
      const water = rgb([0.16, 0.38, 0.5]);
      const bridge = rgb([0.98, 0.88, 0.55]);
      for (let py = 0; py < image.height; py++) {
        const z = north - ((py + 0.5) / image.height) * (north - south);
        const row = Math.round(z / ROW_STEP);
        for (let px = 0; px < image.width; px++) {
          const col = Math.min(grid.width - 1, Math.floor(((px + 0.5) / image.width) * grid.width));
          let color;
          if (row < 0 || row >= grid.rows) {
            color = land[0];
          } else {
            const cell = row * grid.width + col;
            if (world.locked.has(cell)) color = bridge;
            else if (grid.kind(cell) !== 0) color = water;
            else color = land[seasonOf(grid.land(cell))];
          }
          const i = (py * image.width + px) * 4;
          data[i] = color[0];
          data[i + 1] = color[1];
          data[i + 2] = color[2];
          data[i + 3] = 255;
        }
      }
      const canvas = document.createElement("canvas");
      canvas.width = image.width;
      canvas.height = image.height;
      canvas.getContext("2d").putImageData(image, 0, 0);
      this.strip = { key, canvas };
    }
    g.save();
    g.fillStyle = "rgba(14, 22, 19, 0.85)";
    g.fillRect(x - 2, y - 2, w + 4, h + 4);
    g.drawImage(this.strip.canvas, x, y, w, h);
    // The nest: a dark dot.
    const toY = (z) => y + ((north - z) / (north - south)) * h;
    g.fillStyle = "#3a2614";
    g.beginPath();
    g.arc(x + w / 2, toY(grid.z(world.nest)), Math.max(1.5, w * 0.18), 0, 6.3);
    g.fill();
    if (mark) {
      const top = Math.max(y, toY(mark[0]));
      const bottom = Math.min(y + h, toY(mark[1]));
      g.strokeStyle = "#fff";
      g.lineWidth = Math.max(1.5, w * 0.12);
      g.strokeRect(x - 1, top, w + 2, Math.max(2, bottom - top));
    }
    g.restore();
  }

  // The z of a point of the strip: `part` is from 0 at the top to 1 at the bottom.
  stripZ(part) {
    const { south, north } = this.known();
    return north - Math.max(0, Math.min(1, part)) * (north - south);
  }

  // What the story does now. A test reads it.
  state() {
    const view = this.phase === "end" && this.view !== null ? this.viewArea() : null;
    return { phase: this.phase, shown: this.shown, total: this.locks.length, seconds: this.seconds, time: this.time, plays: this.plays, view, world: this.known() };
  }

  // -------------------------------------------------------------------------
  // The picture

  // The part of the world in the picture and the number of canvas pixels for each page
  // pixel: { from, to, scale, whole }. The picture has 4,096 pixels in its length at the
  // most. If all the world does not fit with one canvas pixel for each page pixel or more,
  // the picture shows the newest 8 lands.
  picturePlan(bandUnits) {
    const { south, north, newest } = this.known();
    const { length } = this.lens();
    const perUnit = this.canvas.clientHeight / length;
    const band = (bandUnits * this.canvas.clientWidth) / 390;
    const fit = (from) => (PICTURE_HIGH - 8) / ((north - from) * perUnit + band);
    const scale = Math.min(2, fit(south));
    if (scale >= 1) return { from: south, to: north, scale, whole: true };
    const from = Math.max(south, this.landSouth(newest - PICTURE_LANDS + 1));
    return { from, to: north, scale: Math.min(2, fit(from)), whole: false };
  }

  // Makes the picture of the world from above as a JPEG file: a promise of a Blob. The
  // picture has the date, the numbers and the names. `draw(camera, scale)` draws the world
  // on the canvas now, with the camera and the number of canvas pixels for each page pixel.
  async picture(draw) {
    const source = this.canvas;
    const names = this.names;
    // Each name shows fully, with its numbers: one column when a name or its numbers are
    // too long for two columns.
    const measure = document.createElement("canvas").getContext("2d");
    measure.font = `500 13px system-ui, -apple-system, "Segoe UI", Roboto, sans-serif`;
    const fits = (entry) => measure.measureText(entry.name).width <= 108 && measure.measureText(`${entry.bodies}${entry.food}`).width + 36 <= 56;
    const columns = names.every(fits) ? 2 : 1;
    const rows = Math.ceil(names.length / columns);
    const bandUnits = 54 + rows * 24;
    const plan = this.picturePlan(bandUnits);
    const { length, height: lift, fov, far } = this.lens();

    // One picture of the screen for each part of the world, from the north to the south.
    const count = Math.max(1, Math.ceil((plan.to - plan.from) / length));
    const parts = document.createElement("canvas");
    let width = 0;
    let height = 0;
    for (let index = 0; index < count; index++) {
      const camera = { x: (this.world.grid.width - 0.5) / 2, z: plan.to - length * (index + 0.5), turn: 0, height: lift, distance: 0.01, fov, far };
      draw(camera, plan.scale);
      if (index === 0) {
        width = source.width;
        height = Math.round(((plan.to - plan.from) / length) * source.height);
        parts.width = width;
        parts.height = height;
      }
      // The canvas has the picture only in the task that drew it.
      parts.getContext("2d").drawImage(source, 0, index * source.height);
    }
    this.pictureParts = count;
    this.picturePlanUsed = plan;
    const unit = width / 390;
    const font = (size, weight = 600) => `${weight} ${Math.round(size * unit)}px system-ui, -apple-system, "Segoe UI", Roboto, sans-serif`;
    const band = Math.round(bandUnits * unit);
    const out = document.createElement("canvas");
    out.width = width;
    out.height = height + band;
    const g = out.getContext("2d");
    g.fillStyle = "#16201c";
    g.fillRect(0, 0, out.width, out.height);
    g.drawImage(parts, 0, 0);
    // A long world: the strip of all the world at the side, with a mark on the newest lands.
    if (!plan.whole) {
      const w = 16 * unit;
      this.drawStrip(g, width - w - 8 * unit, 52 * unit, w, height - 60 * unit, [plan.to, plan.from]);
    }

    // The name of the game and the date, on the picture.
    const start = new Date((this.info && this.info.start ? this.info.start : this.world.startTime) * 1000);
    g.textBaseline = "middle";
    g.shadowColor = "rgba(0, 0, 0, 0.65)";
    g.shadowBlur = 6 * unit;
    g.fillStyle = "#fff";
    g.font = font(24, 700);
    g.fillText("Colony", 16 * unit, 26 * unit);
    g.font = font(14, 500);
    g.textAlign = "right";
    this.pictureDate = start.toLocaleDateString();
    g.fillText(this.pictureDate, width - 16 * unit, 26 * unit);
    g.textAlign = "left";
    g.shadowBlur = 0;

    // The numbers of the world, then the names with their bodies and their food.
    const top = height + 24 * unit;
    g.font = font(15, 700);
    g.fillStyle = "#fff";
    const crossings = this.info ? this.info.crossings : this.world.stage - 1;
    let x = 16 * unit;
    x = this.sign(g, "river", x, top, unit) + 4 * unit;
    x = this.text(g, `${crossings}`, x, top) + 16 * unit;
    x = this.sign(g, "body", x, top, unit) + 4 * unit;
    x = this.text(g, `${this.world.locked.size}`, x, top) + 16 * unit;
    x = this.sign(g, "food", x, top, unit) + 4 * unit;
    this.text(g, `${this.world.foodNest}`, x, top);

    this.pictureNames = [];
    g.font = font(13, 500);
    names.forEach((entry, index) => {
      const column = index % columns;
      const y = height + (54 + Math.floor(index / columns) * 24) * unit;
      const left = (16 + column * 187) * unit;
      g.fillStyle = cssColor(entry.helper ? HELPER_COLOR : colorOf(entry.name));
      g.beginPath();
      g.arc(left + 5 * unit, y, 5 * unit, 0, 6.3);
      g.fill();
      g.fillStyle = entry.helper ? "#b9c0c4" : "#fff";
      g.fillText(entry.name, left + 15 * unit, y);
      // The numbers are after the longest name of the column.
      let at = left + (columns === 2 ? 127 : 15 + Math.max(...names.map((other) => g.measureText(other.name).width / unit)) + 12) * unit;
      at = this.text(g, `${entry.bodies}`, at, y) + 2 * unit;
      at = this.sign(g, "body", at, y, unit * 0.8) + 8 * unit;
      at = this.text(g, `${entry.food}`, at, y) + 2 * unit;
      this.sign(g, "food", at, y, unit * 0.8);
      this.pictureNames.push(entry.name);
    });
    // A JPEG file of 3 MB or less.
    let blob = null;
    for (const quality of [0.9, 0.8, 0.7, 0.6, 0.5]) {
      blob = await new Promise((resolve) => out.toBlob(resolve, "image/jpeg", quality));
      if (!blob || blob.size <= PICTURE_BYTES) break;
    }
    this.pictureSize = blob ? blob.size : 0;
    this.picturePixels = [out.width, out.height];
    return blob;
  }

  text(g, text, x, y) {
    g.fillText(text, x, y);
    return x + g.measureText(text).width;
  }

  // A small sign in the picture. Returns the x position after it.
  sign(g, name, x, y, unit) {
    const s = 16 * unit;
    g.save();
    g.translate(x, y - s / 2);
    g.scale(s / 24, s / 24);
    if (name === "food") {
      for (const [cx, cy, r, color] of [[8, 15, 5, "#ffbd33"], [16, 15.5, 4.4, "#ffc94d"], [12.5, 8.5, 4.6, "#ffd76a"]]) {
        g.fillStyle = color;
        g.beginPath();
        g.arc(cx, cy, r, 0, 6.3);
        g.fill();
      }
    } else if (name === "body") {
      g.fillStyle = "#fff";
      for (const [cy, rx, ry] of [[5.2, 2.6, 2.4], [11, 2.2, 2.6], [18, 3.6, 4.4]]) {
        g.beginPath();
        g.ellipse(12, cy, rx, ry, 0, 0, 6.3);
        g.fill();
      }
      g.strokeStyle = "#fff";
      g.lineWidth = 1.6;
      g.stroke(new Path2D("M10 9.5 5 7M14 9.5l5-2.5M9.8 11H4.5M14.2 11h5.3M10 12.6 5.5 16M14 12.6l4.5 3.4"));
    } else {
      g.strokeStyle = "#fff";
      g.lineWidth = 2;
      g.lineCap = "round";
      g.stroke(new Path2D("M2 8c3-3 5 3 8 0s5 3 8 0 3 1 4 0M2 15c3-3 5 3 8 0s5 3 8 0 3 1 4 0"));
    }
    g.restore();
    return x + s;
  }

  // Saves the picture: the share function of the phone if the browser has it, or a file.
  // With `share(blob, name)` (the share sheet of the app), that function does it.
  // Returns "share", "file" or "none".
  async save(draw, share = null) {
    const blob = await this.picture(draw);
    if (!blob) return "none";
    this.pictureSize = blob.size;
    const name = `colony-${new Date().toISOString().slice(0, 10)}.jpg`;
    if (share) {
      await share(blob, name);
      return "share";
    }
    const file = typeof File === "function" ? new File([blob], name, { type: "image/jpeg" }) : null;
    if (file && navigator.canShare && navigator.canShare({ files: [file] })) {
      try {
        await navigator.share({ files: [file], title: "Colony" });
        return "share";
      } catch (_) {
        // The person closed the share function, or the browser refused it: save a file.
      }
    }
    const link = document.createElement("a");
    link.href = URL.createObjectURL(blob);
    link.download = name;
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(link.href), 10000);
    return "file";
  }
}
