// How springy touched plants are, before and after a change to engine.js, at 60 Hz, full growth, dryness 0.
// Touch: a finger sweeps through the upper plant for 0.4 s and lifts; 4 s are recorded. For the most-moved stem tip, leaf tip,
// hanging fruit (rad) and petal, from the frame the finger lets go of it:
//   peak: largest offset from rest at any time, finger included. at release: offset from rest when let go. over: swing back past rest, as a share of peak.
//   swings: swings past rest above 5% of peak. settle: seconds from release until it stays under 5% of peak.
// Wind: half the tip's peak-to-peak sway over 1..10 s. Water: peak tip offset while 60 drops fall on it.
// Usage: node bounce.mjs [git-ref, default HEAD] [engine.js, default the working copy]
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { engines, frame, fresh } from './sandbox.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const parts = path.join(here, '../../Pillie/Resources/GardenParts.bin');
const ref = process.argv[2] ?? 'HEAD';
const before = execFileSync('git', ['-C', here, 'show', `${ref}:./engine.js`], { encoding: 'utf8', maxBuffer: 1 << 26 });
const after = fs.readFileSync(process.argv[3] ?? path.join(here, 'engine.js'), 'utf8');
const KINDS = ['daisy', 'tulip', 'sunflower', 'bluebell', 'tomato', 'strawberry', 'basil', 'lettuce', 'lavender'];
const DT = 1 / 60, PLANK = 60, SWEEP = 24;

const tips = pl => pl.chains.map(c => c.vis ? [c.px[c.n], c.py[c.n]] : null);
const tracks = pl => {
  const t = tips(pl), c0 = pl.chains[0];
  return {
    stem: [{ at: t[0], by: [c0, ...pl.heads.filter(h => h.chain === c0)] }],
    leaf: t.slice(1).map((at, i) => ({ at, by: [pl.chains[i + 1]] })),
    fruit: pl.fruits.map(f => ({ at: f.vis ? [f.psi, 0] : null, by: [f, f.branch] })),
    petal: pl.heads.flatMap(h => h.vis ? h.petals.map(p => ({ at: [p.o, 0], by: [h] })) : []),
  };
};

function record(E, pl, frames, perFrame, afterFrame) {
  const rest = tracks(pl), series = Object.fromEntries(Object.keys(rest).map(k => [k, rest[k].map(() => ({ v: [], held: [] }))]));
  let clock = 0;
  for (let f = 0; f < frames; f++) {
    clock += DT; const between = perFrame(f, clock);
    frame(E, pl, DT, clock, between); afterFrame?.(clock); E.pose(pl);
    const now = tracks(pl), touching = E.__ptr()?.touching;
    for (const k in rest) rest[k].forEach((r, i) => {
      const a = r.at, b = now[k][i].at;
      series[k][i].v.push(a && b ? [b[0] - a[0], b[1] - a[1]] : [0, 0]);
      series[k][i].held.push(!!touching && r.by.some(o => touching.has(o)));
    });
  }
  return series;
}

function bounce({ v, held }, lift) {
  const mag = v.map(p => Math.hypot(...p)), peak = Math.max(...mag), release = Math.max(lift, held.lastIndexOf(true) + 1) - 1;
  const out = mag[release]; if (out < 1e-6) return null;
  const ux = v[release][0] / out, uy = v[release][1] / out, lobes = [0];
  for (let i = release; i < v.length; i++) {
    const along = v[i][0] * ux + v[i][1] * uy;
    if (Math.sign(along) === (lobes.length % 2 ? -1 : 1)) lobes.push(0);
    lobes[lobes.length - 1] = Math.max(lobes.at(-1), Math.abs(along));
  }
  const free = lobes[0];
  let last = release - 1; for (let i = release; i < mag.length; i++) if (mag[i] > .05 * peak) last = i;
  return { peak, free, over: (lobes[1] ?? 0) / peak, swings: lobes.slice(1).filter(l => l > .05 * peak).length, settle: (last + 1 - release) * DT };
}
const pick = (list, small) => list.map(s => s && bounce(s, SWEEP)).filter(b => b && b.free > small).sort((a, b) => b.free - a.free)[0];

function measure(text) {
  const { engine } = engines(text, parts), still = engine(true), windy = engine(false), out = {};
  for (const kind of KINDS) {
    const row = out[kind] = {};
    {
      const pl = fresh(still, kind, 4, 0, PLANK - 3);
      const top = Math.min(...tips(pl).filter(Boolean).map(t => t[1]), ...pl.heads.filter(h => h.vis).map(h => h.y));
      const y = .7 * top;
      vm.runInContext(`potW = 1e6; ptr = { x: -70, y: ${y}, vx: 0, vy: 0, touching: new Set() };`, still);
      const series = record(still, pl, SWEEP + 240, f => {
        if (f === SWEEP) vm.runInContext('ptr = null;', still);
        if (f >= SWEEP) return undefined;
        const ptr = still.__ptr(), x = -70 + 140 * f / (SWEEP - 1);
        ptr.vx = f ? (x - ptr.x) / DT : 0; ptr.x = x;
        return still.fingerPush;
      });
      for (const k in series) { const b = pick(series[k], k === 'stem' || k === 'leaf' ? 2 : .05); if (b) row[k] = b; }
    }
    {
      const pl = fresh(windy, kind, 4, 0, PLANK - 3), series = record(windy, pl, 600, () => undefined);
      const sway = s => { const xs = s.slice(60).map(v => v[0]); return (Math.max(...xs) - Math.min(...xs)) / 2; };
      row.wind = { stem: sway(series.stem[0].v), leaf: series.leaf.length ? Math.max(...series.leaf.map(s => sway(s.v))) : 0 };
    }
    {
      const pl = fresh(still, kind, 4, 0, PLANK - 3); pl.cool = Infinity;
      vm.runInContext(`patterT = 0; potW = 130; plankTop = ${PLANK}; seedN = 12345;`, still);
      const series = record(still, pl, 150, f => { if (f < 60) still.__drops().push({ x: -70 + 140 * f / 59, y: -260, vx: 6, vy: 90, r: 2.4, life: 2 }); }, clock => still.stepDrops(DT, clock));
      const peak = s => Math.max(...s.v.map(v => Math.hypot(...v)));
      row.water = { stem: peak(series.stem[0]), leaf: series.leaf.length ? Math.max(...series.leaf.map(peak)) : 0 };
    }
  }
  return out;
}

const a = measure(before), b = measure(after);
const n = (v, d = 2) => v === undefined ? '-' : v.toFixed(d);
const pair = (x, y, d) => `${n(x, d)}>${n(y, d)}`.padEnd(13);
console.log(`before = ${ref}:engine.js, after = ${process.argv[3] ?? 'working copy'}; each cell is before>after`);
console.log('plant       part    peak          at release    over          swings        settle s');
for (const kind of KINDS) for (const part of ['stem', 'leaf', 'fruit', 'petal']) {
  const x = a[kind][part], y = b[kind][part], d = part === 'stem' || part === 'leaf' ? 1 : 3; if (!x && !y) continue;
  console.log(`${kind.padEnd(12)}${part.padEnd(8)}${pair(x?.peak, y?.peak, d)} ${pair(x?.free, y?.free, d)} ${pair(x?.over, y?.over)} ${pair(x?.swings, y?.swings, 0)} ${pair(x?.settle, y?.settle)}`);
}
console.log('\nplant       wind stem     wind leaf     water stem    water leaf');
for (const kind of KINDS) {
  const x = a[kind], y = b[kind];
  console.log(`${kind.padEnd(12)}${pair(x.wind.stem, y.wind.stem, 1)} ${pair(x.wind.leaf, y.wind.leaf, 1)} ${pair(x.water.stem, y.water.stem, 1)} ${pair(x.water.leaf, y.water.leaf, 1)}`);
}
