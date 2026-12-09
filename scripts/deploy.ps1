<#
.SYNOPSIS
    Umi-OCR 一键部署脚本（Windows）

.DESCRIPTION
    把构建产物或已打好的 7z 发布包部署到日常使用的安装目录，
    并自动迁移个性化配置（主题、界面缩放、快捷键、OCR 参数等），
    保证配置文件在新包里继续生效。

    默认部署目标：
        D:\Tools\DailyToolSoftware\OCR\Umi-OCR_Paddle

    自动处理：
      1. 结束目标目录内正在运行的程序与 OCR 引擎进程
      2. 备份目标目录现有的配置文件（可回滚），并清理历史备份（默认只保留最新 1 个）
      3. 覆盖部署程序本体，但保留 .settings / .pre_settings / themes.json
      4. 插件目录名与配置里的 ocr.api 对齐（否则插件参数会失效）
      5. 校验版本与关键配置项，输出结果

.PARAMETER Target
    部署目标目录，默认 D:\Tools\DailyToolSoftware\OCR\Umi-OCR_Paddle

.PARAMETER Package
    指定要部署的 7z 包路径；不指定时优先使用 dist\Umi-OCR 目录，
    没有则使用项目根目录下最新的 Umi-OCR_*_custom_*.7z 包。

.PARAMETER Force
    跳过确认提示，直接部署。

.PARAMETER KeepBackup
    配置备份保留数量，默认 1（只保留最新一次部署的备份，
    更早的 *_config_backup_* 目录会被自动清理）。

.EXAMPLE
    .\scripts\deploy.ps1
    .\scripts\deploy.ps1 -Force
    .\scripts\deploy.ps1 -Package .\Umi-OCR_Paddle_v2.1.8_custom_20261208.7z
    .\scripts\deploy.ps1 -Target 'D:\Other\Umi-OCR'
#>

param(
    [string]$Target = 'D:\Tools\DailyToolSoftware\OCR\Umi-OCR_Paddle',
    [string]$Package = '',
    [int]$KeepBackup = 1,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

if ($KeepBackup -lt 1) { $KeepBackup = 1 }

$Root    = Split-Path $PSScriptRoot -Parent
$DistApp = Join-Path $Root 'dist\Umi-OCR'
$dataDir = Join-Path $Target 'UmiOCR-data'

function Write-Step($msg) {
    Write-Host ""
    Write-Host "==> $msg" -ForegroundColor Cyan
}
function Write-Ok($msg) {
    Write-Host "    [OK] $msg" -ForegroundColor Green
}

$tempExtract = $null
try {
    # ============================ 1. 确定部署源 ============================
    Write-Step "确定部署源"
    $source = $null
    if ($Package) {
        if (-not (Test-Path $Package)) { throw "指定的包不存在：$Package" }
        Write-Host "    使用指定包：$Package"
    } elseif (Test-Path (Join-Path $DistApp 'Umi-OCR.exe')) {
        $source = $DistApp
        Write-Ok "使用构建目录：$source"
    } else {
        $latest = Get-ChildItem $Root -File -Filter 'Umi-OCR_*_custom_*.7z' -ErrorAction SilentlyContinue |
                  Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $latest) {
            throw "既没有 dist\Umi-OCR，也没有发布包。请先运行 scripts\build.ps1"
        }
        $Package = $latest.FullName
        Write-Host "    使用最新发布包：$($latest.Name)"
    }

    if (-not $source) {
        # 解压 7z 包到临时目录
        $7zr = Join-Path $DistApp 'dev-tools/7z/7zr.exe'
        if (-not (Test-Path $7zr)) {
            $cached = Get-ChildItem (Join-Path $Root 'build-cache') -Recurse -Filter '7zr.exe' -ErrorAction SilentlyContinue |
                      Select-Object -First 1
            if ($cached) { $7zr = $cached.FullName }
        }
        if (-not (Test-Path $7zr)) {
            throw "未找到 7zr.exe，无法解压发布包。请先运行 scripts\build.ps1 生成运行环境。"
        }
        $tempExtract = Join-Path $env:TEMP ("umi_deploy_{0}" -f [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tempExtract -Force | Out-Null
        & $7zr x $Package "-o$tempExtract" -y | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "解压失败：$Package" }
        $source = Join-Path $tempExtract 'Umi-OCR'
        if (-not (Test-Path (Join-Path $source 'Umi-OCR.exe'))) {
            # 兼容包内没有外层目录的情况
            $sub = Get-ChildItem $tempExtract -Directory | Select-Object -First 1
            if ($sub -and (Test-Path (Join-Path $sub.FullName 'Umi-OCR.exe'))) { $source = $sub.FullName }
            else { throw "发布包结构异常，未找到 Umi-OCR.exe" }
        }
        Write-Ok "已解压到临时目录"
    }

    $srcData = Join-Path $source 'UmiOCR-data'
    $srcAbout = Join-Path $srcData 'about.json'
    $newVer = '未知'
    if (Test-Path $srcAbout) {
        $j = Get-Content $srcAbout -Raw -Encoding UTF8 | ConvertFrom-Json
        $newVer = "$($j.version.major).$($j.version.minor).$($j.version.patch)"
    }
    $sizeMB = [math]::Round(((Get-ChildItem $source -Recurse -File -Force | Measure-Object Length -Sum).Sum / 1MB), 1)
    Write-Ok "待部署版本：$newVer（$sizeMB MB）"

    # ============================ 2. 检查目标 ============================
    Write-Step "检查部署目标"
    if (-not (Test-Path $Target)) { throw "目标目录不存在：$Target`n如需全新安装，请先创建该目录。" }
    $oldVer = '无'
    $oldAbout = Join-Path $dataDir 'about.json'
    if (Test-Path $oldAbout) {
        $oj = Get-Content $oldAbout -Raw -Encoding UTF8 | ConvertFrom-Json
        $oldVer = "$($oj.version.major).$($oj.version.minor).$($oj.version.patch)"
    }
    Write-Ok "目标目录：$Target（当前版本 $oldVer）"

    # 统计将保留的配置文件
    $cfgFiles = @('.settings', '.pre_settings', 'themes.json')
    $foundCfg = @()
    foreach ($f in $cfgFiles) {
        if (Test-Path (Join-Path $dataDir $f)) { $foundCfg += $f }
    }
    if ($foundCfg.Count -gt 0) {
        Write-Ok ("检测到个性化配置：" + ($foundCfg -join '、') + "（部署后保留）")
    } else {
        Write-Host "    未检测到个性化配置，将使用程序默认设置。" -ForegroundColor Yellow
    }

    if (-not $Force) {
        Write-Host ""
        Write-Host "    即将把 $newVer 部署到 $Target" -ForegroundColor Yellow
        $answer = Read-Host "    确认继续？(y/N)"
        if ($answer -notmatch '^(y|yes)$') {
            Write-Host "    已取消。" -ForegroundColor Yellow
            Write-Host ""
            exit 0
        }
    }

    # ============================ 3. 结束占用进程 ============================
    Write-Step "结束目标目录内运行的实例"
    $procs = @(Get-CimInstance Win32_Process -Filter "Name='Umi-OCR.exe' OR Name='PaddleOCR-json.exe' OR Name='RapidOCR-json.exe'" -ErrorAction SilentlyContinue |
               Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($Target, 'OrdinalIgnoreCase') })
    if ($procs.Count -eq 0) {
        Write-Ok "没有正在运行的实例"
    } else {
        foreach ($p in $procs) {
            Write-Host "    结束 PID=$($p.ProcessId)  $($p.Name)"
            Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
        }
        Start-Sleep -Seconds 2
        Write-Ok "已结束 $($procs.Count) 个进程"
    }

    # ============================ 4. 备份配置 ============================
    Write-Step "备份个性化配置"
    $cfgBak = Join-Path (Split-Path $Target -Parent) ("{0}_config_backup_{1}" -f (Split-Path $Target -Leaf), (Get-Date -Format 'yyyyMMdd_HHmmss'))
    New-Item -ItemType Directory -Path $cfgBak -Force | Out-Null
    foreach ($f in $cfgFiles) {
        $p = Join-Path $dataDir $f
        if (Test-Path $p) {
            Copy-Item $p (Join-Path $cfgBak $f) -Force
            Write-Ok "备份 $f"
        }
    }
    Write-Ok "配置备份目录：$cfgBak"

    # 清理历史备份，只保留最近 $KeepBackup 个
    $bakParent = Split-Path $Target -Parent
    $bakPrefix = '{0}_config_backup_' -f (Split-Path $Target -Leaf)
    $allBaks = @(Get-ChildItem $bakParent -Directory -Filter "$bakPrefix*" -ErrorAction SilentlyContinue |
                 Sort-Object LastWriteTime -Descending)
    if ($allBaks.Count -gt $KeepBackup) {
        $allBaks | Select-Object -Skip $KeepBackup | ForEach-Object {
            try {
                Remove-Item $_.FullName -Recurse -Force -ErrorAction Stop
                Write-Host "    清理历史备份：$($_.Name)"
            } catch {
                Write-Host "    [警告] 历史备份删除失败：$($_.Name) - $($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
        Write-Ok "历史备份已清理（保留最近 $KeepBackup 个）"
    }

    # ============================ 5. 部署 ============================
    Write-Step "部署程序本体"
    & robocopy $source $Target /E /NFL /NDL /NJH /NJS /NP `
        /XF '.settings' '.pre_settings' 'themes.json' `
        /XD 'logs' 'temp' 'temp_doc' | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "部署失败（robocopy $LASTEXITCODE）" }
    Write-Ok "程序本体已部署（配置与日志未覆盖）"

    # ============================ 6. 插件目录对齐配置 ============================
    Write-Step "对齐插件目录与配置"
    $settingsPath = Join-Path $dataDir '.settings'
    $pluginRoot = Join-Path $dataDir 'plugins'
    if ((Test-Path $settingsPath) -and (Test-Path $pluginRoot)) {
        $apiMatch = [regex]::Match((Get-Content $settingsPath -Raw -Encoding UTF8), '(?m)^ocr\.api=(.+?)\s*$')
        if ($apiMatch.Success) {
            $api = $apiMatch.Groups[1].Value.Trim()
            $exactDir = Join-Path $pluginRoot $api
            $newerDir = Get-ChildItem $pluginRoot -Directory -ErrorAction SilentlyContinue |
                        Where-Object { $_.Name -like "$api*" -and $_.Name -ne $api } |
                        Select-Object -First 1
            if ($newerDir) {
                if (Test-Path $exactDir) {
                    try { Remove-Item $exactDir -Recurse -Force -ErrorAction Stop }
                    catch { Write-Host "    [警告] 旧插件目录删除失败：$($_.Exception.Message)" -ForegroundColor Yellow }
                }
                if (-not (Test-Path $exactDir)) {
                    Rename-Item -Path $newerDir.FullName -NewName $api
                    Write-Ok "插件目录已对齐：$($newerDir.Name) -> $api"
                }
            } elseif (Test-Path $exactDir) {
                Write-Ok "插件目录已匹配：$api"
            } else {
                Write-Host "    [警告] 配置的插件 $api 在包内不存在，请检查" -ForegroundColor Yellow
            }
        }
    }

    # ============================ 7. 校验 ============================
    Write-Step "校验部署结果"
    $checks = @{
        'Umi-OCR.exe'        = Join-Path $Target 'Umi-OCR.exe'
        'main.py'            = Join-Path $dataDir 'main.py'
        'runtime\python.exe' = Join-Path $dataDir 'runtime\python.exe'
        'PySide2'            = Join-Path $dataDir 'site-packages\PySide2'
        'about.json'         = Join-Path $dataDir 'about.json'
    }
    $bad = @()
    foreach ($k in $checks.Keys) {
        if (Test-Path $checks[$k]) { Write-Ok $k } else { Write-Host "    [缺失] $k" -ForegroundColor Red; $bad += $k }
    }
    if ($bad.Count -gt 0) { throw "部署不完整：$($bad -join '、')" }

    $j2 = Get-Content (Join-Path $dataDir 'about.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-Ok ("部署后版本：" + $j2.version.major + "." + $j2.version.minor + "." + $j2.version.patch)

    # 关键配置项确认生效
    if (Test-Path $settingsPath) {
        $s = Get-Content $settingsPath -Raw -Encoding UTF8
        $keys = @('ui.theme', 'ui.scale', 'window.startupInvisible', 'server.port', 'ocr.api', 'hotkey.screenshot')
        foreach ($k in $keys) {
            $m = [regex]::Match($s, "(?m)^$([regex]::Escape($k))=(.*)$")
            if ($m.Success) { Write-Ok ("配置生效 {0} = {1}" -f $k, $m.Groups[1].Value.Trim()) }
        }
    }

    Write-Step "部署完成"
    Write-Host "    程序目录：$Target"
    Write-Host "    可执行文件：$(Join-Path $Target 'Umi-OCR.exe')"
    Write-Host "    配置备份：$cfgBak" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "    双击 Umi-OCR.exe 启动，或运行以下命令：" -ForegroundColor Yellow
    Write-Host "    Start-Process '$(Join-Path $Target 'Umi-OCR.exe')' -WorkingDirectory '$Target'"
    Write-Host ""
}
finally {
    if ($tempExtract -and (Test-Path $tempExtract)) {
        Remove-Item $tempExtract -Recurse -Force -ErrorAction SilentlyContinue
    }
}
