// 地图内走位预设。坐标无关：只发 WASD 键，不依赖屏幕位置或识别。
// 每个 preset 是闭合路线（起点=终点），可 loop；按 speedScale 等比缩放时间。
import { sleep, holdKeys } from './common.mjs';

const BOX_CW = [['d',1200],['s',1200],['a',2400],['w',2400],['d',2400],['s',1200],['a',1200]];
const BOX_CCW = [['a',1200],['s',1200],['d',2400],['w',2400],['a',2400],['s',1200],['d',1200]];
const OCT = [['d',600],['s+d',600],['s',600],['s+a',600],['a',600],['w+a',600],['w',600],['w+d',600]];
const OCT_CCW = Array.from(OCT).reverse().map(([k,ms]) => [k.split('+').reverse().join('+'), ms]);
const DIAMOND = [['w+d',800],['s+d',800],['s+a',800],['w+a',800]];
const LADDER = [['d',1200],['s',600],['a',2400],['s',600],['d',2400],['s',600],['a',2400],['w',600],['d',2400],['w',600],['a',2400],['w',600],['d',1200]];

function normSteps(steps) {
  // 's+d' -> ['s','d']；其余单键 -> ['d']
  return steps.map(([k, ms]) => ({ keys: k.split('+').map(x => x.trim()), ms }));
}

export const WALK_PATTERNS = Object.freeze({
  box_cw: { title: '顺时针大圈', when: '常规默认；沿场地大圈走位', loopMs: 12000, steps: normSteps(BOX_CW) },
  box_ccw: { title: '逆时针大圈', when: '反向绕圈；换方向时用', loopMs: 12000, steps: normSteps(BOX_CCW) },
  oct_cw: { title: '八向近圆（顺时针）', when: '比方形更平滑，600ms 换向', loopMs: 4800, steps: normSteps(OCT) },
  oct_ccw: { title: '八向近圆（逆时针）', when: '八向近圆的逆向', loopMs: 4800, steps: normSteps(OCT_CCW) },
  diamond_cw: { title: '小菱形（右侧）', when: '原地附近小幅绕圈，不跑远', loopMs: 3200, steps: normSteps(DIAMOND) },
  strafe_lr: { title: '左右折返', when: '横向躲一下再回来', loopMs: 1600, steps: normSteps([['d',800],['a',800]]) },
  ladder_sweep: { title: 'Z 字蛇形扫场', when: '最后清场收材料的 18 秒大扫', loopMs: 18000, steps: normSteps(LADDER) },
  hold: { title: '站桩', when: '低难度/安全时什么都不按，省操作', loopMs: 1000, steps: [] }
});

export function validatePattern(name) {
  const p = WALK_PATTERNS[name];
  if (!p) throw new Error('unknown walk pattern: ' + name + '; choose: ' + Object.keys(WALK_PATTERNS).join(', '));
  return p;
}

// 跑预设。opts: {seconds, loops, timeScale, pauseBetweenStepsMs}
// seconds 优先（按总毫秒截断）；否则按 loops 循环（默认 1）。
// timeScale=1 原时长；0.5=每段时长减半（步幅变小）；2=每段变长。
export async function runWalk(win, name, opts = {}) {
  const p = validatePattern(name);
  const { seconds = null, loops = 1, pauseBetweenStepsMs = 0 } = opts;
  const timeScale = opts.timeScale ?? opts.speedScale ?? 1;
  const total = seconds != null ? Math.max(0, Math.round(seconds * 1000)) : Math.max(0, Math.round(p.loopMs * loops * timeScale));
  if (p.steps.length === 0) { await sleep(total); return { name, elapsedMs: total, loops: 0 }; }
  let elapsed = 0, i = 0;
  while (elapsed < total) {
    const step = p.steps[i % p.steps.length];
    let ms = Math.max(10, Math.round(step.ms * timeScale));
    if (elapsed + ms > total) ms = total - elapsed;
    await holdKeys(win, step.keys, ms);
    elapsed += ms;
    if (pauseBetweenStepsMs) { await sleep(pauseBetweenStepsMs); elapsed += pauseBetweenStepsMs; }
    i++;
  }
  return { name, elapsedMs: elapsed, loops: i / p.steps.length };
}

// 常数值的捷径：只跑一圈，不等待整波。
export const walk = runWalk;

// 几何自检用：假设 x 轴向右、y 轴向下，速度 1/ms，返回每条预设的位移和总时长。
export function displacementOf(name) {
  const p = validatePattern(name); let x = 0, y = 0, t = 0;
  for (const s of p.steps) { t += s.ms; for (const k of s.keys) { if (k === 'd') x += s.ms; if (k === 'a') x -= s.ms; if (k === 's') y += s.ms; if (k === 'w') y -= s.ms; } }
  return { x, y, t };
}
