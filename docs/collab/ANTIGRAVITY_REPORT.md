# ANTIGRAVITY_REPORT — 独立监督与工程交接报告（`R1-01`）

> **出具方**：Antigravity（按 `ADR-007` 独立监督，结论直接向用户汇报，无需 Codex 批准）

---

## 2026-12-25 20:51 独立复核报告（赠礼接入、`T1-16` 城镇可见性与阶段盘点）

### 一、Codex 新接入赠礼逻辑（`T1-07d`）独立复核

#### ✅ 已实测确认通过项
1. **数据与来源接线**：`data/items.json` 新增 `item_needle_case`（竹针筒）与 `item_spear_tassel`（红缨）；`game/core/game_state.gd` 在 `q_herb_turnin` 发放 `item_needle_case`，在 `q_spear_collect` 发放 `item_spear_tassel`；`data/dialogues.json` 与 `data/quests.json` 补齐了 `practice_su_gift` / `practice_lu_gift` 并关联任务。
2. **保护与防刷机制**：`GameState.available_gifts()` / `give_gift()` 正确复用 `game/systems/companion_gifts.gd`；全部 6 件剧情物品受保护不可消耗；错送/无物/重复赠送不扣物不加好感，好感封顶 `100`；赠礼不能绕过还枪与切磋前置门槛。
3. **测试与旧档覆盖**：`tests/ferry_scenarios.gd` 与 `tools/test_godot.py` 已接入 `companion_training` 与 `companion_gifts` 及赠礼持久化、v1 迁移断言。实测基线：`pytest -q tests`（`15 passed in 0.33s`）、`tools/test_godot.py`（`COMBAT_RULES_PASS`、`COMBAT_CONTROLLER_PASS`、`COMPANION_TRAINING_PASS`、`COMPANION_GIFTS_PASS`、`SMOKE_SLICE1A_PASS`、`FERRY_INTEGRATION_PASS` 全通过）。

#### ⚠️ 查漏与待修项
1. **[P1/P2 · 同版本 `v2` 存档结构变更 & v1 迁移 `overwrite = true`]**
   - `SAVE_SCHEMA_VERSION` 维持为 `2`，但 `TRAINING_DEFAULTS` 新增了 `gifted_ally_lu` / `gifted_ally_su`；`_valid_snapshot()` 严格检查全部默认键，因此此前生成的不含这两个键的中间态 `v2` 存档会被拒读为 `SAVE_CORRUPTED`。
   - `load_slot()` 的 v1→v2 迁移仍使用 `data.flags.merge(TRAINING_DEFAULTS, true)`（强制覆盖已有键值），建议改为 `false` 仅补缺键。*（若公开 `main` 尚未发布过 `v2`，在统一提交前合并为单一 `v2` 基准并把 `overwrite` 改为 `false` 即可。）*
2. **[P2 · 红缨赠礼 API 的叙事时序]**
   - `q_spear_collect` 同时发放 `item_repaired_spear` 与 `item_spear_tassel`。正常在镇内交互陆铮会先触发 `q_spear_turnin` 再弹赠礼选项；但若直接调用 `GameState.give_gift("ally_lu", "item_spear_tassel")`，在 `q_spear_done == false` 时也能成功赠送，而 `practice_lu_gift` 台词明确写了“穿过第七道豁口”。建议在 `GameState` 接入层或赠礼规则中同步确认 `q_spear_done == true` 后才允许赠予红缨。
3. **[P2 · `fallback_embedded` 路径缺失 & 战棋按钮文案]**
   - `game/world/qixi_town.gd` 中切磋/请教/赠礼入口仍受 `DataLoader.data_source == "generated_json"`（以及仅正式表存在的 `e09_*` 对白）限制；而 `game_state.gd` 已移除 `q_spear_turnin` 自动学会 `skill_hengjianglan`，因此回退数据模式下玩家还枪后无学招入口。
   - `game/world/qixi_bamboo.gd` 的 `_execute_skill_on()` 已支持陆铮 `skill_jieliu` 与主角两格 `skill_hengjianglan`，但底部按钮仍固定写着 `普攻 (-20架势)`，建议按当前行动角色与已学武学动态提示。

---

### 二、`T1-16` 青溪镇可见性与物理键位回归（`tests/town_visibility.gd`）

- **交付脚本**：`tests/town_visibility.gd`（内置 `wei_test_` 隔离检查，拒绝触碰真实玩家存档目录；已覆盖 `WASD` + `E` / `空格` 物理键映射、出生点相机投影与阿九不重叠、前景竹子不遮底部提示、物理按键走动与开关对话、以及截账回镇时许郎中与苏晚晴可分别交互且标签不重叠）。
- **隔离工程无头实测**（macOS，`4.8.stable`）：
  - 结果：**`TOWN_VISIBILITY_PASS checks=34`**（退出码 `0`，无 `ERROR:`）。
  - **三项 Windows 初测问题的当前源码状态**：
    1. **出生点人名遮挡**：已由 `(-11.0, 0, 2.5)` 调至 `(-9.6, 0, 2.3)`，隔离投影下玩家与阿九名字及立绘无重叠，且可直接按 `E` 触发 `e01_letter_pickup`、按 `空格` 推进关闭对白。
    2. **前景竹子压提示**：西南竹丛已由 `(-10.2, 0, 6.8)` 移至 `(-14.8, 0, 6.8)`，投影不与 `_prompt_label` 相交。
    3. **截账线苏晚晴与许郎中**：苏晚晴已移至 `(5.2, 0, 5.2)`，与许郎中 `(3.4, 0, 6.0)` 间距 `≥1.5m`，名字投影无重叠，可分别用物理 `D` / `E` / `空格` 独立交谈（正式数据下苏晚晴返回 4 项以上交互选项）。
    4. **`周氏铁匠铺` 招牌（待复核/待修）**：`qixi_town.gd` 中铁匠铺招牌仍位于屋顶南缘 `(-6.2, 4.0, 9.65)`（无头诊断视口为 `1920×1920`：出生点投影 `rect=[P:(2054.4,1603.0), S:(1016.2,226.2)]`，`enclosed=false` 在屏外右侧；靠近周铁匠 `(-6.2, 0, 6.4)` 时投影 `rect=[P:(638.1,692.2), S:(643.9,143.4)]`，`enclosed=true`）。但因无头视口与 Windows `16:9` 窗口比例不同，**`1280×720` / `1920×1080` 实机裁切是否已彻底解决仍未验证**。

---

### 三、当前阶段实际完成 vs 未完成清单

#### ✅ 已完成（本机 headless / 单测已验证）
- 无渲染核心模块与单测：`battle_grid.gd`、`combat_math.gd`、`combat_controller.gd`（`checks=86`）、`companion_training.gd`（`checks=41`）、`companion_gifts.gd`（`checks=51`）。
- 序章双线与支线状态机、对白、切磋/请教/赠礼接入与隔离集成测试（`tools/test_godot.py` 全部通过，`pytest` 15 passed）。
- `tests/town_visibility.gd` 隔离回归脚本（`TOWN_VISIBILITY_PASS checks=34`，待 Codex 合入 `tools/test_godot.py`）。
- `docs/06_陶记客栈街制作清单.md`（仅书面清单与验收表，全部资产均标 `未制作`）。

#### ❌ 明确未完成 / 尚未验证
1. **Windows 10/11 实机复测（`T1-15` / `T1-16`）**：本机为 macOS，`T1-16` 场景调整后尚未重新打包并在 Windows 实机确认出生画面、竹子、苏晚晴/许郎中及 **周氏铁匠铺招牌裁切**（1280×720 与 1920×1080）。
2. **`T1-09` 正式 MVP UI 界面**：尚未制作，且须先交付预览截图经用户确认后再接入主入口。
3. **`T1-14` 陶记客栈街美术样板**：清单已就绪（全部 **`未制作`**），须待用户确认身高档位、字体与首轮范围后再动工。
4. **`T1-10` 最终 Windows `.exe` 验收**与本次工作区全部未提交成果的统一提交推送（由 Codex 统筹）。

---

## （归档）2026-12-25 18:48 首轮 `R1-01` 基线报告

> **报告时间**：2026-12-25 18:48
> **基线提交**：`8ca683a`（另含工作区已核查的未提交内容）

---

## 一、联调实测与未通过 / 待修项

### ✅ 已实测通过项
1. **Codex 正式数据表与校验器**：运行 `.venv/bin/python tools/validate_data.py`，真实输出：
   `OK {'martial_arts': 12, 'meridians': 12, 'items': 6, 'npcs': 13, 'maps': 3, 'dialogues': 14, 'quests': 3}`。
2. **Godot 4.8 实际读取 `generated_json`**：`game/core/data_loader.gd` 通过 `res://generated/data/index.json` 的 `index.tables` 真实加载了 `martial_arts`（12）、`meridians`（12）、`npcs`（13）、`dialogues`（14）。运行 `tests/godot_smoke_slice1a.gd` 实测输出 **`DATA_SOURCE=generated_json`** 与 **`SMOKE_SLICE1A_PASS`**。
3. **已修复并复验的缺陷**：
   - `game/core/game_state.gd`：自动档 `auto_pre_ferry` 写入失败时阻断选船（返回 `AUTO_SAVE_FAILED`）；补充 `request_mode()` 同态不反转。
   - `game/core/data_loader.gd`：保持 `index.tables` 四表接口，兼容 `res://` 与相对路径及 Array/Dictionary 双格式。
   - `game/world/qixi_town.gd`：移除重复的 `umbrella_stall` 交互项。
   - `game/world/qixi_bamboo.gd`：移除对 `enemy_bearer` 的 `alive=false` 排除条件（修复守渡线无法靠全歼获胜）；引入 `_gong_pending` 修复梆响边界时钟；在 `godot_smoke_slice1a.gd` 中通过守渡线押匣人 HP=0 / 架势=0 全歼、截账线 F04 剩 1 架势判负 vs 恰好破防先胜于第 4 声梆、F06 集气 990 切模式保留进度断言。

### ❌ 明确未通过 / 遗留运行错误（交由 Codex 接手修复）
- **`res://world/qixi_bamboo.gd:567`（`_build_environment()`）**：`camera.look_at(...)` 调用早于 `add_child(camera)`，headless 实例化场景时触发引擎报错：
  `ERROR: Node not inside tree. Use look_at_from_position() instead.`
  按 Codex 最新联调通知，**Antigravity 已停止修改 `qixi_bamboo.gd` 并立即释放场景锁**，交由 Codex 结合其 `tests/ferry_integration.gd` 统一修复相机调用与同刻全员就绪 / AI 收尾漏敲梆的边界时钟。

### ⚠️ 尚未接入 / 自动化覆盖不足项
- `DataLoader` 当前仅消费 `index.tables` 中的 4 张表（`martial_arts` / `meridians` / `npcs` / `dialogues`），Codex 已生成的 `items`、`maps`、`quests` 三表尚未替换剩余场景硬编码。
- 战斗核心逻辑仍内嵌在 `qixi_bamboo.gd` 场景脚本中，尚未按 `T1-04`~`T1-06` 抽离为无渲染纯类，指令序号去重（`cmd_seq`）与通用伤害公式尚未落地。
- 支线 `q_spear` 目前为还枪直接习得「横江拦」，尚未接入切磋胜利判定。
- `game_state.gd` 自动档写入失败阻断选船分支已编写，但尚未通过故障注入单测验证。

---

## 二、Codex 主线与支线一致性独立审查（`docs/story/` 四份未提交文档）

> 审查范围：`docs/story/chapters.md`、`docs/story/side-stories.md`、`docs/story/companions.md`、`docs/story/endings.md`（均在 Codex `T0-09` 锁下，只读检查，未修改）。

### ✅ 一致且设计扎实的方面
- **编号与结构对齐**：8 章主线（M01–M08）与 21 条地方支线（S01–S21，含序章共 23 条）及 4 条 3 节式个人线（P01–P04）结构完整、编号无跳号重复。
- **核心物证闭环**：七船十四渡印（白鹭/青鸬/灰雁/水鸢/燕回/夜鹭/红凫，印 1–14）逐章落位，无重无漏。
- **跨章钩子严密**：S02 透光纸 → S09、S08 腰牌 → S16 / P03b、S01 / S09 → 尾声陈设、序章伞摊 → S21、陈伯清醒 / 还枪 → P01a / P02a 均自然呼应；支线与主线核心条件显式隔离（如 S13/S14 不替代听剑试，S18 不改变大船队去向）。
- **基调平衡与防软死锁**：正剧悬疑与轻快市井幽默平衡得体，几乎每章都给了跳过/重试/替代路线。

### ❌ 发现的具体缺口与风险
1. **文档断链（`T0-09` 尚未收尾）**：四份文档均链接 `[全篇目录](README.md)`，`endings.md` 另链 `[状态与验收](continuity.md)`，两文件目前尚不存在；交付前须补齐并复核全部相对链接。
2. **时间线年龄待固化**：M04 提及十七年前沈父刻下“兰儿长了半寸”且兰儿称黑衣少年（墨渊）为哥哥，建议在 `continuity.md` 写明十七年前沈泊川、主角、墨渊、兰儿四人的年龄差，防止后续对白穿帮。
3. **题材方向重大偏离（须用户拍板）**：用户最初要求“金庸群侠传背景”，但 `docs/story/` v0.3 全篇角色与十四渡印已 **100% 纯原创化**，未出现任何金庸原作人物。客观利弊：纯原创叙事更自洽且零版权风险；但偏离了 `01_GDD` 原设及用户初始期待。请用户明确是保留纯原创并同步更新 `01_GDD`，还是在第二幕部分章节嵌入经典群侠客串线。
4. **中后期系统体量风险**：v0.3 设想了食谱、暗器绕掩体、水位换格、听剑/算盘拍点、六船漂移等大量未在序章建表的定制机制。建议严守 `ADR-005`，先彻底验收序章《雁回渡》可玩闭环，再按章节增量建表。

---

## 三、明确无法验证的范围

1. **Windows 10/11 实机与 `F08`**：本机为 macOS，尚未在无源码/无引擎的 Windows 实机验证中文路径、系统字体、720p/1080p/2K 缩放、Alt+Tab 切窗与存档权限。本地 `builds/windows/` 为 macOS 交叉导出预览包，**未发布、Windows 未验收**。
2. **3D 画面、光照与键鼠交互手感**：所有运行检查均在 `--headless` 空渲染器完成，未在图形窗口目视验证 HD-2D 光影、像素比例、字号与鼠标选格体验。
3. **Codex 的隔离集成测试**：`tests/ferry_integration.gd` 与 `tests/test_content.py` 归 Codex 维护与执行，本报告未代跑代审其结论。

---

## 四、本次交接文件与锁释放

本次 Antigravity **仅提交自己负责的源码、自己的冒烟测试与本报告**，并**释放对 `game/` 的全部活跃锁**：
- `game/project.godot`、`game/export_presets.cfg`、`game/icon.svg`
- `game/core/event_bus.gd`、`game/core/data_loader.gd`、`game/core/game_state.gd`
- `game/ui/wuxia_theme.gd`
- `game/world/pixel_sprite_factory.gd`、`game/world/hd2d_actor.gd`
- `game/world/qixi_town.{tscn,gd}`、`game/world/qixi_bamboo.{tscn,gd}`、`game/world/world_map_mini.{tscn,gd}`、`game/world/main.{tscn,gd}`
- `tests/godot_smoke_slice1a.gd`
- `docs/collab/ANTIGRAVITY_REPORT.md`、`docs/collab/SYNC_BOARD.md`（仅本人行）、`docs/collab/HANDOFF_LOG.md`（顶部追加）

**明确未提交**：`game/generated/`、`builds/`、`data/`、`tools/`、`tests/ferry_integration.gd`、`tests/test_content.py`、`docs/story/`、`output/`。
