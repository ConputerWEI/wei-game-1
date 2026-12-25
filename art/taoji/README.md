# 陶记客栈街 · 独立样板

用 Godot 4.8 打开本目录。默认是 960×540 轻量街景，空格重播，1 至 4 看送信、碎碗、守渡返城和截账返城。固定镜头展示叙事；主游戏仍用实时三维地图。两边的角色与道具来自同一份原稿。

从仓库根目录运行以下命令。

```sh
godot --headless --path art/taoji --import
godot --path art/taoji
godot --path art/taoji --resolution 1280x720 --disable-vsync --max-fps 120 --fixed-fps 20 --script res://review_pixel/bench.gd
godot --path art/taoji --resolution 1280x720 --disable-vsync --max-fps 120 --fixed-fps 20 --script res://review_pixel/bench.gd -- --detail
```

基准预热 35 帧再采集 240 帧。`--fixed-fps` 只给动作统一的时间步长，性能由实际时钟采样。`--detail` 保留先前高细节样板用于对照。两者均不随试玩包发布。实际玩法见[主工程测试单](../../docs/collab/XIAOC.md)。

- `review_pixel/street.tscn` 用 `street.png` 烘好的远景、街道与建筑，单独绘制招牌、河面、人物、伞和碗。`-- --batch=<绝对目录>` 输出四张静帧。
- `scenes/taoji_street.tscn` 为 AA 的原始三维街道，`review/review.tscn` 为高细节对照。调整机位后可以运行 `godot --path art/taoji --resolution 480x270 res://review_pixel/bake.tscn` 重烘背景。
- 更改图集或道具后先执行 `godot --headless --path art/taoji --script ../taoji_lite/export.gd`，再分别重新导入两个工程。图集每格 128×80，按 8×8 排列。前 20 格为主要人物与基础姿态，随后是行走、停步、递信与同伴动作。帧序见主工程的 `hd2d_actor.gd`。
- 建筑、材质、像素道具与演出为本项目脚本制作。图集与高细节对照中的人物、装饰使用内置 ImageGen 按本项目设定生成，原稿与运行图集分离。战斗短音效使用 Sound 生成的独立拟音，剪切、调速、混合与淡出后，以五个 24 kHz 单声道 WAV 资源随主工程分发。主工程立绘与街景使用本项目生成的原创图集，表情、眨眼在游戏中按台词切换。渡船用脚本建立静态网格。使用 Sound 生成原创青溪镇配乐，剪辑循环后以 Ogg Vorbis 分发。未使用参考游戏资产。
