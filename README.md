# PotatoPilot 2.0 · 土豆兄弟

本地 Mod 面向 Steam 版 Brotato 1.2.0.6，支持单人接管和实验性的 P1 真人、P2 AI 本地双人。战斗、升级、宝箱和购物由游戏内程序处理。配置模型后，商店可在时间预算内请求建议。

2.0.0 已在游戏内完成一次单人实测，见[第 10 波战败复盘](角色档案/全能者/2026-12-16-PotatoPilot-2.0.md)。2.0.1 调整了清场判断、升级和消费，仅做离线验证。模型通信使用模拟回复验证。真实模型请求和本地合作全流程待验证。接手游玩先读 [AGENTS.md](AGENTS.md)。

## 启动和回滚

```powershell
Set-Location D:\game
.\pilot.ps1 status
```

| 命令 | 用途 |
| --- | --- |
| `.\pilot.ps1 play` | 游戏退出且 Steam 已启动时，打包、安装并请求启用接管 |
| `.\pilot.ps1 install` | 打包、安装并核对 ZIP 哈希 |
| `.\pilot.ps1 strategy` | 更新已部署的策略，下一次场景切换或重新启用时加载 |
| `.\pilot.ps1 report` | 按波次汇总最近一次开启接管以来的表现 |
| `.\pilot.ps1 test` | 运行 Godot 测试与 PowerShell 打包测试 |
| `.\pilot.ps1 build` | 生成 `dist/Local-PotatoPilot.zip` |

安装使用现有的 Brotils 工坊订阅目录 `D:\steam\steamapps\workshop\content\1942280\2931388196`，复制独立的 `Local-PotatoPilot.zip`。若还订阅 Botato，可保留订阅，并在当前 Mod Loader 配置中明确禁用 `Pasha-AutoBattler`。两个 Mod 都会接入同一移动路径。安装或启动脚本检测到 Botato 未明确禁用时会中止。

外部策略位于 `D:\steam\steamapps\common\Brotato\mods\pilot.json`，缺失时读取包内策略。回滚先退出游戏，将 [1.0.1 ZIP](dist/Local-PotatoPilot-1.0.1.zip) 复制到上述 Brotils 目录并命名为 `Local-PotatoPilot.zip`，再单独移走外部 `pilot.json`，让旧版读取包内策略。需要撤销部署时只移走本项目的 ZIP 和 `pilot.json`。

离线测试默认使用临时目录中的 Godot 3.6.1。若已清理，可指定路径 `.\pilot.ps1 test -Godot D:\Tools\Godot3.exe`。测试覆盖战斗风险、经济选择、合作槽位、模型回退和打包。运行时脚本还需由游戏内 Mod Loader 验证。

## 调参和构筑

| 配置 | 作用 |
| --- | --- |
| `risk`、`combat.reserve_fraction`、`combat.reserve_decay_seconds` | 调整危险代价和安全血量储备。剩余时间越短，储备越低 |
| `combat.recovery_weight`、`combat.pickup_weight`、`combat.prediction_seconds` | 调整恢复折算、拾取倾向及移动预测窗口 |
| `reserve`、`avoid` | 保留材料数及跳过的游戏内部 ID |
| `combat.heartbeat_seconds` | 默认 `0`，仅保留开波采样与波次汇总。实机诊断可临时设为 `1` |

全能者的构筑由属性路线与羁绊组合而成。程序按现有武器、属性投入和已装备效果推断近战、远程、元素、工程或混合路线，再依据套装标签和实际联动匹配羁绊。构筑 ID 采用 `ranged:gun`、`melee:stick`、`elemental:support` 等形式。路线和羁绊均无足够依据时使用 `adaptive:none`。商店入口及货架重评时根据当前装备更新候选。

商店、升级和宝箱共用属性估值。理论输出含直接伤害及可读取的燃烧和部署物效果，另计可量化的辅助、虚灵成长和套装收益。合成及回收按换装后的整套收益评估。地图、站位、击杀归属和复杂触发会影响实际收益。实战选择与特殊机制见 [全能者构筑指南](角色档案/全能者/构筑指南.md)。

2.0.1 将敌人积压记录在每波摘要的 `enemy_pressure` 内。`clear_surplus` 为真时才给纯幸运、收获和武器成长加分。缺少本波样本时优先提升即时战力。重新按 F8 启用会清空旧摘要。

全能者的路线加分、套装识别和道具偏好见 [well_rounded.json](mods-unpacked/Local-PotatoPilot/builds/well_rounded.json)。它随 Mod 打包，修改后需重建并重新安装。其他角色目前使用通用估值。查词条与内部 ID 可用 `brotato_tools/brotato.db`。刷新概率是基于游戏规则的估算。生命货币商店和机甲选件需要手动处理。商品锁定最多两波。继续存档中缺少锁龄记录的锁定商品会解锁。

## 可选商店模型

配置游戏进程可读取的 `POTATO_API_BASE`、`POTATO_MODEL`、`POTATO_API_KEY`。基础地址包含服务的版本路径，例如 `https://provider.example/v1`，程序会拼接 `/chat/completions`。远端使用 HTTPS，本机回环可用 HTTP。首次配置或更改后重新启动 Steam 和游戏，让游戏进程继承环境变量。密钥留在环境变量里。

DeepSeek 示例：`POTATO_API_BASE=https://api.deepseek.com`、`POTATO_MODEL=deepseek-flash`（官方模型名，即 DeepSeek-V4.1-Flash）。将 `model.env` 里的 `POTATO_API_KEY` 填好（模板见 `model.env.example`，该文件已被忽略），运行 `.\set-model-env.ps1` 写入用户环境变量。DeepSeek 默认开启思考模式，建议同时设置 `POTATO_THINKING=disabled`；`POTATO_JSON_MODE=1` 可选启用 `response_format=json_object`。两个变量未设置时不会随请求发送。

AI 商店预算从该槽首次进入购物处理起算，共 10 秒。首次最多等模型 3.5 秒，刷新后若出现高价值机会可追加一次，最多 1.8 秒。程序预留 2 秒执行本地决策。模型只收到结构化购物状态和当前候选动作，可给出构筑、权重、刷新预算或合法动作。未配置、回复无效或超时时回退到本地策略。在本地双人模式下，计时和就绪仅针对 P2，P1 自己决定何时出发。

## 手动游玩观测（只记录，不接管）

手动游玩时按 F9 开启观测（或启动参数 `--potato-observe`）：不接管走位、购物和升级，只把逐波战斗数据和商店决策写进 `%APPDATA%\Brotato\potato-observer.jsonl`，再按 F9 关闭。和 F8 自动接管互斥，开启其中一个会关掉另一个。达到 2 MiB 后下一次写入会重置该文件。

事件：`wave_start`（开波时生命、金币、等级、武器、道具数和属性）、`battle_summary`（最低生命、承伤、恢复、拾取、敌人积压、clear_surplus 等）、`shop_enter`（金币、刷新价、货架、武器、道具、属性）、`shop_change`（买、刷新、锁定、回收及变化前后差异）、`shop_leave`、`upgrade_offer`、`upgrade`、`upgrade_reroll`、`loot`。`.\pilot.ps1 observe` 打印最近一次观测的逐波汇总。

## 复盘

事件写入 `%APPDATA%\Brotato\potato-pilot.jsonl`。达到 2 MiB 后，下一次写入会重置该文件。需跨局保存时先导出。`enabled` 记录版本和策略哈希，`scene` 记录当前载入的策略哈希。排错看 `%APPDATA%\Brotato\logs\godot.log` 与 `modloader.log`。

- `MinHP`、`Damage`、`Healing`、`Collected` 来自波次汇总，材料收集值以战斗内观察到的余额增量估算。`P95us` 是每秒一次在内存采样得到的走位回调耗时第 95 百分位，单位微秒。
- `ShopMs` 统计 AI 从开始处理商店到请求就绪的耗时，单位毫秒。`buy` 是操作请求，`shop_confirmed` 表示随后观察到了预期状态变化。胜负以游戏结算画面为准。
- JSONL 中 `player_index` 从 0 开始。报告的 `Player` 从 1 开始。记录版本、策略哈希、角色、武器、难度、死亡波次或通关以及明显决策错误。修改参数后用下一轮同条件样本比较。

## 文件入口

| 位置 | 内容 |
| --- | --- |
| [mods-unpacked/Local-PotatoPilot](mods-unpacked/Local-PotatoPilot) | `mod_main.gd` 接管和日志，`movement.gd`、`brain.gd`、`survival.gd` 处理战斗，`economy.gd`、`shopping.gd` 处理经济，`advisor.gd` 处理模型通信，`coop/` 负责合作 |
| [tests](tests) | Godot 和打包离线测试 |
| [角色档案](角色档案)、[brotato_tools](brotato_tools) | 历史实战、技巧、数据库和查询工具 |
| [archive](archive)、[observations](observations)、[brotato_scripts](brotato_scripts) | 历史录屏、观战帧、OCR 和窗口操作脚本 |
| [dist](dist) | 2.0 可安装 ZIP 和 1.0.1 回滚包 |
| [上游对比](docs/上游对比.md) | GitHub 与工坊版本差异、许可证和可复用路径 |
