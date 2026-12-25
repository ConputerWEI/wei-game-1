# SYNC_BOARD — 双 Agent 实时任务看板与文件锁

> **规则**：开工前先认领任务并登记**活跃文件锁**；完工后更新状态、释放锁，并在 [HANDOFF_LOG.md](./HANDOFF_LOG.md) 追加交接记录。详细规范见根目录 [AGENTS.md](../../AGENTS.md)。

- **当前阶段**　Phase 1 · 先把交信、守渡、回镇与读档接通，再验收截账、支线和即时切换。
- **最后更新**　2026-12-25 18:41（Codex）
- **开发主导**　Codex 统筹开发与集成，Antigravity 继续工程和场景，独立监督并在其会话向用户汇报。用户已明确开工。
- **当前决策**　`ADR-001`（Godot 4.8-stable + 强类型 GDScript + JSON + Python 3）、`ADR-003`（MVP 范围/剧情平衡/占位先跑通/个人非商用）、`ADR-005`（Slice 1a → 1b）已全部 `Accepted`。分工更新见 `ADR-007`。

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
| `docs/01*`、`README.md` | `T0-09` | Codex | 2026-12-25 18:41 | 交接、技术契约及索引 |
| `data/`、`tools/`、`tests/`、`game/generated/data/`、`builds/codex/` | `T1-02`、`T1-03`、`T1-11` | Codex | 2026-12-25 18:41 | 数据、测试、隔离导出 |
| `docs/story/`、`output/pdf/江湖问道-群侠纪-全篇故事与支线-v0.3.pdf` | `T0-09` | Codex | 2026-12-25 18:29 | 用户指定扩写全篇，独立提案。Antigravity 可继续处理工程、演出和其他文档。 |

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
| `T0-09` | 扩写序章后八章、地方支线与伙伴线、结局条件和回访 | Codex | `IN_PROGRESS` | `T0-04` | 创作与验证全篇文本，不改变序章开发范围，交给 Antigravity 评审 |
| `T0-10` | 按用户新指令交接开发主导与监督权 | Codex | `DONE` | — | 会话分工、协作规则和决策同步 |

### Phase 1 · 序章开发与联调

| Task ID | 任务标题 | 推荐负责 | 状态 | 依赖 | 验收标准 |
| --- | --- | --- | --- | --- | --- |
| `T1-01` | 创建工程、注册单例、设置输入映射与导出预设 | Antigravity | `DONE` | `T0-03` | Godot 4.8 工程、单例、输入映射与 Windows 导出预设已交付并释放锁 |
| `T1-02` | 设计 JSON Schema、校验器及导出前的数据复制步骤 | Codex | `IN_PROGRESS` | `T0-02` | 覆盖武学/NPC/物品/经脉/任务/地图，错误样例可检出 |
| `T1-03` | 编写 MVP 数据包（12 武学、12 经脉节点、6 NPC、1 主线+2 支线） | Codex | `IN_PROGRESS` | `T1-02` | 全部通过 `validate_data.py`，字段无悬空引用 |
| `T1-04` | 实现无渲染战斗数学内核与单元测试（伤害/朝向/破防/克制） | Codex | `TODO` | `T1-01` | Headless 单元测试全绿，覆盖边界值（防御溢出/暴击/背击） |
| `T1-05` | 实现战棋网格、A* 寻路与范围模板（单体/直线/扇形/十字/环周） | Codex | `TODO` | `T1-01` | 正确处理障碍、高低差与范围越界 |
| `T1-06` | 实现双模式 `CombatController`（ATB 队列 + `Tab` 即时/回合切换） | Codex（逻辑） / Antigravity（输入） | `TODO` | `T1-04`, `T1-05` | 切换模式不丢进度与冷却，AI 可驱动队友/敌方 |
| `T1-07` | 实现状态、加载、事件接口和 NPC 交互矩阵（观察/送礼/切磋/请教/入队）与存档系统 | Codex | `TODO` | `T1-03` | 存档含版本号与往返一致性测试通过 |
| `T1-08` | 搭建 HD-2D 占位场景（`青溪镇`、`青溪竹林`、简化大地图节点） | Antigravity | `REVIEW` | `T1-01` | 已交付源码并释放场景锁；`generated_json` 与 `SMOKE_SLICE1A_PASS` 通过，`qixi_bamboo.gd:567` 相机 `look_at` 与边界时钟交由 Codex 接手修复 |
| `T1-09` | 实现 MVP UI 界面（HUD、对话、武学/经脉、NPC 面板、存档） | Antigravity | `TODO` | `T1-06`, `T1-07` | 先出预览截图经用户确认，1080p/720p 无裁切 |
| `T1-10` | 导出 Windows `.exe` 并执行跨平台冒烟与路径合规检查 | Antigravity（导出） / Codex（验收） | `TODO` | `T1-08`, `T1-09` | 导出清单通过，记录 Windows 10 / 11 启动、两路线及存读档结果 |
| `T1-11` | 首轮集成验证与 Windows 测试包 | Codex | `IN_PROGRESS` | T1-01、T1-03 可联调版本 | 明确逻辑、场景、导出和 Windows 实测各自结果 |
| `R1-01` | 独立监督 Codex 的文档与实现，直接向用户汇报 | Antigravity | `DONE` | — | 首份报告见 [`ANTIGRAVITY_REPORT.md`](./ANTIGRAVITY_REPORT.md)，已直接向用户汇报（后续持续复核） |
