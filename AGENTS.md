# AGENTS.md — 双 Agent 协同开发规范（AA & Codex）

本项目称 Antigravity 为 **AA**，Windows 端的 Codex 为 **小C**，下文的 Codex 指本机开发主导。

**Codex 主导开发，AA 协作并独立监督。** 用户已明确授权同步计划并开工，见 ADR-007。Codex 统筹任务和集成。Codex 负责核心玩法与剧情，AA 负责陶记客栈街独立美术样板，独立复核 Codex 的成果并直接在项目会话向用户汇报。Codex 不代写或审批监督结论。

**按节点交付**　遵循 [Windows 节点测试流程](docs/collab/WINDOWS_TEST.md) 和 ADR-011。平时关闭 UU。Codex 与 AA 协调验证时间，避免重复启动引擎、并行构建或长期占用窗口。实机任务从 GitHub 和 [小C 测试单](docs/collab/XIAOC.md) 同步，由用户输入指令。源码条件不全时使用本地同版测试包。

**优先级**　玩法、战斗手感和音画反馈优先，Windows 目标稳定 60 帧。以《逸剑风云决》的成熟江湖人物及场景叙事为主，辅以《八方旅人》的职业剪影和前后景。保留小像素与成年比例，停用大头短身立绘。AA 提出独立意见，Codex 以测试和剧情需要裁定，有实质取舍且难以判断时再请用户选择。

双方共用本文件。以仓库根目录为起点，按下列顺序同步工作。

---

## 1. 唯一事实来源（Source of Truth）

任何开发或策划修改，必须与下列文档保持一致：

1. **项目总览**：`README.md`
2. **游戏策划案（玩法/剧情/数值/MVP 边界）**：`docs/01_GDD_游戏策划案.md`
3. **技术架构与语言选型**：`docs/02_TECH_ARCHITECTURE_技术架构与语言选型.md`
4. **实时任务看板与文件锁**：`docs/collab/SYNC_BOARD.md`
5. **跨 Agent 交接日志（只追加）**：`docs/collab/HANDOFF_LOG.md`
6. **决策记录（ADR）**：`docs/collab/DECISIONS.md`
7. **序章流程与验收**：`docs/03_序章_雁回渡.md`

若代码与文档冲突，以 **`DECISIONS.md` 中状态为 `Accepted` / `Active` 的记录** 与最新用户指示为准；若发现未记录的冲突，先停止修改并在 `HANDOFF_LOG.md` 标出，等待用户确认。

---

## 2. 开工前必读清单（Pre-Work Checklist）

每次开始新任务或接续工作前，按顺序执行：

1. 读取 `docs/collab/SYNC_BOARD.md` —— 确认当前 Phase、任务依赖与**活跃文件锁**。
2. 读取 `docs/collab/HANDOFF_LOG.md` 顶部最近 2~3 条记录 —— 了解上一位 Agent 完成了什么、留下了哪些风险和验证命令。
3. 读取 `docs/collab/DECISIONS.md` —— 确认已拍板与待拍板（`Proposed`）的决策，不得擅自跳过 `Proposed` 决策直接施工。
4. 若仓库已初始化 Git，执行 `git status` 检查工作区是否存在未提交修改，避免覆盖对方尚未提交的成果。
5. 确认本任务需要改动的文件未被对方锁定。

### 同步到公开 GitHub

- 远程为 [ConputerWEI/wei-game-1](https://github.com/ConputerWEI/wei-game-1)，主分支为 `main`。任务与交接写在 Markdown 中，PDF 只作阅读快照。
- **同一个工作目录**只用一个当前分支。先看 `git status -sb`，不要切分支、清空暂存区、重置、隐藏或覆盖另一方的未提交工作。改共享表格前重读并只改相关行，写完复查。
- **不同副本**先执行 `git fetch origin`，干净且可快进时再用 `git pull --ff-only`。认领信息须先同步再开工。需并发修改同一文件时拆出独立任务，约定一人合入。
- 只暂存本任务文件，核对 `git diff --cached --stat` 与 `git diff --cached --check`。在已授权的提交范围内推送，禁止强推。远程有新提交时重新比对。日志记录已推送或仅本地，注明验证范围。
- 公开提交不带本机绝对路径、凭据、私有素材或存档。若刚完成一个阶段，以 `git rev-parse HEAD` 和 `git ls-remote origin refs/heads/main` 对照结果。

---

## 3. 任务认领与文件锁规范（Ownership & Locking）

为防止 AA 与 Codex 并发改写同一文件导致冲突：

1. **开工登记**：开始任何改动前，先在 `docs/collab/SYNC_BOARD.md` 中：
   - 将对应任务状态从 `TODO` 改为 `IN_PROGRESS`；
   - 填写负责方（`AA` 或 `Codex`）与时间戳（`YYYY-MM-DD HH:MM`）；
   - 在 **活跃文件锁（Active Locks）** 表格中列出本任务独占修改的路径（精确到文件或独占子目录）。
2. **严禁越锁修改**：禁止直接编辑另一位 Agent 正在锁定的文件；若确实需要改动，先在 `HANDOFF_LOG.md` 记录协助请求或联系用户协调移交。
3. **小步提交（Git 初始化后）**：任务完成后及时提交，commit message 建议包含任务编号，例如 `feat(combat): [T1-04] implement ATB turn queue`。

---

## 4. 完工交接规范（Post-Work Handoff）

每次完成任务（或因阻塞暂停）时，必须执行：

1. **运行对应验证**：如 Schema 校验、单元测试、Headless 启动检查或导出冒烟测试（记录真实输出与通过/失败情况，禁止虚报通过）。
2. **更新 `docs/collab/SYNC_BOARD.md`**：
   - 将任务状态改为 `REVIEW`（待用户/另一方审阅）或 `DONE`（验证完成且无阻塞）；若受阻则标 `BLOCKED` 并注明原因。
   - **释放活跃文件锁**（从表格中移除已完成的锁定行）。
3. **追加 `docs/collab/HANDOFF_LOG.md`**：
   - 按文件顶部模板在日志列表最前方（或按时间倒序/明确约定位置，统一按**最新条目放在记录区顶部**）写入：时间、Agent、Task ID、改动摘要、涉及文件列表、验证命令与结果、遗留风险/待确认项、建议下一步。

---

## 5. 推荐分工边界（AA vs Codex）

实际分工以 `SYNC_BOARD.md` 中认领结果为准，默认推荐按各自优势划分目录所有权：

| 领域 | 推荐主责 | 典型文件与产物 |
| --- | --- | --- |
| 策划案、世界观剧情大纲、任务流设计 | Codex 主笔，AA 复核 | `docs/01_GDD_游戏策划案.md`、场景对白和演出清单 |
| 架构把控、场景组装、HD-2D 渲染/Shader、UI 集成与视觉验收 | AA | `game/world/`、`game/ui/`、`game/shaders/` |
| 数据 Schema、Python 导表/校验器、数值模拟工具 | Codex | `data/schemas/`、`tools/` |
| 核心战斗数学、状态机、存档序列化、无渲染纯逻辑模块与单元测试 | Codex | `game/core/`、`game/combat/`、`tests/` |
| 批量 JSON 内容生成（武学、NPC、道具、经脉、对话树） | Codex（按 GDD 与 Schema） | `data/martial_arts/`、`data/npcs/`、`data/items/`、`data/quests/` |

> **接口分工**　AA 负责 `project.godot`、单例注册、场景脚本与输入。现有 `game/core/` 由 AA 保留至交接，交接后 Codex 负责 `game/core/`、`game/systems/`、`game/combat/` 和数据定义。选船、战斗、结算、读档的交接格式见[技术方案第三节](docs/02_TECH_ARCHITECTURE_技术架构与语言选型.md)。

> **协作关键**：核心逻辑（伤害公式、ATB 集气、经脉加成、好感度/请教判定）必须保持为**无渲染依赖的纯函数/纯类**，确保 Codex 可在无 GUI 的终端环境下通过自动化测试验证正确性。

---

## 6. 工程与 Windows 兼容性规范

1. **数据驱动优先**：武学、NPC、任务、对话、经脉节点、物品等游戏内容必须放在 `data/` 下的 JSON/CSV 文件中，禁止硬编码进脚本逻辑；新增或修改数据文件须同步通过 Schema 校验。
2. **字符编码与换行**：所有文本文件统一使用 **UTF-8（无 BOM）** 与 **LF (`\n`)** 换行符。
3. **Windows 路径安全**：代码与数据引用一律使用跨平台逻辑路径（Godot 下用 `res://` / `user://`）或正斜杠 `/`，禁止硬编码 macOS 绝对路径或依赖大小写敏感差异（避免 `Foo.json` 与 `foo.json` 并存）。
4. **分辨率与输入规范**：UI 基准设计 **1920×1080 (16:9)**，兼容 1280×720 与 2560×1440 等比缩放；核心操作同时规划**键鼠**与**手柄（XInput）**映射。
5. **命名与代码风格**：
   - 文件名与 JSON 字段名使用 `snake_case`；
   - Godot 类名/节点名使用 `PascalCase`，变量与函数使用 `snake_case`，常量使用 `UPPER_SNAKE_CASE`；
   - GDScript 强制使用静态类型标注（参数、返回值、关键成员变量）。

---

## 7. 用户工作流红线（必须遵守）

按项目约定执行以下工作流程。

1. **原型设计前先确认**：在创建或修改产品原型、美术效果图、UI 原型、可玩 Demo 或工程骨架代码之前，必须先向用户给出具体改动清单并获得明确同意。用户已确认序章工程及占位场景开工。后续超出已确认范围的原型改动仍依用户偏好先沟通。
2. **UI 先预览再合并**：任何 UI 改动优先提供可查看的预览/截图，待用户确认后再合并到主入口。
3. **禁止静默切换技术栈或推翻 ADR**：未经用户同意，不得擅自更换引擎/语言、删除或覆盖已确认的策划设定，也不得更改 `DECISIONS.md` 中 `Accepted` 的记录。
4. **版权与合规意识**：本游戏基于金庸群侠背景编写原创剧情，若未来涉及公开发行或商业化，须先处理原作角色/武学名称授权或原创化名替换方案；开发文档与代码仓库内不得存放盗版或未授权商业素材。
