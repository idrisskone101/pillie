// Loads the prototype engine headlessly, without a canvas, for js-reference.mjs and bounce.mjs.
import fs from 'node:fs';
import vm from 'node:vm';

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

// float64 swaps the engine's Float32Array joint state for doubles, to measure how much the float32 rounding alone moves.
export function engines(engineText, partsPath, float64 = false) {
  const PARTS = readParts(partsPath);
  // The prototype drops loose pieces that leave its 390 pt canvas. A rig has no canvas, so both sides use 300 pt either side of the soil.
  const source = engineText.replace('__PARTS__', JSON.stringify(PARTS)).replace('f.x<-80||f.x>W+80', 'Math.abs(f.x)>300');
  if (!source.includes('Math.abs(f.x)>300')) throw new Error('engine.js no longer has the canvas bound this script rewrites');
  const engineSource = float64 ? source.replaceAll('Float32Array', 'Float64Array') : source;
  return { PARTS, engine: reduceMotion => engine(engineSource, reduceMotion) };
}

function engine(engineSource, reduceMotion) {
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

// One frame of the prototype's loop for one plant, without the canvas.
export function frame(E, pl, dt, clock, between) {
  E.stepPlant(pl, dt);
  for (let i = 0; i < 4; i++) { E.physics(pl, dt / 4, clock); between?.(); E.stepFrags(dt / 4); }
  E.fk(pl);
}

export function fresh(E, kind, g, d, plankTop) {
  const pl = E.__make(kind); E.settle(pl, g, d); E.fk(pl); E.pose(pl); pl.silent = false;
  vm.runInContext(`plants = []; frags = []; drops = []; fx = []; ptr = null; plankTop = ${plankTop};`, E);
  E.__plants().push(pl);
  return pl;
}
