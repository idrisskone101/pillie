// Runs the prototype engine headlessly and prints the numbers swift-dump prints, for compare.mjs.
// Usage: [FLOAT64=1] node js-reference.mjs [engine.js] [parts.json] > js.json
import fs from 'node:fs';
import vm from 'node:vm';
import path from 'node:path';
import { engines, frame, fresh as freshPlant } from './sandbox.mjs';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const enginePath = process.argv[2] ?? path.join(here, 'engine.js');
const partsPath = process.argv[3] ?? path.join(here, '../../Pillie/Resources/GardenParts.bin');
const spec = JSON.parse(fs.readFileSync(path.join(here, 'cases.json'), 'utf8'));

const { PARTS, engine } = engines(fs.readFileSync(enginePath, 'utf8'), partsPath, process.env.FLOAT64 === '1');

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
const fresh = (E, kind, g, d) => freshPlant(E, kind, g, d, spec.cut.floor - 3);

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
