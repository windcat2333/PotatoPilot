// 土豆兄弟 快速脚本入口。直接动态 import 本文件即可复用。
// 例：const B = await import('file:///D:/game/brotato_scripts/index.mjs');
//     const win = await B.findBrotatoWindow(cua);
//     await B.walk(win, 'box_cw', {seconds: 20});
//     await B.shop.buy(win, 1);
export * from './common.mjs';
export * from './walk_patterns.mjs?v=20261215b';
export * as shop from './shop_points.mjs?v=20261215b';

// 自动找 Brotato 窗口（不点击、不激活）。cua 是 connectCua 的桥对象。
export async function findBrotatoWindow(cua) {
  const st = await cua.getState();
  let cand = (st.apps || []).find(a => /brotato|土豆兄弟/i.test(String(a.displayName || '') + ' ' + String(a.id || '')));
  if (!cand) {
    const list = await cua.findApps('Brotato');
    cand = (list || []).find(x => x && x.isRunning);
  }
  if (!cand) throw new Error('Brotato window not found; 先确认游戏窗口已打开');
  const app = await cua.getApp(cand.id);
  const wins = await app.getWindows();
  const w = (wins || []).find(x => /brotato|土豆兄弟/i.test(x.title || '')) || wins[0];
  if (!w) throw new Error('Brotato window list empty');
  return await app.getWindow(w.windowId);
}
