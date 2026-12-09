// Runs the prototype engine headlessly and prints the numbers swift-dump prints, for compare.mjs.
// Usage: [FLOAT64=1] node js-reference.mjs [engine.js] [parts.json] > js.json
import fs from 'node:fs';
import vm from 'node:vm';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const enginePath = process.argv[2] ?? path.join(here, 'engine.js');
const partsPath = process.argv[3] ?? path.join(here, '../../Pillie/Resources/GardenParts.bin');
const spec = JSON.parse(fs.readFileSync(path.join(here, 'cases.json'), 'utf8'));

// Reads GardenParts.bin (see pack-parts.py for the layout) back into the object the engine was written against.
function readParts(file) {
  const buf = fs.readFileSync(file), parts = {};
  if (buf.toString('latin1', 0, 4) !== 'PGP1') throw new Error('not a garden parts file');
  let at = 8;
  for (let n = buf.readUInt32LE(4); n > 0; n--) {
    const len = buf[at], name = buf.toString('utf8', at + 1, at + 1 + len); at += 1 + len;
    const num = k => buf.readInt16LE(at + k * 2) / 10, part = { L: num(0), box: [num(1), num(2), num(3), num(4)], layers: [] };
    let o = buf.readUInt32LE(at + 10); at += 14;
    for (let layers = buf[o++]; layers > 0; layers--) {
      const layer = { f: '#' + buf.toString('hex', o, o + 3), p: [] }; if (buf[o + 3]) layer.ink = 1;
      let subs = buf.readUInt16LE(o + 4); o += 6;
      for (; subs > 0; subs--) { const count = buf.readUInt16LE(o), sub = []; o += 2; for (let k = 0; k < count; k++, o += 2) sub.push(buf.readInt16LE(o) / 10); layer.p.push(sub); }
      part.layers.push(layer);
    }
    parts[name] = part;
  }
  return parts;
}
const PARTS = readParts(partsPath);
// The prototype drops loose pieces that leave its 390 pt canvas. A rig has no canvas, so both sides use 300 pt either side of the soil.
const source = fs.readFileSync(enginePath, 'utf8').replace('__PARTS__', JSON.stringify(PARTS)).replace('f.x<-80||f.x>W+80', 'Math.abs(f.x)>300');
// FLOAT64=1 swaps the engine's Float32Array joint state for doubles, to measure how much the float32 rounding alone moves.
const engineSource = process.env.FLOAT64 === '1' ? source.replaceAll('Float32Array', 'Float64Array') : source;
if (!source.includes('Math.abs(f.x)>300')) throw new Error('engine.js no longer has the canvas bound this script rewrites');

function engine(reduceMotion) {
  const noop = () => {};
  const ctx2d = new Proxy({}, { get: () => noop, set: () => true });
  const el = {
    getContext: () => ctx2d, getBoundingClientRect: () => ({ width: 390, height: 500, left: 0, top: 0 }),
    addEventListener: noop, setPointerCapture: noop, appendChild: noop, dataset: {}, style: {}, textContent: '', value: 0, width: 0, height: 0,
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
    var __plants = () => plants, __drops = () => drops, __fx = () => fx, __ptr = () => ptr, __frags = () => frags;
    function __make(kind) { q = 1; const pl = make(kind); pl.x = 0; pl.y = 0; pl.silent = true; return pl; }
  `, sandbox);
  return sandbox;
}

const R = v => Math.round(v * 1e5) / 1e5;
// `items` is the display list of the frame just posed; left out, the plant is posed once more with nothing falling.
function dump(E, pl, items) {
  if (!items) { pl.silent = true; E.fk(pl); items = E.pose(pl); }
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
        case 'tube': return { t: 'tube', a: tri(it.s, 0), b: tri(it.s, it.m >> 1), c: tri(it.s, it.m - 1), w0: R(it.w0), w1: R(it.w1), cutEnd: !!it.cutEnd };
        case 'bent': return { t: 'bent', part: it.part, a: tri(it.tab, 0), b: tri(it.tab, 6), c: tri(it.tab, 12), sc: R(it.sc), bend: R(it.bend), u1: R(it.u1), dry: R(it.dry), tipDry: R(it.tipDry) };
        case 'cup': return { t: 'cup', x: R(it.x), y: R(it.y), r: R(it.r) };
        default: return { t: it.t, part: it.part, x: R(it.x), y: R(it.y), rot: R(it.rot), sx: R(it.sx), sy: R(it.sy), dry: R(it.dry) };
      }
    }),
    water: R(pl.water), wet: R(pl.wet),
    beads: pl.chains.map(c => c.beads.length),
    loose: E.__frags().map(f => ({ x: R(f.x), y: R(f.y), rot: R(f.a), alpha: R(f.alpha) })),
  };
}
// One frame of the prototype's loop for one plant, without the canvas.
function frame(E, pl, dt, clock, between) {
  E.stepPlant(pl, dt);
  for (let i = 0; i < 4; i++) { E.physics(pl, dt / 4, clock); between?.(); E.stepFrags(dt / 4); }
  E.fk(pl);
}
function fresh(E, kind, g, d) {
  const pl = E.__make(kind); E.settle(pl, g, d); E.fk(pl); E.pose(pl); pl.silent = false;
  vm.runInContext(`plants = []; frags = []; drops = []; fx = []; ptr = null; plankTop = ${spec.cut.floor - 3};`, E);
  E.__plants().push(pl);
  return pl;
}

const out = {};
const still = engine(true);
for (const kind of spec.species) {
  for (const g of spec.settle.growth) for (const d of spec.settle.dryness) {
    const pl = fresh(still, kind, g, d);
    out[`settle ${kind} g${g} d${d}`] = dump(still, pl);
  }

  { const s = spec.impulse, pl = fresh(still, kind, s.growth, s.dryness);
    const c = pl.chains[0]; still.impulse(c, c.len, s.j[0], s.j[1]);
    for (let f = 0; f < s.steps / 4; f++) frame(still, pl, s.dt * 4, 0);
    out[`impulse ${kind}`] = dump(still, pl); }

  { const s = spec.grow, pl = fresh(still, kind, s.from[0], s.from[1]);
    pl.gT = s.to[0]; pl.dryT = s.to[1]; let clock = 0;
    for (let f = 0; f < s.frames; f++) { clock += s.dt; frame(still, pl, s.dt, clock); still.pose(pl); }
    out[`grow ${kind}`] = dump(still, pl, pl.items); }

  for (const g of spec.idle.growth) for (const d of spec.idle.dryness) {
    const s = spec.idle, pl = fresh(still, kind, g, d); let clock = 0;
    for (let f = 0; f < s.frames; f++) { clock += s.dt; frame(still, pl, s.dt, clock); still.pose(pl); }
    out[`idle ${kind} g${g} d${d}`] = dump(still, pl, pl.items); }

  { const s = spec.drought, pl = fresh(still, kind, s.growth, s.from);
    pl.dryT = s.to; let clock = 0, fell = 0;
    for (let f = 0; f < s.frames; f++) { clock += s.dt; frame(still, pl, s.dt, clock); const before = still.__frags().length; still.pose(pl); fell += still.__frags().length - before; }
    out[`drought ${kind}`] = { ...dump(still, pl, pl.items), fell }; }

  { const s = spec.finger, pl = fresh(still, kind, s.growth, s.dryness);
    vm.runInContext(`potW = 1e6; ptr = { x: 0, y: 0, vx: 0, vy: 0, touching: new Set() };`, still);
    let clock = 0, frames = 0;
    for (let f = 0; f < s.frames; f++) {
      clock += s.dt; const u = f / (s.frames - 1), ptr = still.__ptr();
      const x = s.from[0] + (s.to[0] - s.from[0]) * u, y = s.from[1] + (s.to[1] - s.from[1]) * u;
      ptr.vx = f ? (x - ptr.x) / s.dt : 0; ptr.vy = f ? (y - ptr.y) / s.dt : 0; ptr.x = x; ptr.y = y;
      const before = still.__events.tick;
      frame(still, pl, s.dt, clock, still.fingerPush); still.pose(pl);
      if (still.__events.tick > before) frames++;
    }
    vm.runInContext(`ptr = null;`, still);
    out[`finger ${kind}`] = { ...dump(still, pl, pl.items), touchFrames: frames }; }

  { const s = spec.water, pl = fresh(still, kind, s.growth, s.dryness);
    pl.x = s.soil[0]; pl.y = s.soil[1]; pl.cool = Infinity; still.fk(pl); still.pose(pl);
    vm.runInContext(`patterT = 0; __events.patter = 0; potW = ${s.potWidth}; plankTop = ${s.shelfY}; seedN = ${s.seed};`, still);
    let clock = 0;
    for (let f = 0; f < s.frames; f++) {
      clock += s.dt;
      if (f < s.emitFrames) { const u = f / (s.emitFrames - 1);
        still.__drops().push({ x: s.soil[0] + s.spread[0] + (s.spread[1] - s.spread[0]) * u, y: s.soil[1] + s.y, vx: s.velocity[0], vy: s.velocity[1], r: s.radius, life: 2 }); }
      frame(still, pl, s.dt, clock);
      still.stepDrops(s.dt, clock); still.pose(pl);
    }
    const d = dump(still, pl, pl.items);
    for (const c of d.chains) if (c.tip) { c.tip[0] = R(c.tip[0] - s.soil[0]); c.tip[1] = R(c.tip[1] - s.soil[1]); }
    out[`water ${kind}`] = { ...d, chains: d.chains, heads: [], fruits: [], items: [], drops: still.__drops().length, fx: still.__fx().length, patters: still.__events.patter }; }

  { const s = spec.cut;
    for (const dryness of s.dryness) for (const one of s.cuts[kind] ?? []) {
      const cut = pl => {
        const before = still.__frags().length;
        if (one.leaf !== undefined) still.cutLeaf(pl, pl.items.filter(it => it.t === 'bent')[one.leaf], one.at);
        else { const c = one.fruit !== undefined ? pl.fruits[one.fruit].branch : pl.chains[one.chain]; still.cutChain(pl, c, one.at * c.len); }
        return still.__frags().length > before;
      };
      const name = `${kind} ${one.name} d${dryness}`;
      { const pl = fresh(still, kind, s.growth, dryness), did = cut(pl);
        vm.runInContext(`frags = [];`, still); still.update(pl);
        for (let i = 0; i < 240; i++) still.physics(pl, 1 / 120, 0, true);
        out[`cut ${name}`] = { ...dump(still, pl), did }; }
      { const pl = fresh(still, kind, s.growth, dryness); cut(pl); let clock = 0;
        for (let f = 0; f < s.fallFrames; f++) { clock += s.dt; frame(still, pl, s.dt, clock); still.pose(pl); }
        out[`fall ${name}`] = dump(still, pl, pl.items);
        still.regrow();
        for (let f = 0; f < s.regrowFrames; f++) { clock += s.dt; frame(still, pl, s.dt, clock); still.pose(pl); }
        out[`regrow ${name}`] = dump(still, pl, pl.items); }
    }
  }
}

{ const fills = new Set(['#8ea83a', '#b9c95c', '#6c8a2a', '#e3e9a8', '#d8b968']), colors = {};
  for (const n in PARTS) for (const l of PARTS[n].layers) if (!l.ink) fills.add(l.f);
  const raws = [null, { id: 'tu', lo: [122, 150, 52], hi: [206, 216, 128] }, { id: 'st', lo: [176, 190, 92], hi: [244, 242, 206], mid: [246, 170, 130] }];
  [...fills].sort().forEach((hex, n) => { for (let step = 0; step <= 32; step++) { const d = step * 0.125; for (const raw of raws) for (const r of [null, 0, 0.3, 0.6, 1]) {
    if (raw && (r === null || n % 40 !== 0 || step % 4 !== 0)) continue;
    if (!raw && r !== null && !['#fc4a27', '#f22412', '#fd6843', '#fdd4c9', '#f5ede9'].includes(hex)) continue;
    colors[`${hex}|${d}|${r}|${raw?.id ?? ''}`] = still.col(hex, d, r === null ? undefined : r, raw ?? undefined);
  } } });
  out.colors = colors; }

const windy = engine(false);
for (const kind of spec.species) {
  const s = spec.wind, pl = fresh(windy, kind, s.growth, s.dryness); let clock = 0;
  for (let f = 0; f < s.frames; f++) { clock += s.dt; frame(windy, pl, s.dt, clock); windy.pose(pl); }
  out[`wind ${kind}`] = dump(windy, pl, pl.items);
}

process.stdout.write(JSON.stringify(out));
