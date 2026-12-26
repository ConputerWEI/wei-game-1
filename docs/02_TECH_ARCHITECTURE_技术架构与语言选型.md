# 技术架构与语言选型

[第二章《不许鸣的钟》已开放](16_武当山与守钟.md)。三汊驿结案后由舆图进入武当山，也可从章节选读直入。

**试玩版 0.4.0 · 序章至第二章 M02 武当试玩段**　Windows 10 / 11 x86_64 为目标平台。macOS arm64 导出预设用于本机联调。运行和构建命令见[项目首页](../README.md)。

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
│   ├── export_presets.cfg      Windows Desktop 和 macOS 导出预设
│   ├── core/                   游戏状态、事件桥接、加载和存档
│   ├── combat/                 战棋、集气时钟、指令与结算
│   ├── systems/                第一章状态、成长、装配、切磋与赠礼
│   ├── world/  ui/             场景、界面、战场与渲染
│   ├── audio/                  实际使用的声音与配乐
│   └── generated/data/         自动生成的运行时数据，不手改
├── data/                       原始 JSON、CSV 和 schemas/
├── art/                        独立美术样板与评审材料
├── tools/                      数据校验、复制与打包检查
├── tests/                      测试样例和预期结果
└── builds/                     本地导出包，不提交
```

1. 从仓库根目录运行 `python tools/sync_data.py`。脚本先校验 `data/` 的格式与交叉引用，再复制运行所需的表。
2. 启动和导出前，从校验通过的数据重建 `game/generated/data/` 与索引清单。排除 Schema、测试数据和旧版本残留。仅用索引查文件，确保编辑器和发行版读同一份数据。
3. Godot 从 `res://generated/data/` 读取运行内容。导出预设显式包含匹配的 `*.json`，在脱离源码目录的干净环境核对关卡、中文字体和全部 ID。[项目路径](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html) · [导出与资源过滤](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)
4. Windows 交付物为同目录下的 `JianghuQunxia.exe`、`JianghuQunxia.pck`、预设需要的运行库和说明文件，整体压缩分发。[Windows 导出与架构](https://docs.godotengine.org/zh-cn/stable/tutorials/export/exporting_for_windows.html)

十张内容表由 [DataLoader](../game/core/data_loader.gd) 一次读入。`index.json` 的 `schema_version` 为 1，索引的 `tables` 列出内容路径。索引版本和存档版本独立。缺表、空表或索引无效时回退到内置的基础数据。该回退只服务于早期流程，不能作为第一章验收环境。

| 表 | 用途 |
| --- | --- |
| `martial_arts`、`meridians` | 招式形状、距离、基础量与经脉节点 |
| `npcs`、`dialogues`、`quests` | 人物、序章对白、选船及交差奖励 |
| `maps`、`items` | 渡口尺寸、河道、出生格和物品名称 |
| [first_chapter](../data/first_chapter.json) | 第一章场所、对白、选项和目标 |
| [progression](../data/progression.json) | 剧情奖励、武学、装备部位、加成与升级阈值 |

## 三、场景与规则怎样接起来

Codex 主导集成，AA 仅在本机协助及独立复核。主场景为 `res://world/main.tscn`，单例为 `EventBus`、`DataLoader`、`GameState`、`BattleAudio`。水墨纸卷与朱砂菜单从[游戏状态](../game/core/game_state.gd)取数。青溪镇、竹林渡口和三汊驿均支持走近交互或鼠标点选。三汊驿收起叙述卷后开放移动。当前关卡接口与[序章演出需求](04_序章演出清单.md)对应如下。

| 操作 | 实际入口 | 结果与边界 |
| --- | --- | --- |
| 开局 | `reset_new_game()`、`get_dialogue_vars()` | `HERO_NAME` 固定为沈清尘，`player_name` 为只读属性。对白模板统一用此值 |
| 调查和对话 | `submit_scene_event(event_id, payload)` | 返回 `dialogue_ids`、`flags_delta`、`affection_delta`。场景还用 `get_scene_props()` 与 `props_updated` 重画物件 |
| 选船 | `choose_ferry_route(choice, tactic)` | 只在 `ambush_done` 接受 `rescue` 或 `ledger`。先写渡前档，失败则不进战。查过脚印时按选船结果自动挑篷或勾绳 |
| 切换模式 | `request_mode(mode_request)`、`request_mode_toggle()` | `TURN_BASED` 与 `REAL_TIME` 共用集气和梆声。指定相同模式不会反转 |
| 渡口结算 | `complete_ferry_battle(route, won)`、`request_turn_in()` | 胜后回镇交差，仅首次发奖。重复调用返回 `already_claimed` |
| 战前准备 | `hero_sheet()`、`equip_gear(id)`、`equip_art(slot, skill_id)` | 侠客页按部位穿卸，武学页两个槽为 0、1。重复选择另一格的招式会互换，未学不能装 |
| 经脉与队伍 | `unlock_meridian_node`、`reset_meridians`、`invite_companion`、`deploy_ally` | 当前只开放有实际加成的第一重。好感至少 80 可邀，已入队者可设为出战 |
| 进驿 | `enter_posthouse()` | 交差后继承本局。标题直入传 `rescue` 或 `ledger`，先重建预设，再进驿。预设不写渡前档 |
| 第一章行动 | `chapter_view()`、`chapter_action(id)` | 根据当页选项推进调查、委托和签字。进入 `post_battle` 前写独立自动档。胜利事件由战场提交 |
| 存读档 | `save_slot(slot_id)`、`load_slot(slot_id)` | 检查 `ok` 及 `error_code`。成功后按 `current_map` 重建场景，战斗中拒绝存档 |

标题的 `title_party()` 与读档共用只读的 `_read_slot()`。校验五个槽位，只预览有效快照的队列。开篇调查与救人结果保存在 `flags.bowl_clue`、`flags.umbrella_clue` 和 `flags.post_response`。保留 `flags.first_question` 兼容旧存档，新开局按验纸顺序接话。读档前不会写回磁盘。

序章主线依次为 `start → letter_received → inn_delivered → ambush_done → ferry_chosen → battle_won → reported`。首次交差给出互斥线索并开放三汊驿。舆图的“远行”只播放序章结语。进入三汊驿后保留 `reported`，由独立的 `chapter` 字典推进第一章，战斗状态以 `in_combat()` 为准。

[第一章规则](../game/systems/first_chapter.gd)检查路线、阶段、线索去重、未完成的过巷动作、战术、身份与三项回礼。重复调查或领取的选项不会再次提供。结案后允许折返做未完委托，保留原有章末选择。[成长规则](../game/systems/progression.gd)按已完成的事件和各项回礼推算总阅历与等级，再叠加装备和经脉。额外属性不写回基础值。武学装配遵循[独立规则](../game/systems/martial_loadout.gd)，主角的普攻、施针、心法与主动招式分开处理。

[三汊驿纪事](../game/systems/first_chapter.gd)从存档已有的 `clues`、`identity`、`finished` 与 `route` 还原。案末追查的疑点只在结案后出现。两条路线的结尾均须含一次 `{echo}`，导表时验证两种落款的替换长度。旧档无需新增字段。

舆图在常驻画布上打开。原场景暂停处理并锁定输入，关图时恢复原节点和原位置，跨地点才卸载场景。标题下预绘一次舆图，在独立的小视口中预建渡口和护车的静态布景。人物、战术和输入留到实际进战再初始化。[收图测试](../tests/map_return.gd)检查原地恢复与选择其他目的地。

### 同伴与切磋

- `GameState` 用 `observe_companion`、`begin_training`、`play_training_move`、`request_lesson` 连接[切磋逻辑](../game/systems/companion_training.gd)。六招之内比气血，架势耗尽会打断来招。回合过程只在当前对话保存，胜负不改变主线战场。
- `available_gifts` 与 `give_gift` 通过[赠礼逻辑](../game/systems/companion_gifts.gd)限制可送物品和次数。任务物品不作为普通礼物。陆铮收回枪后才可系红缨。每人首次收礼最多加 10 好感，总值不超过 100。
- 渡口同伴由路线决定。三汊驿调用 `deployed_ally()` 取队伍尾位，没有已入队同伴时沿用选船结果。队伍顺序随存档保留。

### 战斗时钟与计算

- [自动战术](../game/combat/auto_tactics.gd)只读棋盘，每次给出一个目标、招式或中间落脚点。战场统一处理格距、装备、追击与结束条件。移动先确定路径，再由演员逐格播放。途中点目标只缓冲最后一道指令，换招、待机、接管或重试均清除。自动状态只属于本场。
- [CombatController](../game/combat/combat_controller.gd) 处理同刻顺序、梆声和手动或自动操作。逻辑使用固定步长，集气范围 0 至 1000。渲染帧率和动画不决定行动顺序。回合模式仅冻结模拟时钟，菜单继续接收输入。即时模式每累积 40 毫秒最多推进 10 步，遇到行动者或梆声先处理事件。切换模式保留当前角色、集气与移动次数。[键鼠战斗检查](../tests/combat_review.gd)另覆盖误点、击退后追击范围和背击。相同输入、初始状态与随机种子应能重放同一结果。
- 通用伤害的试算值见[游戏策划案](01_GDD_游戏策划案.md)第三节。先算基础值，再乘方向、克制、破防、暴击和浮动，最后统一四舍五入并保底 1。例，攻击 40、倍率 1.5、防御 20 时基础为 47，无其他加成的背击为 61。序章教学中对阿九的固定伤害单列。
- 先测试越界、占格、同刻行动、切换、护送死亡与末刻破防，再接镜头和特效。使用[序章验收表](03_序章_雁回渡.md)的 F01 至 F08 作为共用检查清单。

### 主线演出

- [街景调度](../game/world/town_story.gd)以台词 ID 和句序触发。主角的碰撞体固定，剧情中独立的角色节点能出手，交还控制时对齐脚底。转入下一句先收束上一拍。F 走同一个结束函数，若驿站奖品尚未结算，由任务阶段保证只发一次。
- [根场景](../game/world/main.gd)在动作前留出无字时间，按句长自动续接，C 暂停续接。失焦暂停阅读计时。旧档中的问话、救法字段仍可读。新档顺序获得证词和验纸信息，沿用验纸标记让秦婆回应时辰。
- [渡口调度](../game/world/dock_director.gd)与战棋共用场景。选船时先保存，写入成功再锁输入演出。跳过和正常完成都只调一次进战。渡前档保存调查结果，重新选船会重算本场准备。三汊驿按章节数据里的单一行动自动接话，选择与调查不代答。

### 渡口与脱围战的实装范围

- [战斗计算](../game/combat/combat_math.gd)按目标朝向区分正、侧、背击。正斜角归侧击。按攻击前架势决定破防增伤，削架势独立结算。输入给定的暴击倍率与浮动，预览和结算可复用，不消耗随机数。
- 渡口使用招式表的基础伤害，朝向影响近战掉血。教学敌人破防直接退场，阿九固定受伤。克制、暴击、伤害浮动、高地和破防后继续受击按通用规则测试，当前教学关不随机触发。
- [战棋格](../game/combat/battle_grid.gd)用广度优先搜索标出全部可达格，用 A* 寻找一条最短路。两者共用四向邻格、占位和高度条件。同长路径按右、左、上、下入队。默认每步最多跨一级高度。单体、直线、扇形、十字、环周提供范围查询，直线和扇形按射线检查障碍。两战主要使用单体招式。横江拦检查正交直线上的第二格和中间阻挡。
- [战场场景](../game/world/qixi_bamboo.gd)复用集气、选格、战前装配与打击反馈。渡口为 4 声梆响，脱围战为 5 声，脱围战移除渡口河道，增加木车、轮销与战术目标。敌方参数、部分战场布局和美术表现仍在场景脚本内。
- [开篇验证](../tests/opening.gd)覆盖查碗、查脚印的四种组合、两种自动救法、跳过演出、旧存档与标题。 [自动战斗验证](../tests/auto_battle.gd)走真实按键、格心和按钮，验证中途接管和十二场基础配装自动战。
- [第一章规则测试](../tests/first_chapter.gd)与[试玩流程测试](../tests/chapter_demo.gd)覆盖章节状态和实际菜单、装配、战前档、战斗及结案。范围以当前脚本和实测记录为准。
- [规则测试](../tests/combat_rules.gd)与[渡口场景测试](../tests/ferry_scenarios.gd)均通过 `python tools/test_godot.py` 在临时项目执行。场景测试含击退、越界与绕行、两线、支线、模式和存档。具体实测批次见[交接记录](collab/HANDOFF_LOG.md)。

### 美术与性能

固定斜俯视镜头，低多边形桥廊与竹林，像素人物使用 `Sprite3D` 和最近邻过滤。先试 Forward+，测量雾、阴影和水面效果的开销。兼容性或帧时间不合格时，再用简化光照做兼容档验证。以 2560×1440 稳定 60 帧为目标，记录测试机型、分段分位数、长帧及加载开销。M2 联调中，窗口高 1440 时 3D 缓冲按 85% 绘制，UI 和输入沿用原画布。1080p 保持 1 倍。启动参数 `-- --native-world` 可对照原生渲染。

战斗先按既有规则结算。效果队列保存每击前的读数，弩箭与银针按投影距离计算飞行时间。命中才切换血条、飘字和音效。修车的逻辑计数与展示计数分开，落锤时才增加画面上的轮销数。受击只改精灵偏移，重试清空未命中读数。`tests/strike_presentation.gd` 覆盖每次命中前后及重试。

固定频率走查与帧时测量分开。用 `godot --path game --resolution 2560x1440 --disable-vsync --script "$PWD/tests/chapter_journey.gd" -- --frame-times` 记录新档到结案的真实帧间隔。保持窗口前台，可再加 `--ledger`。按地图拆段，切场首帧计入到达段。固定路径对照用包内 `-- --perf-probe`。均不等同于 GPU 独占耗时或 Windows 实测。

### 存档 v5

- 默认路径为 `user://saves/`。显式加 `-- --demo-test` 使用独立测试目录 `user://demo_test_010/`。临时测试工程另设随机项目名。
- 选船前写 `auto_pre_ferry`，选择脱围战术前的进度写 `auto_workshop`。手动档为 `slot_1`、`slot_2`，F5 与 F9 都针对前者。读战前档可重选，场内重试保留战术。
- 快照记录姓名、地图、序章进度、同伴、好感、物品、修为、经脉、已学武学、两个招式位、三件装备位置及 `chapter`。先写临时文件并回读解析，再备份原文件并重命名。读入时先校验完整快照，遇到更高版本拒绝读入及覆盖。
- v1 先补切磋、请教和赠礼标记以及符合进度的礼物。v2 迁至 v3 时统一姓名，保留已学招式，初始化招式位、装备位和空章节。按原完成记录补物品，经过驿站者补归帆。迁移在内存中进行，下次保存才写新格式。
- v4 迁到 v5 时增加武当案卷。没有上过武当的旧档保持空卷。
- v3 迁到 v4 时按已过战次补空的 `victory_notes`，不倒推命中。读取早期 v4 时允许缺少 `road_memories`，用空表补齐。关卡、见闻与已学武学互相校验，拒绝超前结果。地图途中路线、木人状态和计时不落盘。
- 听钟岭确认结局并返回官道时写 `auto_road`，不占用两份战前档或手动槽位。重访不再写入。读取后在舆图继续，存档列表标明留渡或开路。

## 四、交付与测试

| 阶段 | 必须能复现的结果 | 记录者 |
| --- | --- | --- |
| 工程与打包 | 主菜单启动，导出模板与编辑器版本匹配，十表和场景可从导出包读取 | Codex |
| 规则自测 | 数据校验和故障样例通过，战斗与存档可无界面测试 | Codex |
| 本机联调 | 两条路线都能进战、回镇、进驿、脱围、退出和读档。重试不会重复结算 | Codex 记录逻辑与画面，AA 可在本机协助复核 |
| Windows 实测 | 在没有源码、引擎和 Python 的环境解压运行，分别记录 Windows 10、11 的结果 | 小C 待命，节点到达时由用户转交测试单 |

验收时使用含中文和空格的路径，检查 1280×720、1920×1080、2560×1440，切窗、字体、键鼠、存档权限和重启。手柄热插拔放在手柄适配批次。记录提交号、系统、显卡、分辨率和失败步骤。只完成导出时标“已生成包，Windows 未验收”。

### 当前构建与旧版探针的边界

使用 `python tools/pack_windows.py` 在本机生成 `builds/codex/Yanhui-Win64.zip`，其中含独立资源包、引擎许可及 `README_Windows.txt`。macOS 预设在本地导出 arm64 的 `builds/codex/Jianghu.app`。宿主机启动 PCK、无界面测试、带窗口帧时和 Windows 原生运行分开记录。常规程序加 `-- --perf-probe` 测青溪走街、对白、转场与渡口战，不能推算三汊驿帧时。第一章还要单独检查室内移动、纸卷菜单、护车战与读档。

以下是早期序章的快速复测流程，覆盖范围限于序章。

另用 `python tools/windows_probe.py` 在副本中导出一次性验证版。探针和测试脚本只加入副本。每个验证版独立使用一个随机命名的 `wei_test_` 存档目录。构建时先在宿主机检查导出包并用该包启动两次，覆盖首次建档与跨进程读取。以实际运行系统和窗口标题区分宿主机结果和 Windows 结果。

在 Windows 上打开验证版的 `YanhuiQA.exe`，等候标题显示 `QA_PASS`、战斗 8/8、对白 8/8。城镇投影和输入输出 `town` 计数，切磋与赠礼显示 `training true`。关闭并重开后还需看到 `restart checked`。失败会写日志并非零退出。这一步检验两路手动档和渡前自动档的跨进程读取。保留常规包的独立键鼠试玩、不同分辨率和性能验收。

## 五、公开仓库与内容来源

仓库用于协作，发布范围和商业发行计划未定。主线、人物、招式和对白以原创方案为准。正式素材应记录作者、来源、许可及署名方式。未经许可的游戏资源、原作文本、音乐、字体文件和个人存档均不提交。对外发行前另行核对题材、名称和各项素材的使用范围。

## 0.3.6 调查与战斗衔接

- `FirstChapter` 通过证词集合决定可走路径。两份即可认席，孩子与厨娘可引出角门捷径。旧档缺省排除项为空。结案回访按原有落款选对白，不另存分支。画面标记、动作和日志跟随同一份可选项与实得证词。
- `posthouse.gd` 将驿馆、作坊、厨房、车马棚和纸扎铺分开绘制。单独的 `inn_life.gd`、`paper_lane.gd`、`stable_scene.gd` 处理背景、道具和过巷动作。图集说明见[室内](12_三汊驿场景图集.md)、[街道与道具](13_驿街道具图集.md)和[场内人物](14_驿街人物图集.md)。
- 进驿馆后在对白期间准备护车场地及演员，每帧至多一人。机位、战斗状态、出场队友和配装在开战时绑定。正常胜出后恢复之前的驿馆，重试和读盘清除旧场景。由 `map_return.gd` 验证折返、镜头、快速切换和菜单还控。
- 伏弩的青圈是可站入的格。放箭时读取站位，出招时记录击中材质，落点仅负责声画。复用八声部，保留 75 毫秒起手、远程飞行时间与 110 毫秒落销。战斗和切换提示选用 28 条 OpenAI Sound 原创拟音，本机剪辑、混合与电平调整后按单声道 48 kHz 16 位 PCM 导入，关闭裁切、归一化和循环。镇上过场继续用原有采样。使用 `tests/cart_guard.gd` 核对挡箭、托管接管、提前完成目标与残局清理。

## 0.3.7 山河行路

- [山河舆图](../game/world/world_map_mini.gd)用 1920×1080 逻辑画布绘制。运行时地图底图和题签独立，队伍沿[道路](../game/world/road_walk.gd)的折线行走。伙伴按走过的距离取点。三件见闻共用[路遇](../game/world/road_events.gd)的输入与绘制。事件未关闭前，底图不接收方向与快存。
- [夜渡](../game/world/night_opening.gd)负责一次性演出、雨声和短音的生命周期。跳过、读档和新档重入分开测试。木人演算复用正面打击公式，战后按[胜场笔记](../game/systems/victory_notes.gd)累计主角有效招式。
- [试玩与美术说明](15_山河行路与试招.md)列出输入、剧情、贴图、听钟窗口和人员分工。先用 `python tools/test_godot.py` 做隔离测试。测帧时分别执行以下命令，测试会创建临时存档并清理。固定帧演示和无渲染测试都不能用来声称性能达标。

```sh
godot --path game --resolution 2560x1440 --disable-vsync --max-fps 120 --script "$PWD/tests/road_walk.gd" -- --frame-times
godot --path game --resolution 2560x1440 --disable-vsync --max-fps 120 --script "$PWD/tests/chapter_journey.gd" -- --frame-times --ledger
```


## 0.4.0 武当与旧档

新增第十张表 `wudang.json`。WudangCase 保存已发生的证据、灯、支线和判决。第五版存档从第四版补空案卷，第三版先还原两笔胜场再升级。战斗不存中间棋局，入楼前另存 auto_tower。复练不覆盖该档。WudangBattle 管理七列四行的回合战，WudangHit 复用 CombatMath 方位和削架。手动、自动、预判共用同一算法。演出结束后归还输入。

舆图按路段更新路径，山路与地形单独缓存，地图打开时隐藏并暂停原场景。人物图层一次生成后复用。实机帧时使用导出包的 --frame-times 路线，固定步长截图不列入帧率。
