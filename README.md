# 江湖问道：群侠纪

**《雁回渡》序章开发测试版**　Windows 10 / 11 x86_64 为目标平台，个人非商用项目。

> 青溪沈清尘，昨夜三更，溺于雁回渡。<br>
> 陶掌柜读完讣帖，抬头看着来送信的沈清尘。

渡口只剩一条船。让医者带走受伤的信使，还是和游侠截住那本记着接应船户姓名、也印着父亲手印的渡账？这次选择会改变同行的人、战斗目标、回镇后见到的场景和下一站。

项目以《逸剑风云决》为美术与剧情处理的首要参考，借用《金庸群侠传》各派共处、追寻十四天书的背景，由原创人物侦破一桩渡船旧案。

## 目前可以玩什么

- 从青溪镇接信，去客栈、驿站和竹林，找秦婆选船。战后回镇向陶掌柜交差，再从舆图选择远行。可以读渡前自动档体验另一条路线。
- 守渡要护住阿九四声梆响，截账要抢在第四声梆响结算前击破押匣人的架势。采药、还枪会分别改变渡口对白。交差后再去找苏晚晴和陆铮，听听留在岸上的人做了什么。详见[试玩说明](tools/试玩说明.txt)。
- 用 WASD 或方向键走动，E 或空格交谈，鼠标选格、选招，Tab 切换模式。探索时 F5 快存，F9 快读。
- **当前画面为功能占位。** 正式样板拟从陶记客栈街做起，交信前后各一张，回镇时两种路线各一张。详见[美术与叙事方向](docs/05_美术与叙事方向.md)。

已在 macOS 做隔离测试和 Windows 交叉导出。Windows 实机验收仍待进行。现在还枪即学“横江拦”，切磋、请教、送礼、完整武学与装备系统仍在计划中。后续八章目前只有剧情提案。

## 策划与故事

| 内容 | 阅读入口 |
| --- | --- |
| 玩法、角色、美术提案与制作范围 | [策划案 v0.3](docs/01_GDD_游戏策划案.md) · [早期六页概览 v0.2](output/pdf/江湖问道-群侠纪-游戏策划案-v0.2.pdf) |
| 序章两条路线 | [关卡与验收](docs/03_序章_雁回渡.md) · [场景演出清单](docs/04_序章演出清单.md) |
| 序章之后的八章主线、七地二十一事、四位伙伴与四个结局方向 | **[全篇故事与支线 PDF · 28 页，含剧透](output/pdf/江湖问道-群侠纪-全篇故事与支线-v0.3.pdf)** · [在线分章阅读](docs/story/README.md) |
| 行程、年龄、跨章状态与结局条件 | [剧情连续性与验收](docs/story/continuity.md) |
| 引擎、语言、数据和场景接口 | [技术方案](docs/02_TECH_ARCHITECTURE_技术架构与语言选型.md) |

## 从源码运行

使用 Godot 4.8-stable 标准版和带静态类型标注的 GDScript。游戏内容维护在 `data/`，Python 3.9 或更高版本用于校验、同步和打包。以下命令从仓库根目录执行，假定 Python 与 Godot 在 PATH 中。

```sh
python -m pip install -r tools/requirements.txt
python tools/sync_data.py
godot --headless --path game --editor --quit
godot --path game
```

也可在同步后用 Godot 编辑器导入 `game/project.godot`，按 F5。修改 JSON 后重新同步。请勿手改 `game/generated/data/`。

### 验证与 Windows 构建

```sh
python -m pytest -q
python tools/test_godot.py
python tools/pack_windows.py
```

如果 Godot 未加入 PATH，为测试和打包脚本设置 `GODOT` 环境变量，指向可执行文件。测试脚本会建立隔离的临时工程，避免写入玩家存档。构建需安装同版本的 Windows x86_64 导出模板。

最后一条命令重新同步数据并生成 `builds/codex/Yanhui-Win64.zip`，检查程序架构，独立读取打包场景与七张表，再用构建机的 Godot 启动资源包。测试包未签名，仅在本地生成。玩家完整解压后运行 `JianghuQunxia.exe`，同目录须保留 `JianghuQunxia.pck`。

## 开发分工

**Codex 主导开发和集成**，负责剧情、规则、数据、测试与构建。**Antigravity 参与工程和场景制作，独立复核并直接向用户汇报。** [首轮监督记录](docs/collab/ANTIGRAVITY_REPORT.md)保留检查当时的结论，后续修复和复测看交接日志。

每次开工先读[协作规则](AGENTS.md)、[任务看板](docs/collab/SYNC_BOARD.md)、[交接日志](docs/collab/HANDOFF_LOG.md)与[决策记录](docs/collab/DECISIONS.md)。在看板登记负责路径，交接时记录验证范围并释放文件锁。共享工作区实时可见，GitHub 保留已推送的版本。
