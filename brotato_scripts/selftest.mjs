// 离线自检：不碰真实窗口，用 mock window 验证路线闭合、时长和每个固定点。
import assert from 'node:assert/strict';
import { WALK_PATTERNS, displacementOf, runWalk } from './walk_patterns.mjs?v=20261215b';
import * as shop from './shop_points.mjs?v=20261215b';

for (const [name, p] of Object.entries(WALK_PATTERNS)) {
  if (name === 'hold') continue;
  const d = displacementOf(name);
  assert.equal(d.x, 0, name + ' x'); assert.equal(d.y, 0, name + ' y'); assert.equal(d.t, p.loopMs, name + ' loopMs');
}
let log = [];
const mock = { sendKeyEvent: async (k, dir) => log.push(dir + ':' + k), click: async (pt) => log.push('click ' + JSON.stringify(pt)) };
let r = await runWalk(mock, 'strafe_lr', { loops: 1, timeScale: 0.1 });
assert.equal(r.elapsedMs, 160); assert.deepEqual(log, ['down:d','up:d','down:a','up:a']);
log = []; await runWalk(mock, 'box_cw', { seconds: 0.06, timeScale: 0.001, });
assert.ok(log.length >= 2);
const pts = [];
for (const i of [1,2,3,4]) await shop.buy({click:async p=>pts.push(p)}, i, {settleMs:0});
await shop.refresh({click:async p=>pts.push(p)},{settleMs:0});
for (const i of [1,2,3,4]) await shop.lock({click:async p=>pts.push(p)}, i, {settleMs:0});
await shop.depart({click:async p=>pts.push(p)},{settleMs:0});
assert.deepEqual(pts, [[190,634],[518,634],[889,634],[1237,634],[1250,128],[188,713],[542,713],[886,713],[1228,713],[1618,888]]);
const scaled=[]; await shop.buy({click:async p=>scaled.push(p)}, 2, {settleMs:0,size:{width:922,height:557}}); assert.deepEqual(scaled, [[259,317]]);
console.log('SELFTEST PASS: 7 closed patterns + hold; 10 shop fixed points; scaling ok');
