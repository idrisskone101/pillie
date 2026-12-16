// Compares swift-dump output with the prototype engine. Exits 1 on any mismatch.
// Usage: node compare.mjs js32.json js64.json swift.json
//
// Against the shipped engine (float32 joint state), every case, settled or moving, must agree within
// 0.75 pt and 0.02 rad. The engine's own float32-vs-float64 drift is printed first as the yardstick.
// Where that drift alone is past the bound, the engine does not agree with itself, so the case is
// named and judged by the float64 comparison only.
// Against the engine run with float64 state, which is the same arithmetic as Swift's Double, every case
// must agree within 1e-3 pt and 1e-4 rad: that is the logic-parity proof, free of rounding noise.
import fs from 'node:fs';

const [js32, js64, swift] = process.argv.slice(2).map(p => JSON.parse(fs.readFileSync(p, 'utf8')));
const ANGLE_KEYS = new Set(['ang', 'rot', 'psi', 'bend']);
const SCALE_KEYS = new Set(['sx', 'sy', 'sc', 'open', 'rp', 'water', 'wet', 'u1', 'dry', 'tipDry', 'alpha']);
const EXACT_KEYS = new Set(['vis', 't', 'part', 'counts', 'beads', 'drops', 'fx', 'patters', 'touchFrames', 'cutEnd', 'did', 'fell']);
const bounds = {
  settle: { pos: 0.75, ang: 0.02, scale: 0.02 },
  dynamic: { pos: 0.75, ang: 0.02, scale: 0.02 },
  exact: { pos: 1e-3, ang: 1e-4, scale: 1e-4 },
};

function walk(a, b, key, path, visit) {
  if (key === 'counts') { const norm = o => JSON.stringify(Object.entries(o ?? {}).sort()); if (norm(a) !== norm(b)) visit('exact', path, a, b); return; }
  if (EXACT_KEYS.has(key)) { if (JSON.stringify(a) !== JSON.stringify(b)) visit('exact', path, a, b); return; }
  if (Array.isArray(a)) {
    if (!Array.isArray(b) || a.length !== b.length) { visit('exact', path, a?.length, b?.length); return; }
    // a, b, c are (x, y, angle) samples
    if (key === 'a' || key === 'b' || key === 'c') { a.forEach((v, i) => visit(i === 2 ? 'ang' : 'pos', `${path}[${i}]`, v, b[i])); return; }
    a.forEach((v, i) => walk(v, b[i], key, `${path}[${i}]`, visit));
    return;
  }
  if (a && typeof a === 'object') {
    const keys = new Set([...Object.keys(a), ...Object.keys(b ?? {})]);
    for (const k of keys) walk(a[k], b?.[k], k, `${path}.${k}`, visit);
    return;
  }
  if (typeof a === 'number' && typeof b === 'number') {
    visit(ANGLE_KEYS.has(key) ? 'ang' : SCALE_KEYS.has(key) ? 'scale' : 'pos', path, a, b);
    return;
  }
  if (a !== b) visit('exact', path, a, b);
}

function measure(ref, got, boundFor, skip = new Set()) {
  const worst = {}, failures = [], failed = new Set();
  for (const name of Object.keys(ref)) {
    if (skip.has(name)) continue;
    const group = name.startsWith('settle') ? 'settle' : 'dynamic';
    const bound = boundFor(group);
    worst[group] ??= { pos: [0, ''], ang: [0, ''], scale: [0, ''], cases: 0 };
    worst[group].cases++;
    if (!(name in got)) { failures.push(`${name}: missing`); failed.add(name); continue; }
    walk(ref[name], got[name], '', name, (kind, path, a, b) => {
      if (kind === 'exact') { failures.push(`${path}: ${JSON.stringify(a)} vs ${JSON.stringify(b)}`); failed.add(name); return; }
      const err = Math.abs(a - b);
      if (!(err <= bound[kind])) { failures.push(`${path}: ${a} vs ${b} (${kind} error ${err.toExponential(2)} > ${bound[kind]})`); failed.add(name); }
      if (err > worst[group][kind][0] || Number.isNaN(err)) worst[group][kind] = [err, path];
    });
  }
  return { worst, failures, failed };
}

const fmt = w => Object.entries(w).map(([g, v]) =>
  `${g} (${v.cases} cases): position ${v.pos[0].toExponential(2)} pt at ${v.pos[1] || '-'}; angle ${v.ang[0].toExponential(2)} rad at ${v.ang[1] || '-'}; scale ${v.scale[0].toExponential(2)}`).join('\n  ');

const rounding = measure(js32, js64, () => ({ pos: Infinity, ang: Infinity, scale: Infinity }));
const unsteady = measure(js32, js64, g => bounds[g]).failed;
for (const name of rounding.failed) unsteady.delete(name);
// The app's water left the prototype's on purpose after the first phone test: a drop lands on the
// soil and the board as lines it falls through, a splash keeps its drop's water, and every drop is
// counted. `scripts/garden-pour/run.sh` checks the water now.
const departed = new Set(Object.keys(js32).filter(name => name.startsWith('water ')));
const logic = measure(js64, swift, () => bounds.exact, departed);
const shipped = measure(js32, swift, g => bounds[g], new Set([...unsteady, ...departed]));
console.log(`engine float32 vs float64 (yardstick):\n  ${fmt(rounding.worst)}${rounding.failures.length ? `\n  exact-field differences: ${rounding.failures.length}` : ''}`);
console.log(`  not compared, the app's water is its own: ${departed.size} water cases`);
for (const name of unsteady) console.log(`  engine float32 and float64 disagree past the bound, judged by float64 only: ${name}`);
console.log(`swift vs engine float64 (logic parity, bound 1e-3 pt / 1e-4 rad):\n  ${fmt(logic.worst)}`);
console.log(`swift vs engine float32 (bound 0.75 pt / 0.02 rad):\n  ${fmt(shipped.worst)}`);
const failures = [...logic.failures.map(f => `float64: ${f}`), ...shipped.failures.map(f => `float32: ${f}`)];
for (const f of failures.slice(0, 40)) console.log('FAIL ' + f);
const total = Object.keys(js32).length;
if (failures.length) { console.log(`garden-rig parity: FAIL, ${failures.length} mismatches over ${total} cases`); process.exit(1); }
const settled = Object.keys(js32).filter(k => k.startsWith('settle')).length;
console.log(`garden-rig parity: PASS, ${total} cases (${settled} settled, ${total - settled - 1} moving, 1 colour table of ${Object.keys(js32.colors).length})${unsteady.size ? `, ${unsteady.size} judged by float64 only` : ''}`);
