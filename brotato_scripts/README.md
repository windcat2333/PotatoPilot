# 土豆兄弟 · 走位 / 商店固定点位脚本

为了“快速调用、不再每次识别位置”：走位只发 WASD，商店只点固定像素点，全程不 OCR、不读画面。
坐标基准：窗口截图 1845×1114（Brotato 窗口原样大小）；窗口坐标相对窗口截图，窗口在屏幕哪里不影响。

## 快速开始（在 run_code 里）

```js
const B = await import('file:///D:/game/brotato_scripts/index.mjs?v=20261215b'); // 同会话若已 import 过旧版，带版本串避开缓存
const win = await B.findBrotatoWindow(cua);   // 自动找当前 Brotato 窗口；找不到会抛错

await B.walk(win, 'box_cw', { seconds: 20 }); // 地图内走位 20 秒
await B.shop.buy(win, 1);                    // 买左起第 1 个商品
await B.shop.refresh(win);                   // 点顶部刷新
await B.shop.lock(win, 3);                   // 切换第 3 个商品的锁定
await B.shop.depart(win);                    // 点右下「出发」
```

若当前作用域没有 cua，可先初始化桥：
```js
var { connectCua } = await import("file:///D:/DSH/resources/app.asar/dsh/node_modules/@deepseek-ai/dsh-cua/lib/bridge.js");
var cua = connectCua(() => tools.cua);
```
`run_code` 的 timeoutMs 要给够（如 seconds:20 至少 25000ms；秒数大就相应加大）。

## 地图内走位预设（walk_patterns.mjs）

| 预设名 | 名称 | 一圈(ms) | 路线/用途 |
|---|---|---:|---|
| `box_cw` | 顺时针大圈 | 12000 | 默认：右→下→左→上→右→下→左（7 段，回到原点） |
| `box_ccw` | 逆时针大圈 | 12000 | 反向绕圈，换方向时用 |
| `oct_cw` | 八向近圆·顺时针 | 4800 | 8 个方向每 600ms 一换（含斜向同时按两键），更圆滑 |
| `oct_ccw` | 八向近圆·逆时针 | 4800 | 上面反向 |
| `diamond_cw` | 小菱形（右侧） | 3200 | 原地附近小范围绕菱形，不跑远 |
| `strafe_lr` | 左右折返 | 1600 | 右 800ms → 左 800ms，横向闪一下 |
| `ladder_sweep` | Z 字蛇形扫场 | 18000 | 最后十几秒清场 / 收材料的 3 列大扫 |
| `hold` | 站桩 | 1000 | 什么都不按，纯等待（低难度安全时） |

调用：
```js
await B.walk(win, 'box_cw');                    // 默认跑 1 圈（12 秒）
await B.walk(win, 'oct_cw', { seconds: 10 });  // 按总时长截断
await B.walk(win, 'box_cw', { loops: 2 });       // 跑 2 圈
await B.walk(win, 'box_cw', { timeScale: 0.5 }); // 每段时长减半（步幅变小）
```
选项：`seconds` 优先（总毫秒）；否则 `loops` 圈（默认1）。`timeScale` 默认1：<1 每段更短、>1 更长（角色速度属性变高/变低时自己调）。`pauseBetweenStepsMs` 可选。
所有非 hold 预设都是闭合路线（起点=终点），`B.displacementOf(name)` 可看自检位移 `{x:0,y:0,t}`。
只在战斗画面用；别在商店/菜单按方向键。若调用被中断，`await B.releaseAll(win)` 可强制松开 w/a/s/d。

## 商店固定点位（shop_points.mjs）

四张商品卡永远从左到右编号 1..4（购买后原位留着、不重排；刷新后重新从左到右看新货）。

| 动作 | 调用 | 固定点 [x,y] |
|---|---|---|
| 买第1列 | `await B.shop.buy(win,1)` | [190,634] |
| 买第2列 | `await B.shop.buy(win,2)` | [518,634] |
| 买第3列 | `await B.shop.buy(win,3)` | [889,634] |
| 买第4列 | `await B.shop.buy(win,4)` | [1237,634] |
| 锁定第1列（切换） | `await B.shop.lock(win,1)` | [188,713] |
| 锁定第2列（切换） | `await B.shop.lock(win,2)` | [542,713] |
| 锁定第3列（切换） | `await B.shop.lock(win,3)` | [886,713] |
| 锁定第4列（切换） | `await B.shop.lock(win,4)` | [1228,713] |
| 刷新 | `await B.shop.refresh(win)` | [1250,128] |
| 出发（下一波） | `await B.shop.depart(win)` | [1618,888] |

其它便捷函数：`B.shop.buyMany(win,[1,3])`、`B.shop.buyThenRefresh(win,1)`、`B.shop.buyManyThenDepart(win,[1,3])`、`B.shop.unlock(win,i)`（与 lock 同一开关点，点一下切换锁/解锁）；别名 `go`/`leaveShop` 同 depart。
所有函数只负责点击，不读结果：钱不够/售罄时点了不会买成功；上锁状态自己记得（lock 是切换，连点两次等于没锁）。
窗口不是 1845×1114 时，给对应函数传 `{size:{width:W,height:H}}` 自动等比缩放点位；默认按基准窗口。

## 文件清单
- `index.mjs` — 总入口：export 走位 + `shop` 命名空间 + `findBrotatoWindow`。
- `walk_patterns.mjs` — 8 个走位预设、`runWalk`/`walk`、`displacementOf`。
- `shop_points.mjs` — `SHOP_POINTS`、`buy`/`buyMany`/`refresh`/`lock`/`unlock`/`depart`。
- `common.mjs` — `sleep`、`holdKeys`、`releaseAll`。
- `selftest.mjs` — 离线 mock 自检：7 个移动预设闭合且 loopMs 对得上、10 个固定点位逐个断言；通过。

注：这些点已按已保存的第5波商店截图核对，部分是此前实际点成功过的点；但写脚本时游戏已关闭（cua.findApps 显示 isRunning:false），没能在游戏窗口里现场按一遍。重新开窗后建议先拿一个便宜商品/刷新/锁一次验证。