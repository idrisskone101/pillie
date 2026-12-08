// Runs the prototype engine headlessly and prints the numbers swift-dump prints, for compare.mjs.
// Usage: [FLOAT64=1] node js-reference.mjs [engine.js] [parts.json] > js.json
import fs from 'node:fs';
import vm from 'node:vm';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const enginePath = process.argv[2] ?? '/home/user/garden-proto/rig2/engine.js';
const partsPath = process.argv[3] ?? path.join(here, '../../Pillie/Resources/GardenParts.json');
const spec = JSON.parse(fs.readFileSync(path.join(here, 'cases.json'), 'utf8'));
const source = fs.readFileSync(enginePath, 'utf8').replace('__PARTS__', fs.readFileSync(partsPath, 'utf8'));
// FLOAT64=1 swaps the engine's Float32Array joint state for doubles, to measure how much the float32 rounding alone moves.
const engineSource = process.env.FLOAT64 === '1' ? source.replaceAll('Float32Array', 'Float64Array') : source;

function engine(reduceMotion) {
  const noop = () => {};
  const ctx2d = new Proxy({}, { get: () => noop, set: () => true });
  const el = {
    getContext: () => ctx2d, getBoundingClientRect: () => ({ width: 390, height: 500, left: 0, top: 0 }),
    addEventListener: noop, setPointerCapture: noop, style: {}, textContent: '', value: 0, width: 0, height: 0,
    classList: { add: noop, remove: noop, toggle: noop }, toDataURL: () => '',
  };
  const sandbox = {
    document: { getElementById: () => el, querySelectorAll: () => [], createElement: () => el },
    window: { devicePixelRatio: 1 }, addEventListener: noop, matchMedia: () => ({ matches: reduceMotion }),
    Path2D: class { moveTo() {} bezierCurveTo() {} closePath() {} lineTo() {} }, Image: class {},
    requestAnimationFrame: noop, performance: { now: () => 0 }, navigator: {}, location: { hash: '' },
    setTimeout: () => 0, clearTimeout: noop, console,
  };
  vm.createContext(sandbox);
  vm.runInContext(engineSource, sandbox);
  vm.runInContext(`
    var __events = { patter: 0, tick: 0 };
    haptic = k => { if (k in __events) __events[k]++; };
    toast = () => {};
    var __plants = () => plants, __drops = () => drops, __fx = () => fx, __ptr = () => ptr;
    function __make(kind) { q = 1; seedN = kind === 'daisy' ? 7 : 10; const pl = kind === 'daisy' ? daisy() : tomato(); pl.x = 0; pl.y = 0; pl.silent = true; return pl; }
  `, sandbox);
  return sandbox;
}

const R = v => Math.round(v * 1e5) / 1e5;
function dump(E, pl) {
  E.fk(pl);
  const items = E.pose(pl);
  const counts = {};
  for (const it of items) counts[it.t] = (counts[it.t] ?? 0) + 1;
  const tri = (a, k) => [R(a[k * 3]), R(a[k * 3 + 1]), R(a[k * 3 + 2])];
  return {
    chains: pl.chains.map(c => c.vis ? { vis: true, tip: [R(c.px[c.n]), R(c.py[c.n])], ang: R(c.ang[c.n - 1]), len: R(c.len) } : { vis: false }),
    heads: pl.heads.map(h => h.vis ? { vis: true, x: R(h.x), y: R(h.y), rot: R(h.rot), R: R(h.R), open: R(h.open) } : { vis: false }),
    fruits: pl.fruits.map(f => f.vis ? { vis: true, x: R(f.x), y: R(f.y), r: R(f.r), rp: R(f.rp), psi: R(f.psi) } : { vis: false }),
    counts,
    items: items.map(it => {
      switch (it.t) {
        case 'tube': return { t: 'tube', a: tri(it.s, 0), b: tri(it.s, it.m >> 1), c: tri(it.s, it.m - 1), w0: R(it.w0), w1: R(it.w1) };
        case 'bent': return { t: 'bent', part: it.part, a: tri(it.tab, 0), b: tri(it.tab, 6), c: tri(it.tab, 12), sc: R(it.sc), bend: R(it.bend) };
        case 'cup': return { t: 'cup', x: R(it.x), y: R(it.y), r: R(it.r) };
        default: return { t: 'rigid', part: it.part, x: R(it.x), y: R(it.y), rot: R(it.rot), sx: R(it.sx), sy: R(it.sy) };
      }
    }),
    water: R(pl.water), wet: R(pl.wet),
    beads: pl.chains.map(c => c.beads.length),
  };
}

const out = {};
const still = engine(true);
for (const kind of spec.settle.species) {
  for (const g of spec.settle.growth) for (const d of spec.settle.dryness) {
    const pl = still.__make(kind); still.settle(pl, g, d);
    out[`settle ${kind} g${g} d${d}`] = dump(still, pl);
  }

  { const s = spec.impulse, pl = still.__make(kind); still.settle(pl, s.growth, s.dryness); still.fk(pl);
    const c = pl.chains[0]; still.impulse(c, c.len, s.j[0], s.j[1]);
    for (let i = 0; i < s.steps; i++) still.physics(pl, s.dt, 0, false);
    out[`impulse ${kind}`] = dump(still, pl); }

  { const s = spec.grow, pl = still.__make(kind); still.settle(pl, s.from[0], s.from[1]);
    pl.gT = s.to[0]; pl.dryT = s.to[1]; let clock = 0;
    for (let f = 0; f < s.frames; f++) { clock += s.dt; still.stepPlant(pl, s.dt); for (let i = 0; i < 4; i++) still.physics(pl, s.dt / 4, clock); still.fk(pl); }
    out[`grow ${kind}`] = dump(still, pl); }

  { const s = spec.finger, pl = still.__make(kind); still.settle(pl, s.growth, s.dryness); still.fk(pl); still.pose(pl);
    vm.runInContext(`plants = []; potW = 1e6; ptr = { x: 0, y: 0, vx: 0, vy: 0, touching: new Set() };`, still);
    still.__plants().push(pl); let clock = 0, frames = 0;
    for (let f = 0; f < s.frames; f++) {
      clock += s.dt; const u = f / (s.frames - 1), ptr = still.__ptr();
      const x = s.from[0] + (s.to[0] - s.from[0]) * u, y = s.from[1] + (s.to[1] - s.from[1]) * u;
      ptr.vx = f ? (x - ptr.x) / s.dt : 0; ptr.vy = f ? (y - ptr.y) / s.dt : 0; ptr.x = x; ptr.y = y;
      const before = still.__events.tick;
      still.stepPlant(pl, s.dt); for (let i = 0; i < 4; i++) { still.physics(pl, s.dt / 4, clock); still.fingerPush(); } still.fk(pl); still.pose(pl);
      if (still.__events.tick > before) frames++;
    }
    vm.runInContext(`ptr = null;`, still);
    out[`finger ${kind}`] = { ...dump(still, pl), touchFrames: frames }; }

  { const s = spec.water, pl = still.__make(kind); still.settle(pl, s.growth, s.dryness);
    pl.x = s.soil[0]; pl.y = s.soil[1]; pl.cool = Infinity; still.fk(pl); still.pose(pl);
    vm.runInContext(`plants = []; drops = []; fx = []; patterT = 0; __events.patter = 0;`, still);
    vm.runInContext(`potW = ${s.potWidth}; plankTop = ${s.shelfY}; seedN = ${s.seed};`, still);
    still.__plants().push(pl); let clock = 0;
    for (let f = 0; f < s.frames; f++) {
      clock += s.dt;
      if (f < s.emitFrames) { const u = f / (s.emitFrames - 1);
        still.__drops().push({ x: s.soil[0] + s.spread[0] + (s.spread[1] - s.spread[0]) * u, y: s.soil[1] + s.y, vx: s.velocity[0], vy: s.velocity[1], r: s.radius, life: 2 }); }
      still.stepPlant(pl, s.dt); for (let i = 0; i < 4; i++) still.physics(pl, s.dt / 4, clock); still.fk(pl);
      still.stepDrops(s.dt, clock); still.pose(pl);
    }
    const d = dump(still, pl);
    for (const c of d.chains) if (c.tip) { c.tip[0] = R(c.tip[0] - s.soil[0]); c.tip[1] = R(c.tip[1] - s.soil[1]); }
    out[`water ${kind}`] = { ...d, chains: d.chains, heads: [], fruits: [], items: [], drops: still.__drops().length, fx: still.__fx().length, patters: still.__events.patter }; }
}

{ const fills = new Set(['#8ea83a', '#b9c95c', '#6c8a2a']), parts = JSON.parse(fs.readFileSync(partsPath, 'utf8')), colors = {};
  for (const n in parts) for (const l of parts[n].layers) if (!l.ink) fills.add(l.f);
  for (const hex of [...fills].sort()) for (let d = 0; d <= 3; d += 0.125) for (const r of [null, 0, 0.3, 0.6, 1]) {
    if (r !== null && !['#fc4a27', '#f22412', '#fd6843', '#fdd4c9', '#f5ede9'].includes(hex)) continue;
    colors[`${hex}|${d}|${r}`] = still.col(hex, d, r === null ? undefined : r);
  }
  out.colors = colors; }

const windy = engine(false);
for (const kind of spec.settle.species) {
  const s = spec.wind, pl = windy.__make(kind); windy.settle(pl, s.growth, s.dryness); let clock = 0;
  for (let f = 0; f < s.frames; f++) { clock += s.dt; windy.stepPlant(pl, s.dt); for (let i = 0; i < 4; i++) windy.physics(pl, s.dt / 4, clock); windy.fk(pl); }
  out[`wind ${kind}`] = dump(windy, pl);
}

process.stdout.write(JSON.stringify(out));
