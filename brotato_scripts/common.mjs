// 低层输入工具：只负责按键按下/松开和等待，不做任何图像识别。
export const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

function normalizeKey(k) {
  return typeof k === 'string' ? k.toLowerCase() : String(k);
}

// 同时按下一组方向键，ms 后一定全部松开（异常时也松开）。
export async function holdKeys(win, keys, ms) {
  const arr = (Array.isArray(keys) ? keys : [keys]).map(normalizeKey);
  const down = [];
  try {
    for (const k of arr) {
      await win.sendKeyEvent(k, 'down');
      down.push(k);
    }
    await sleep(ms);
  } finally {
    for (const k of down.reverse()) {
      try { await win.sendKeyEvent(k, 'up'); } catch (_) {}
    }
  }
}

// 保险用：强制松开全部方向键（上一段被取消/超时后调用）。
export async function releaseAll(win) {
  for (const k of ['w', 'a', 's', 'd']) {
    try { await win.sendKeyEvent(k, 'up'); } catch (_) {}
  }
}

export async function tapKey(win, key, afterMs = 120) {
  await win.pressKey(key);
  if (afterMs) await sleep(afterMs);
}
