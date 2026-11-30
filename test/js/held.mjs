// A body that pushes at the mark of the guide gets to it: plan 0006, automatic tests 1 to 3.
//
//     node test/js/held.mjs
//
// Each case is a small world that the test makes by hand: a grid, a river, the locked
// bodies, the open cell and the body of the player. The stick pushes in a straight line at
// the mark of the guide, as the script of the new player does. For each place of the body
// the test prints the seconds until the cell of the body touches the open cell (null after
// 10 seconds), and the number of times that the body was held and went along the way.

import { World } from "../../priv/static/js/state.js";
import { Grid } from "../../priv/static/js/hex.js";
import { Guide } from "../../priv/static/js/guide.js";
import { Player } from "../../priv/static/js/player.js";

const WIDTH = 16;
const ROWS = 30;
const RIVER = 8;
const cellOf = ([row, col]) => row * WIDTH + col;

// A world with one river 10 rows wide from row 8, the locked cells and the open cell
// ([row, col]).
function makeWorld(locked, open) {
  const world = new World();
  const widths = Uint8Array.from({ length: WIDTH }, () => 10);
  world.setGrid(new Grid(WIDTH, ROWS, [{ start: RIVER, widths }]));
  for (const at of locked) world.locked.set(cellOf(at), world.newLocked(cellOf(at)));
  world.open.set(cellOf(open), 0);
  world.openBest = 0;
  world.spare = 5;
  world.nest = cellOf([2, 7]);
  world.structure = 1;
  world.ready = true;
  world.rate = 10;
  world.me.alive = true;
  return world;
}

// A bridge in column 6 from row 8 to the row `top`.
const bridge = (top) => Array.from({ length: top - 7 }, (_, i) => [8 + i, 6]);

function newPlayer(world) {
  return new Player(world, new Guide(world), { move() {}, lock: () => Promise.resolve(null) });
}

// Pushes the stick at the mark of the guide for 10 seconds at 30 frames each second.
function play(world, x, z) {
  const player = newPlayer(world);
  const grid = world.grid;
  const dt = 1 / 30;
  player.place(x, z);
  player.step(dt, 0, 0);
  if (!player.current || player.current.kind !== "open") return { seconds: null, error: "the guide does not show the open cell" };
  for (let frame = 0; frame < 300; frame++) {
    if (player.target >= 0) return { seconds: Number((frame * dt).toFixed(2)), helds: player.helds };
    const target = player.current;
    // On the screen, right is the -x direction of the world and up is the +z direction.
    const dx = grid.x(target.cell) - world.me.x;
    const dz = grid.z(target.cell) - world.me.z;
    const length = Math.hypot(dx, dz) || 1;
    player.step(dt, -dx / length, dz / length);
  }
  return { seconds: null, helds: player.helds, at: [world.me.x, world.me.z] };
}

// The places on a circle around the center of a cell where a body can stand.
function around(world, cell, radius) {
  const grid = world.grid;
  const places = [];
  for (let i = 0; i < 12; i++) {
    const angle = (i / 12) * 6.28;
    const x = grid.x(cell) + Math.cos(angle) * radius;
    const z = grid.z(cell) + Math.sin(angle) * radius;
    if (world.canStand(x, z)) places.push([x, z]);
  }
  return places;
}

const results = {};

// 1. A body on a locked cell with water on three sides, at the side of a bridge. The mark
// of the guide is across the water.
results.side = [];
for (const [top, side, open] of [
  [14, [9, 7], [15, 6]],
  [13, [11, 7], [13, 7]],
  [12, [10, 5], [13, 5]],
]) {
  const world = makeWorld([...bridge(top), side], open);
  for (const [x, z] of around(world, cellOf(side), 0.42)) results.side.push(play(world, x, z));
}

// 2. A body in a pocket of the bank: the corner between the bank and the first body of a
// bridge. The mark of the guide is across the water, beside the bridge.
results.pocket = [];
for (const [top, pocket, open] of [
  [12, [7, 7], [13, 6]],
  [13, [7, 7], [14, 6]],
  [12, [7, 5], [11, 5]],
]) {
  const world = makeWorld(bridge(top), open);
  for (const [x, z] of around(world, cellOf(pocket), 0.4)) results.pocket.push(play(world, x, z));
}

// 3. The aim of the route is not in a straight line from the body: around() moves the body
// to the center of the next cell, or of its own cell.
{
  const side = [9, 7];
  const world = makeWorld([...bridge(10), side], [11, 6]);
  const grid = world.grid;
  const player = newPlayer(world);
  const cell = cellOf(side);
  // The guide looks from one place of the cell and keeps the route for the cell. The body
  // is then at an other place of the cell.
  player.place(grid.x(cell) - 0.4, grid.z(cell));
  player.step(1 / 30, 0, 0);
  const route = player.current.route;
  player.place(grid.x(cell), grid.z(cell) + 0.4);
  const before = [world.me.x, world.me.z];
  let wet = 0;
  for (let i = 1; i <= 20; i++) {
    if (!world.canStand(before[0] + ((route.aimX - before[0]) * i) / 20, before[1] + ((route.aimZ - before[1]) * i) / 20)) wet++;
  }
  // The push is at the mark of the guide.
  const dx = route.x - before[0];
  const dz = route.z - before[1];
  const length = Math.hypot(dx, dz);
  const moved = player.around(dx / length, dz / length, 0.13);
  const after = [world.me.x, world.me.z];
  const nearer = (px, pz) => Math.hypot(px - after[0], pz - after[1]) < Math.hypot(px - before[0], pz - before[1]) - 0.05;
  const here = grid.cellAt(after[0], after[1]);
  results.aim = {
    wet,
    moved,
    next: nearer(route.nextX, route.nextZ),
    own: nearer(grid.x(cell), grid.z(cell)),
    cell: here === cell || here === grid.cellAt(route.nextX, route.nextZ),
  };
}

console.log(JSON.stringify(results));
