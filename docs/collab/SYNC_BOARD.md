# SYNC_BOARD — 双 Agent 实时任务看板与文件锁

> **规则**：开工前先认领任务并登记**活跃文件锁**；完工后更新状态、释放锁，并在 [HANDOFF_LOG.md](./HANDOFF_LOG.md) 追加交接记录。详细规范见根目录 [AGENTS.md](../../AGENTS.md)。

- **当前阶段**　第一章试玩 0.3.1 · 青溪镇、雁回渡与三汊驿界面更新。AA 已反馈第一轮实机图，主程本机复核。小C 待命，保持 UU 关闭。
- **最后更新**　2026-12-26 06:33（Codex）
- **开发主导**　Codex 统筹开发与集成，AA 优先做本地测试，独立监督并在其会话向用户汇报。Windows 端 Codex 称小C，用户负责输入指令。Windows 任务由 GitHub 同步，先看 [小C 当前任务](XIAOC.md)。
- **当前决策**　`ADR-001`（Godot 4.8-stable + 强类型 GDScript + JSON + Python 3）、`ADR-003`（MVP 范围/剧情平衡/占位先跑通/个人非商用）、`ADR-005`（Slice 1a → 1b）已全部 `Accepted`。分工更新见 `ADR-007`，最新范围、界面及实机要求见 `ADR-014`。

---

## 1. 状态定义

| 状态 | 含义 |
| --- | --- |
| `TODO` | 可认领（若依赖任务已 `DONE` 且阶段已授权） |
| `IN_PROGRESS` | 某位 Agent 正在执行中，相关路径已锁定 |
| `REVIEW` | 已完成改动与自测，等待用户或另一方审核 |
| `BLOCKED` | 受前置决策、依赖或外部问题阻塞 |
| `DONE` | 已通过验证并释放锁 |

---

## 2. 活跃文件锁（Active Locks）

> 开工前检查此表；**严禁修改另一位 Agent 正在锁定的路径。**

| 锁定路径 | 任务 ID | 持有 Agent | 锁定时间 | 备注 |
| --- | --- | --- | --- | --- |

---

## 3. 任务看板

### Phase 0：策划与协作基线

| Task ID | 任务标题 | 推荐负责 | 状态 | 依赖 | 验收标准 |
| --- | --- | --- | --- | --- | --- |
| `T0-01` | 创建项目总览、GDD 草案、技术架构与协作文档 | Antigravity | `DONE` | — | 7 份核心 Markdown 文档就绪且结构完整 |
| `T0-02` | 用户拍板引擎/语言、游戏定名、基调与版权定位 | User | `DONE` | `T0-01` | 用户已确认 Godot 4.8 + GDScript、剧情平衡、占位先跑通、个人非商用（`ADR-001/003` 已 `Accepted`） |
| `T0-03` | 准备选定引擎与开发环境 | Antigravity | `DONE` | `T0-02` | Godot `4.8.stable.official.6b1d9928d`、`4.8.stable` Windows 导出模板（x86_64 release/debug）及 Python `.venv`（`jsonschema 4.25.1`、`pytest 8.4.2`）均已验证就绪 |
| `T0-04` | 整合策划、细化序章和分工，初始化 Git 并公开同步至 [wei-game-1](https://github.com/ConputerWEI/wei-game-1) | Codex | `DONE` | `T0-01` | 文档首版 `16ea240` 已推送至公开 main，链接检查通过 |
| `T0-05` | 按[《雁回渡》](../03_序章_雁回渡.md)检查六名居民动线、两条演出和事件需求，仅做文本 | Antigravity | `DONE` | `T0-04` | 已交付 [`docs/04_序章演出清单.md`](../04_序章演出清单.md)，覆盖动线、双线共有/独有事件、接口需求与 F01–F08 |
| `T0-06` | 对齐事件字段和验收预期，只修订文档 | Codex | `DONE` | `T0-05` | 技术方案第三节覆盖全部演出请求，差异有记录 |
| `T0-07` | 排版与验证策划阅读版 PDF | Codex | `DONE` | `T0-04` | 检查中文、页码和链接，推送版本快照 |
| `T0-08` | 统一项目文档中的协作者名称 | Codex | `DONE` | — | 称呼统一为 Antigravity |
| `T0-09` | 扩写序章后八章、地方支线与伙伴线、结局条件和回访 | Codex | `DONE` | `T0-04` | 完成[全篇故事](../story/README.md)和 28 页阅读版，Antigravity 已复核。后八章为提案。 |
| `T0-10` | 按用户新指令交接开发主导与监督权 | Codex | `DONE` | — | 会话分工、协作规则和决策同步 |

### Phase 1 · 序章开发与联调

| Task ID | 任务标题 | 推荐负责 | 状态 | 依赖 | 验收标准 |
| --- | --- | --- | --- | --- | --- |
| `T1-01` | 创建工程、注册单例、设置输入映射与导出预设 | Antigravity | `DONE` | `T0-03` | Godot 4.8 工程、单例、输入映射与 Windows 导出预设已交付并释放锁 |
| `T1-02` | 设计 JSON Schema、校验器及导出前的数据复制步骤 | Codex | `DONE` | `T0-02` | 覆盖武学/NPC/物品/经脉/任务/地图，错误样例可检出 |
| `T1-03` | 编写 MVP 数据包（12 武学、12 经脉节点、6 NPC、1 主线+2 支线） | Codex | `DONE` | `T1-02` | 全部通过 `validate_data.py`，字段无悬空引用 |
| `T1-04` | 实现无渲染战斗数学内核与单元测试（伤害/朝向/破防/克制） | Codex | `DONE` | `T1-01` | Headless 单元测试全绿，覆盖边界值（防御溢出/暴击/背击） |
| `T1-05` | 实现战棋网格、A* 寻路与范围模板（单体/直线/扇形/十字/环周） | Codex | `DONE` | `T1-01` | 正确处理障碍、高低差与范围越界 |
| `T1-06` | 实现双模式 `CombatController`（ATB 队列 + `Tab` 即时/回合切换） | Codex（逻辑） / Antigravity（输入） | `REVIEW` | `T1-04`, `T1-05` | 共用战斗时钟与手动/自动路由已测。正式技能冷却与排队指令待验。 |
| `T1-07` | 实现状态、加载、事件接口和 NPC 交互矩阵（观察/送礼/切磋/请教/入队）与存档系统 | Codex | `REVIEW` | `T1-03` | 两位同伴的交互、入队与存档迁移已测，居民按身份开放的互动仍待补齐。 |
| `T1-08` | 搭建 HD-2D 占位场景（`青溪镇`、`青溪竹林`、简化大地图节点） | Antigravity | `REVIEW` | `T1-01` | 相机初始化、梆响边界已修复，macOS 窗口查看过标题、镇口、渡口和战场。仍为功能占位，正式美术单独评审。 |
| `T1-09` | 试玩界面与战斗信息 | Codex | `REVIEW` | `T1-06`, `T1-07` | 纸卷标题、侠客与武学、四支经脉、存读、两场战斗及结算 |
| `T1-10` | 导出 Windows `.exe` 并执行跨平台冒烟与路径合规检查 | Antigravity（导出） / Codex（验收） | `TODO` | `T1-08`, `T1-09` | 导出清单通过，记录 Windows 10 / 11 启动、两路线及存读档结果 |
| `T1-11` | 首轮集成验证与 Windows 测试包 | Codex | `DONE` | T1-01、T1-03 可联调版本 | 8 组双线双模式集成场景通过。Windows x64 已交叉导出并核验包内容，实机验收留给 T1-10。 |
| `R1-01` | 独立监督 Codex 的文档与实现，直接向用户汇报 | Antigravity | `DONE` | — | 首份报告见 [`ANTIGRAVITY_REPORT.md`](./ANTIGRAVITY_REPORT.md)，已直接向用户汇报（后续持续复核） |
| `T1-12` | 陶记客栈街样板方案评审 | Codex / Antigravity | `DONE` | `T1-08` | 双方已完成[文字评议](../05_美术与叙事方向.md)，正式美术另验。 |
| `T1-13` | 雁回渡的选船前对话与分支回访 | Codex | `DONE` | `T1-11` | 实际点击触发对白，确认后选船，保留选船前存档与奖励逻辑 |
| `T1-14` | 陶记客栈街美术样板 | Codex / AA | `REVIEW` | `T1-12` | 已授权独立样板，先看实拍。四张同机位对照、走动短片、720p 和 1080p 可读性测试，用户确认方向后再量产。 |
| `T1-15` | 序章首轮 Windows 验证 | Codex | `DONE` | `T1-11` | `3402b82` 在 Windows 10 通过双线自动测试、重启读档和图形启动。键鼠全流程与 Windows 11 留在 T1-10。 |
| `T1-07b` | 同伴切磋、请教与存档接入 | Codex | `DONE` | `T1-03` | 沿用现有对话及选项，兼容旧档 |
| `T1-07a` | 同伴切磋与请教纯逻辑及无头测试（苏晚晴/陆铮） | Antigravity | `DONE` | `T1-04` | 复用 `combat_math`，覆盖观察/切磋输赢/请教门槛/仅首次获益/旧档兼容，`COMPANION_TRAINING_PASS checks=41`（优先读取 `res://generated/data/`） |
| `T1-06a` | 双模式战斗时钟纯逻辑 `CombatController` 与边界单测 | Antigravity | `DONE` | `T1-04`, `T1-05` | 无 Node/Autoload 依赖，覆盖 ATB/同刻顺序/梆声挂起/990→1000/第四声边界/手控与 AI 路由，`COMBAT_CONTROLLER_PASS checks=86` |
| `T1-07c` | 同伴赠礼纯逻辑与无头单测（`item_needle_case`/`item_spear_tassel`） | Antigravity | `DONE` | `T1-03`, `T1-07a` | 保护全部 6 件剧情物，防重复/无物/错送/绕过还枪与切磋，返回 `state_delta`，`COMPANION_GIFTS_PASS checks=51` |
| `T1-14a` | 陶记客栈街制作清单与验收标准文档 | Antigravity | `DONE` | `T1-12` | 已交付 [`docs/06_陶记客栈街制作清单.md`](../06_陶记客栈街制作清单.md)，现已更新制作进度 |
| `T1-16a` | 青溪镇可见性与物理键位无头回归脚本及独立复核报告 | Antigravity | `DONE` | `T1-08` | `TOWN_VISIBILITY_PASS checks=34`（隔离工程实测），复核结论已写入 [`ANTIGRAVITY_REPORT.md`](./ANTIGRAVITY_REPORT.md) |
| `T1-16b` | 抽离 `tests/town_scenarios.gd` 供 Windows 探针复用 | Antigravity | `DONE` | `T1-16a` | `TOWN_VISIBILITY_PASS checks=34`、`CHAIN_PASS town_checks=34 ferry_runs=8 ferry_dialogs=8`（无残余节点/输入） |
| `T1-17` | 按节点交付，按需传包 | Codex | `DONE` | `T1-15` | 开发期关闭远控，测试节点只传包，用户输入和测试 |
| `T1-06b` | 战斗时钟与场景接入 | Codex | `DONE` | `T1-06a` | 手动/自动截流一致，苏晚晴照顾伤者，末梆边界测试通过 |
| `T1-07d` | 两件赠礼、领取和存档 | Codex | `DONE` | `T1-07c` | 送礼一次，保护任务道具，旧档迁移 |
| `T1-16c` | 镇口遮挡修复、城镇检查并入验证包 | Codex | `DONE` | `T1-16b` | 本机两次启动导出资源，各 34 项城镇检查，Windows 复测待安排 |
| `T1-18` | 下次 Windows 节点复测 | 小C / 用户 | `TODO` | `T1-17` | [GitHub #1](https://github.com/ConputerWEI/wei-game-1/issues/1) 已建，本轮小C待命。以后确需真机时，用户按[小C 测试单](XIAOC.md)实测稳定 60 帧、输入、同伴追击与声音。 |
| `T1-14b` | 陶记客栈街独立美术样板工程与渲染出图（`art/taoji/`） | AA | `REVIEW` | `T1-14a` | 已交付独立 Godot 4.8 工程与 8 张 1280×720 实机图（Shot-01~04、收伞、低画质对照）及 15s 自动播放入口，待用户审阅 |
| `T1-19` | 扣碗收伞、渡口应对、分段回访、首层经脉 | Codex | `DONE` | `T1-13`、`T1-07d` | 两线实测，旧档可用，收益不重复 |
| `T1-14c` | 缺口碗与拓印精修 | AA | `REVIEW` | `T1-14b` | 已单独封存，按新要求不再扩展高模 |
| `T1-14d` | 轻量客栈街、像素道具、帧时对照 | Codex / AA | `REVIEW` | `T1-14b` | 480×270 独立街景与成年比例像素图集，已接入主角、同伴、敌人和线索道具 |
| `T1-20` | 两船追击、破防演出、短音效和实机帧时探针 | Codex | `REVIEW` | `T1-19` | 本机跑完两船，Windows 尚未实测。继续查首入渡口长帧。 |
| `T1-21` | 角色动机与战斗复核 | AA | `REVIEW` | `T1-20` | 已随 T1-23 从人物辨识、界面和战斗预判进行复核，监督报告在 AA 会话中。 |
| `T1-22` | 第一章试玩 0.3.0，固定视距、人物动作与战斗、纸卷菜单、剧情和成长系统 | Codex | `REVIEW` | `T1-14d` | 验证序章进入驿馆、双路线、三条支线、换装与战前档，导出本机和 Windows 版 |
| `T1-23` | 独立复核第一章菜单和战斗 | AA | `REVIEW` | `T1-22` | 已完成两轮本机只读复核。主程已补追击预判、吊索排除、击退后的距离与共享字体，并加入边界用例。 |
| `T1-24` | 原地交谈、下沿遮挡、建筑、探索界面和任务指引 | Codex | `REVIEW` | `T1-22` | 本机实拍与双端导出完成，详见 ADR-014。AA 核对过早期走街图。开场动画后续再做。 |

**本机入口**　参见[第一章无谜底指南](../08_第一章试玩与系统联动.md)。本机构建在 `builds/codex/`，打开 `builds/review/Jianghu-2K.html` 可查 11 幅原生画面，实录在 `builds/review/chapter/First-Chapter.mp4`。实机复测仍待单独节点。
