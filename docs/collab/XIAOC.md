# 小C · Windows 实机测试

只测试，不改源码、不提交、不推送、不开 UU。使用同一个 PowerShell 窗口，优先走 A。源码环境缺失或无法快进时，告诉用户具体卡点，拿到本轮试玩包后走 B。两条路径都接着跑 C。

## A · 已拉取的 GitHub 仓库

在仓库根目录运行。使用已有 Python 3.9+（含 jsonschema）和 Godot 4.8。先用 `python -B -c "import jsonschema"` 确认依赖。若 Godot 不在 PATH，把 `$app` 换成现有 4.8 可执行文件的完整路径。只在临时副本导入资源，不用导出模板。

```powershell
$ErrorActionPreference = 'Stop'
if ((git branch --show-current) -ne 'main' -or (git status --porcelain)) { throw '需要干净的 main，保留现场' }
git pull --ff-only origin main
if ($LASTEXITCODE -ne 0 -or (git rev-parse HEAD) -ne (git rev-parse origin/main)) { throw '无法快进到 origin/main' }
git rev-parse --short HEAD
$app = (Get-Command godot -CommandType Application).Source
$work = Join-Path $env:TEMP ('wei_perf_' + [guid]::NewGuid().ToString('N'))
$project = @('--path','game')
python -B -c "import shutil,sys; from pathlib import Path; from tools.sync_data import sync; g=Path(sys.argv[1])/'game'; shutil.copytree('game',g,ignore=shutil.ignore_patterns('.godot','generated')); sync(target=g/'generated'/'data')" $work
if ($LASTEXITCODE -ne 0) { throw '同步数据失败' }
$import = Start-Process $app -WorkingDirectory $work -ArgumentList '--headless --path game --import' -Wait -PassThru
if ($import.ExitCode -ne 0) { throw '资源导入失败' }
```

## B · 用户提供的本轮试玩包

在 `Yanhui-Win64.zip` 所在目录运行。保留同目录的游戏数据文件。记录包版本，无法确认时标为未知。

```powershell
$ErrorActionPreference = 'Stop'
$work = Join-Path $env:TEMP ('wei_perf_' + [guid]::NewGuid().ToString('N'))
Expand-Archive -LiteralPath .\Yanhui-Win64.zip -DestinationPath $work
$app = (Get-ChildItem $work -Recurse -File -Filter JianghuQunxia.exe | Select-Object -First 1).FullName
if (!$app) { throw '包内缺少 JianghuQunxia.exe' }
$work = Split-Path $app
$project = @()
```

## C · 四轮窗口测试

接电，保持窗口在前台，关闭录屏和额外负载。每轮约 35 秒，探针自行退出，不要操作游戏。前两轮关闭垂直同步并限帧 120，后两轮保留项目默认设置。探针跳过选船自动存档。

```powershell
foreach ($mode in 'off120','default') {
    $pace = @()
    if ($mode -eq 'off120') { $pace = @('--disable-vsync','--max-fps','120') }
    foreach ($size in '1280x720','1920x1080') {
        $log = Join-Path $work "$mode-$size.log"
        $opts = @('--windowed','--resolution',$size) + $pace + @('--log-file',('"{0}"' -f $log)) + $project + @('--','--perf-probe')
        $p = Start-Process $app -WorkingDirectory $work -ArgumentList $opts -PassThru
        if (!$p.WaitForExit(90000)) { throw '探针超时，手动关闭该测试窗口，检查版本' }
        "$mode $size exit=$($p.ExitCode)"
        $rows = Get-Content -LiteralPath $log -Encoding UTF8 | Where-Object { $_ -match '^PERF_' }
        $rows
        if ($p.ExitCode -ne 0 -or $rows -notcontains 'PERF_PROBE_PASS') { throw '本轮未通过，请记录失败阶段' }
    }
}
```

## 手测和简报

去掉探针后，普通模式会使用正式玩家存档。仅当确认没有个人存档时才选船或保存。有旧档则留在镇上测试并注明未测内容。

```powershell
Start-Process $app -WorkingDirectory $work -ArgumentList (@('--windowed','--resolution','1280x720') + $project) -Wait
```

- 只汇报版本、Windows 版本、CPU/GPU 型号、刷新率、实际窗口尺寸和结果。不要上传日志、截图或个人信息，省略用户名、设备名和本机路径。
- 每轮分列青溪镇走动、客栈对白、守渡和截账追击的平均 FPS、平均帧时、P95、P99、超过 16.67／33.33 毫秒的帧数与总帧数。进镇、入战和切换路线三次转场单列首帧和最大耗时。标注肉眼卡顿的位置。
- 对比同分辨率的两种设置，说明哪些段低于 60 FPS、哪些段平均达标但仍有长帧。默认同步下偶尔略过 16.67 毫秒不等于明显掉帧。短测不能证明全程稳定 60，也不能单凭帧时断言是显卡瓶颈。
- 手测 WASD、E／空格推进对白、点击走格和出招、Tab 切换。听辨出招、受击、追击破防、挡箭和施针是否与画面同步，有无漏响、重响或爆音。
- 帧时探针、手测和独立 QA 分开记录。仅在本版确实运行独立验证并看到 `QA_PASS` 时报告 QA 通过。缺少验证包、没听到相关招式、未手测的项目都写明未测及原因。
