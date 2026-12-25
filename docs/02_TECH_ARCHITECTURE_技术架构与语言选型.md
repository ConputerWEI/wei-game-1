# 技术架构与语言选型

**v0.4 · 序章开发中**　目标为 Windows 10 / 11 x86_64 单机版。技术选型已确认，工程和数据正在联调。

## 一、用什么语言

| 用途 | 首选 | 具体用法 |
| --- | --- | --- |
| 引擎 | Godot 4.8-stable 标准版 | 编辑器与模板均使用 4.8.stable。 |
| 游戏编程 | **GDScript，显式标注静态类型** | 写探索、对话、战斗、界面与存档。技能、战斗指令和结果定义明确的类型，错误尽量在编辑阶段发现。[静态类型说明](https://docs.godotengine.org/zh-cn/stable/tutorials/scripting/gdscript/static_typing.html) |
| 内容 | UTF-8 JSON，必要时从 CSV 导入 | 每个任务、人物、武学用稳定 ID 互相引用。中文显示名可以修改，旧存档继续按 ID 查找。 |
| 开发工具 | Python 3 | 检查格式与交叉引用、模拟战斗、整理导出清单。玩家无需安装 Python。 |
| 协作 | Git 与 GitHub | 场景、脚本、文案分文件维护。大图、字体、音频保留来源记录。 |

**选择理由**　这个项目最早要反复试的是走路能否顺手、对话能否触发正确的战斗、结局能否读回来。一套 GDScript 同时处理场景与规则，可以让两方用同一组数据验证这三件事。等测出性能瓶颈再评估其他语言。

**备选**　若以后改为先做网页分发，可重新评估 TypeScript + Three.js + React，桌面再用 Electron 打包。它需要另外组织场景编辑、资源导入和游戏循环。若团队已有成熟的 C# 工具链，也可评估 Unity。目前只维护一条技术路线。

## 二、工程与内容怎样进安装包

目录约定如下。根目录的 `data/` 保留为唯一可编辑内容源，`game/` 才是 Godot 工程根目录。

```text
wei-game-1/
├── game/
│   ├── project.godot           主场景、输入与单例登记
│   ├── export_presets.cfg      Windows Desktop 导出预设
│   ├── core/                   游戏状态、事件桥接、加载和存档
│   ├── combat/                 战棋、集气时钟、指令与结算
│   ├── systems/                任务、关系、经脉和背包
│   ├── world/  ui/  shaders/   场景、界面与渲染
│   ├── assets/                 实际使用的像素图、字体和声音
│   └── generated/data/         自动生成的运行时数据，不手改
├── data/                       原始 JSON、CSV 和 schemas/
├── assets/                     原始美术与音频文件、来源清单
├── tools/                      数据校验、复制与打包检查
├── tests/                      测试样例和预期结果
└── builds/                     本地导出包，不提交
```

1. 从仓库根目录校验 `data/`。重复 ID、悬空引用、无法到达的任务结尾、同名大小写冲突均应报出具体路径并终止。
2. 启动和导出前，从校验通过的数据重建 `game/generated/data/` 与索引清单。排除 Schema、测试数据和旧版本残留。仅用索引查文件，确保编辑器和发行版读同一份数据。
3. Godot 从 `res://generated/data/` 读取运行内容。导出预设显式包含匹配的 `*.json`，在脱离源码目录的干净环境核对关卡、中文字体和全部 ID。[项目路径](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html) · [导出与资源过滤](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)
4. Windows 交付物为同目录下的 `JianghuQunxia.exe`、`JianghuQunxia.pck`、预设需要的运行库和说明文件，整体压缩分发。[Windows 导出与架构](https://docs.godotengine.org/zh-cn/stable/tutorials/export/exporting_for_windows.html)

## 三、两边怎样接起来

**Antigravity** 制作场景和交互，负责注册主场景、输入映射与单例。**Codex** 实现规则、状态与数据接口。场景只能提交指令、读取结果。移动是否合法、谁获得奖励、下次读取哪个结局统一由规则模块判断。

| 交接点 | 场景交给规则 | 规则返回场景 |
| --- | --- | --- |
| 选船 | `quest_id=q_ferry` 与 `choice=rescue/ledger` | 队友、目标、初始布阵和时钟。拒绝不合法状态下重复选择。 |
| 战斗 | 行动者 ID、移动路径、招式 ID、目标格、指令序号 | 依次返回走位、命中、架势、倒地、胜负事件。无效指令不扣资源。 |
| 切换模式 | 请求 `TURN_BASED` 或 `REAL_TIME` | 下一安全边界切换，保留集气、目标、待执行指令和冷却。 |
| 结算 | 已结算战斗 ID、回镇交差请求 | 仅第一次成功发奖。回报队友好感、修为、线索与场景标记。 |
| 读档 | 存档槽位 | 返回可重画的地图、交互对象、队伍、分支和任务状态。缺失或损坏时保留原档并提示。 |

### 序章实际接口对照（T0-06）

以[演出清单第五节](04_序章演出清单.md)为需求。当前工程用单例方法和信号传递字段，不要求场景重新组装网络消息。以下注明现状与目标的差别。

| 请求字段 | 现有入口 | 返回及适配 |
| --- | --- | --- |
| `event_id=set_player_name`、`player_name` | 新游戏 `reset_new_game`，改名 `set_player_name` | 空名开局回落默认，主动改空名报 INVALID_NAME，截至 12 字。对白注入 `vars.player_name`。 |
| `event_id`、`quest_id`、`target_id` | `submit_scene_event(event_id, payload)` | 目前站位由场景判断，状态机按事件号分派。返回 `dialogue_ids`、`flags_delta`、`affection_delta[]`。按 ID 调 `DataLoader.get_dialogue` 得 `speaker_id`、姓名和行数组。 |
| `quest_id=q_ferry`、`choice` | `choose_ferry_route(choice)` | 仅 ambush_done 可选。返回 `ally_id`、`goal` 和 `auto_save_result`。自动档写入失败会阻止选船。隔离测试用同名目录模拟临时文件写入失败，再恢复重试。 |
| `actor_id`、`path`、`skill_id`、`target_cell`、`cmd_seq` | 现由 qixi_bamboo 场景选格和发动招式 | 位置为从 1 开始的整数格。当前由场景直接演出，后续提取 `combat_events[]`、`gong_count`、`atb_snapshot`。指令去重与拒绝无效移动须在提取后复验。 |
| `mode_request` | `request_mode(mode_request)` 与 `request_mode_toggle()` | 指定模式返回 `ok`、`combat_mode`、`changed`，相同模式不反转。按钮切换返回 TURN_BASED 或 REAL_TIME。安全边界、待执行命令和冷却按 F06 验收。 |
| `combat_id`、`event_id=turn_in` | `complete_ferry_battle(route, won)`，回镇调用 `request_turn_in()` | 序章只有这场主线战，暂以路线和状态代替战斗 ID。首次交差发奖，重复返回 `already_claimed`。线索 `clue_unlocked` 只取 wudang_cipher 或 luoyang_rubbing，未获得为空串。 |
| `meridian_node_id`、`invite_actor_id` | `unlock_meridian_node`、`invite_companion` | 消耗修为并检查前置，邀请需 80 好感。重新读取队伍和解锁列表。 |
| `action`、`slot_id` | `save_slot`、`load_slot`，load_auto 指定 auto_pre_ferry | 检查 `ok` 与 `error_code`，成功重画 `current_map`。场景物件用 `get_scene_props()` 快照与 props_updated 信号，等价于消费 `scene_props_delta` 后重画。 |

好感条目为 actor_id、delta、new_value、deferred。未见面先累计，初见时补显。所有返回均以 ok 判定，成功时错误码可缺省。状态顺序为 start → letter_received → inn_delivered → ambush_done → ferry_chosen → battle_won → reported。失败不能直接进入 battle_won。

**两处设计衔接**　采药需要进竹林再回镇，出镇口只提醒，正式锁定在选船时。还枪增加好感，切磋胜利后需主动请教横江拦。e10 仅在序章展示去向，完整版才进入 M01。数据索引使用 `tables` 将表名映射到 `res://generated/data/*.json`，运行时一次读取七表。martial_arts、npcs、meridians、dialogues 提供基础数据，maps 提供战场尺寸、河道、通道和全部初始坐标，quests 决定同行与交差奖励，items 提供奖励名称。索引不齐或某表缺失、为空时，整批回退到内置数据。城镇几何、敌人属性和部分 UI 文本仍在场景脚本中。

### 同伴与存档

- `GameState` 用 `observe_companion`、`begin_training`、`play_training_move`、`request_lesson` 连接[切磋逻辑](../game/systems/companion_training.gd)。六招之内比气血，架势耗尽会打断来招。回合过程只在当前对话保存，胜负不改变主线战场。
- `available_gifts` 与 `give_gift` 通过[赠礼逻辑](../game/systems/companion_gifts.gd)限制可送物品和次数。六件剧情物始终保留给任务。陆铮收回枪后才可系红缨。每人首次收礼最多加 10 好感，总值不超过 100。
- 存档版本 2 增加两位同伴的切磋、请教和赠礼标志。版本 1 加载时补齐缺失标志与进度对应礼物，保留已学技能。遇到更高版本拒绝读写。缺表时程序回退到基础流程，当前同伴教学依赖完整导表，发布包会比对七张表。

### 战斗时钟与计算

- [CombatController](../game/combat/combat_controller.gd) 处理同刻顺序、梆声和手动或自动操作。逻辑使用固定步长，集气范围 0 至 1000。渲染帧率和动画不决定行动顺序。回合模式仅冻结模拟时钟，菜单继续接收输入。即时模式由相同的队列接受玩家和同伴指令。相同输入、初始状态与随机种子应能重放同一结果。
- 通用伤害的试算值见[游戏策划案](01_GDD_游戏策划案.md)第三节。先算基础值，再乘方向、克制、破防、暴击和浮动，最后统一四舍五入并保底 1。例，攻击 40、倍率 1.5、防御 20 时基础为 47，无其他加成的背击为 61。序章教学中对阿九的固定伤害单列。
- 先测试越界、占格、同刻行动、切换、护送死亡与末刻破防，再接镜头和特效。使用[序章验收表](03_序章_雁回渡.md)的 F01 至 F08 作为共用检查清单。

### 渡口战斗的实装范围

- [战斗计算](../game/combat/combat_math.gd)按目标朝向区分正、侧、背击。正斜角归侧击。按攻击前架势决定破防增伤，削架势独立结算。输入给定的暴击倍率与浮动，预览和结算可复用，不消耗随机数。
- 渡口使用招式表的基础伤害，朝向影响近战掉血。教学敌人破防直接退场，阿九固定受伤。克制、暴击、伤害浮动、高地和破防后继续受击按通用规则测试，当前教学关不随机触发。
- [战棋格](../game/combat/battle_grid.gd)用广度优先搜索标出全部可达格，用 A* 寻找一条最短路。两者共用四向邻格、占位和高度条件。同长路径按右、左、上、下入队。默认每步最多跨一级高度。单体、直线、扇形、十字、环周提供范围查询，直线和扇形按射线检查障碍。渡口为平地，现有按钮只使用单体招式。
- [规则测试](../tests/combat_rules.gd)与[渡口场景测试](../tests/ferry_scenarios.gd)均通过 `python tools/test_godot.py` 在临时项目执行。场景测试含击退、越界与绕行、两线、支线、模式和存档。具体实测批次见[交接记录](collab/HANDOFF_LOG.md)。

### 美术与性能

固定斜俯视镜头，低多边形桥廊与竹林，像素人物使用 `Sprite3D` 和最近邻过滤。先试 Forward+，测量雾、阴影和水面效果的开销。兼容性或帧时间不合格时，再用简化光照做兼容档验证。1080p 下 60 FPS 为目标，需附测试机型与实测数据。

### 存档

存档使用 `user://saves/`。保留一个选船前自动档及至少两个手动档。记录 `schema_version`、玩家、任务阶段、同伴、物品、地图、支线完成情况、选船结果和已领取奖励。先写临时文件，回读验证后替换并保留上一份备份。遇到来自更新版本的档案，拒绝覆盖并说明原因。首版只在探索和结算后开放手动存档。

## 四、Windows 交付与测试

| 阶段 | 必须能复现的结果 | 记录者 |
| --- | --- | --- |
| 工程初始化 | 空场景启动，导出模板与编辑器版本匹配，能生成 x86_64 包 | Antigravity |
| 规则自测 | 数据校验和故障样例通过，战斗与存档可无界面测试 | Codex |
| 联调 | 两条路线都能进战、回镇、退出、读档。重试不会重复结算 | 双方分别记录逻辑结果与画面 |
| Windows 实测 | 在没有源码、引擎和 Python 的环境解压运行，分别记录 Windows 10、11 的结果 | Antigravity 整理构建，Codex 核验清单与复现步骤 |

验收时使用含中文和空格的路径，检查 1280×720、1920×1080、2560×1440，切窗、字体、键鼠、存档权限和重启。手柄热插拔放在手柄适配批次。记录提交号、系统、显卡、分辨率和失败步骤。只完成导出时标“已生成包，Windows 未验收”。

### 首轮 Windows 快速复测

`python tools/pack_windows.py` 生成供玩家解压的普通包。另用 `python tools/windows_probe.py` 在副本中导出一次性验证版。探针和测试脚本只加入副本。每个验证版独立使用一个随机命名的 `wei_test_` 存档目录。构建时先在宿主机检查导出包并用该包启动两次，覆盖首次建档与跨进程读取。以实际运行系统和窗口标题区分宿主机结果和 Windows 结果。

在 Windows 上打开验证版的 `YanhuiQA.exe`，等候标题显示 `QA_PASS`、战斗 8/8、对白 8/8。城镇投影和输入输出 `town` 计数，切磋与赠礼显示 `training true`。关闭并重开后还需看到 `restart checked`。失败会写日志并非零退出。这一步检验两路手动档和渡前自动档的跨进程读取。保留常规包的独立键鼠试玩、不同分辨率和性能验收。

## 五、公开仓库与内容来源

仓库用于协作，发布范围和商业发行计划未定。主线、人物、招式和对白以原创方案为准。正式素材应记录作者、来源、许可及署名方式。未经许可的游戏资源、原作文本、音乐、字体文件和个人存档均不提交。对外发行前另行核对题材、名称和各项素材的使用范围。
