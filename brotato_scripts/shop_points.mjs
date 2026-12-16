// 商店固定点位（窗口截图 1845 x 1114；坐标相对于窗口截图左上角）。
// 已经按第5波商店截图核对：四个商品卡左→右是 1..4；不读 OCR、不做任何识别。
// 商品买完不会重排（原位留空）；刷新后四列重抽，仍需按新画面决定点第几列。
import { sleep } from './common.mjs';

export const SHOP_VIEW = Object.freeze({ width: 1845, height: 1114 });
export const SHOP_POINTS = Object.freeze({
  // [x,y] = 商品价格牌中心（点这里就是购买）
  buy: Object.freeze([[190, 634], [518, 634], [889, 634], [1237, 634]]),
  // [x,y] = 该商品下方「锁定」按钮中心（点一下切换锁/解锁）
  lock: Object.freeze([[188, 713], [542, 713], [886, 713], [1228, 713]]),
  // 顶部刷新按钮（「刷新 - N」）
  refresh: Object.freeze([1250, 128]),
  // 右下「出发（下一波）」按钮
  depart: Object.freeze([1618, 888])
});

function scaled(pt, size) {
  if (!size) return pt;
  const w = Array.isArray(size) ? size[0] : (size.width ?? size.w);
  const h = Array.isArray(size) ? size[1] : (size.height ?? size.h);
  if (!w || !h) return pt;
  return [Math.round(pt[0] * w / SHOP_VIEW.width), Math.round(pt[1] * h / SHOP_VIEW.height)];
}
function slotPoint(arr, slot, size) {
  if (!Number.isInteger(slot) || slot < 1 || slot > 4) throw new Error('slot must be 1..4 (left to right)');
  return scaled(arr[slot - 1], size);
}

export async function buy(win, slot, opts = {}) {
  const { settleMs = 280, size = null } = opts;
  const pt = slotPoint(SHOP_POINTS.buy, slot, size);
  await win.click(pt);
  await sleep(settleMs);
  return pt;
}
export async function buyMany(win, slots, opts = {}) {
  const out = [];
  for (const s of slots) out.push(await buy(win, s, opts));
  return out;
}
export async function refresh(win, opts = {}) {
  const { settleMs = 350, size = null } = opts;
  const pt = scaled(SHOP_POINTS.refresh, size);
  await win.click(pt);
  await sleep(settleMs);
  return pt;
}
// 锁定是切换按钮：同一点再点一次 = 解锁（unlock 是语义别名，点的是同一个点）。
export async function lock(win, slot, opts = {}) {
  const { settleMs = 180, size = null } = opts;
  const pt = slotPoint(SHOP_POINTS.lock, slot, size);
  await win.click(pt);
  await sleep(settleMs);
  return pt;
}
export const unlock = lock;
export async function depart(win, opts = {}) {
  const { settleMs = 300, size = null } = opts;
  const pt = scaled(SHOP_POINTS.depart, size);
  await win.click(pt);
  await sleep(settleMs);
  return pt;
}
export const leaveShop = depart;
export const go = depart;

// 常用连招：买第1个后刷新（常见“碰碰运气”），或买两个后出发。
export async function buyThenRefresh(win, slot = 1, opts = {}) {
  await buy(win, slot, opts); return await refresh(win, opts);
}
export async function buyManyThenDepart(win, slots, opts = {}) {
  await buyMany(win, slots, opts); return await depart(win, opts);
}
