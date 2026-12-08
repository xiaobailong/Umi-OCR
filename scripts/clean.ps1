<#
.SYNOPSIS
    Umi-OCR 清理脚本（Windows）

.DESCRIPTION
    清理 scripts\build.ps1 / scripts\release-gh.ps1 在构建、打包、运行过程中
    产生的全部文件，把仓库恢复到"只有源码"的干净状态。

    清理范围：
      dist\                     构建产物
      build-cache\              下载缓存与解压临时目录
      项目根\Umi-OCR_*_custom_*.7z  由 release-gh.ps1 生成的发布包
      UmiOCR-data\runtime\      Python 运行环境（构建时复制）
      UmiOCR-data\site-packages*\ PySide2 等第三方库（构建时复制）
      UmiOCR-data\lib\          运行库（构建时复制）
      UmiOCR-data\plugins\      OCR 引擎插件（构建时下载）
      UmiOCR-data\logs\         运行日志
      UmiOCR-data\temp\  temp_doc\  运行时临时文件
      UmiOCR-data\.settings / .pre_settings / themes.json  运行期配置
      UmiOCR-data\i18n\_\       i18n 编译产物
      各处 __pycache__\         Python 字节码缓存
      仓库根 *.log / *.tmp / *.bak

    不会删除任何源码文件（py_src、qt_res、i18n、about.json、main.py、scripts 等）。

.PARAMETER KeepCache
    保留 build-cache\（只清理 dist 与运行期文件），下次构建可免下载。

.PARAMETER DryRun
    只列出将要删除的内容与占用空间，不实际删除。

.PARAMETER Force
    跳过确认提示，直接删除。

.EXAMPLE
    .\scripts\clean.ps1
    .\scripts\clean.ps1 -DryRun
    .\scripts\clean.ps1 -KeepCache -Force
#>

param(
    [switch]$KeepCache,
    [switch]$DryRun,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Root = Split-Path $PSScriptRoot -Parent   # 仓库根目录

function Write-Step($msg) {
    Write-Host ""
    Write-Host "==> $msg" -ForegroundColor Cyan
}
function Write-Ok($msg) {
    Write-Host "    [OK] $msg" -ForegroundColor Green
}
function Get-DirSizeMB($path) {
    if (-not (Test-Path $path)) { return 0 }
    $sum = (Get-ChildItem $path -Recurse -File -Force -ErrorAction SilentlyContinue |
            Measure-Object Length -Sum).Sum
    if (-not $sum) { return 0 }
    return [math]::Round($sum / 1MB, 1)
}

# ============================ 1. 结束占用产物的进程 ============================
Write-Step "检查运行中的产物进程"
$running = @(Get-CimInstance Win32_Process -Filter "Name='Umi-OCR.exe'" -ErrorAction SilentlyContinue |
             Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($Root, 'OrdinalIgnoreCase') })
if ($running.Count -gt 0) {
    foreach ($p in $running) {
        Write-Host "    结束进程：$($p.ProcessId)  $($p.ExecutablePath)"
        if (-not $DryRun) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
    }
    if (-not $DryRun) { Start-Sleep -Milliseconds 500 }
} else {
    Write-Ok "没有正在运行的产物进程"
}

# ============================ 2. 收集待清理目标 ============================
Write-Step "收集构建产物"

$targets = [System.Collections.Generic.List[string]]::new()
$targets.Add((Join-Path $Root 'dist'))
if (-not $KeepCache) {
    $targets.Add((Join-Path $Root 'build-cache'))
}

# 运行环境与运行期文件（只在仓库根确实存在时才处理）
$runtimeItems = @(
    'UmiOCR-data/runtime',
    'UmiOCR-data/lib',
    'UmiOCR-data/plugins',
    'UmiOCR-data/logs',
    'UmiOCR-data/temp',
    'UmiOCR-data/temp_doc',
    'UmiOCR-data/i18n/_',
    'UmiOCR-data/.settings',
    'UmiOCR-data/.pre_settings',
    'UmiOCR-data/themes.json'
)
foreach ($rel in $runtimeItems) {
    $p = Join-Path $Root $rel
    if (Test-Path $p) { $targets.Add($p) }
}
# site-packages 可能有多个（site-packages、site-packages.bak 等）
Get-ChildItem (Join-Path $Root 'UmiOCR-data') -Directory -Filter 'site-packages*' -ErrorAction SilentlyContinue |
    ForEach-Object { $targets.Add($_.FullName) }
# __pycache__
Get-ChildItem $Root -Recurse -Directory -Filter '__pycache__' -Force -ErrorAction SilentlyContinue |
    ForEach-Object { $targets.Add($_.FullName) }
# 项目根目录的发布包（release-gh.ps1 生成）
Get-ChildItem $Root -File -Force -Filter 'Umi-OCR_*_custom_*.7z' -ErrorAction SilentlyContinue |
    ForEach-Object { $targets.Add($_.FullName) }
# 仓库根的构建中间文件
Get-ChildItem $Root -File -Force -Include '*.log', '*.tmp', '*.bak' -ErrorAction SilentlyContinue |
    ForEach-Object { $targets.Add($_.FullName) }

# 去重 + 安全校验：必须是 $Root 下的子路径，且不能是 $Root 本身或源码目录
$rootFull = [System.IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'
$protected = @('UmiOCR-data\py_src', 'UmiOCR-data\qt_res', 'UmiOCR-data\i18n\zh_CN', 'scripts', '.git', '.github')
$final = [System.Collections.Generic.List[string]]::new()
foreach ($t in ($targets | Select-Object -Unique)) {
    $full = [System.IO.Path]::GetFullPath($t)
    if (-not $full.StartsWith($rootFull, 'OrdinalIgnoreCase')) {
        Write-Host "    [跳过] 不在仓库内：$full" -ForegroundColor Yellow
        continue
    }
    $isProtected = $false
    foreach ($pd in $protected) {
        $pdFull = [System.IO.Path]::GetFullPath((Join-Path $Root $pd))
        if ($full.Equals($pdFull, 'OrdinalIgnoreCase') -or $full.StartsWith($pdFull + '\', 'OrdinalIgnoreCase')) {
            $isProtected = $true
            break
        }
    }
    if ($isProtected) {
        Write-Host "    [跳过] 受保护路径：$full" -ForegroundColor Yellow
        continue
    }
    # 已被前面收集的父目录覆盖（如 dist 下的 __pycache__），无需重复处理
    $covered = $false
    foreach ($kept in $final) {
        if ($full.StartsWith($kept.TrimEnd('\') + '\', 'OrdinalIgnoreCase')) { $covered = $true; break }
    }
    if ($covered) { continue }
    $final.Add($full)
}

if ($final.Count -eq 0) {
    Write-Step "没有需要清理的内容"
    Write-Host "    仓库已经是干净状态。" -ForegroundColor Green
    Write-Host ""
    exit 0
}

# ============================ 3. 汇总并确认 ============================
$totalMB = 0
foreach ($t in $final) {
    $mb = 0
    if (Test-Path $t -PathType Container) { $mb = Get-DirSizeMB $t }
    elseif (Test-Path $t -PathType Leaf) { $mb = [math]::Round((Get-Item $t).Length / 1MB, 2) }
    $totalMB += $mb
    $rel = $t.Substring($rootFull.Length)
    Write-Host ("    {0,-45} {1,8} MB" -f $rel, $mb)
}
Write-Host ("    合计：{0} 项，{1} MB" -f $final.Count, [math]::Round($totalMB, 1)) -ForegroundColor Yellow

if ($DryRun) {
    Write-Step "预览模式，未删除任何文件"
    Write-Host "    去掉 -DryRun 即可执行清理。" -ForegroundColor Yellow
    Write-Host ""
    exit 0
}

if (-not $Force) {
    Write-Host ""
    $answer = Read-Host "确认删除以上内容？(y/N)"
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host "已取消。" -ForegroundColor Yellow
        exit 0
    }
}

# ============================ 4. 执行清理 ============================
Write-Step "执行清理"
$failed = @()
foreach ($t in $final) {
    $rel = $t.Substring($rootFull.Length)
    # 父目录（如 dist）已被删除时，其子项无需再处理
    if (-not (Test-Path $t)) { continue }
    try {
        if (Test-Path $t -PathType Container) {
            Remove-Item $t -Recurse -Force -ErrorAction Stop
        } elseif (Test-Path $t -PathType Leaf) {
            Remove-Item $t -Force -ErrorAction Stop
        }
        Write-Ok "已删除 $rel"
    } catch {
        Write-Host "    [失败] $rel ：$($_.Exception.Message)" -ForegroundColor Red
        $failed += $rel
    }
}

# ============================ 5. 结果 ============================
Write-Step "清理完成"
$remainMB = 0
foreach ($p in @((Join-Path $Root 'dist'), (Join-Path $Root 'build-cache'))) {
    $remainMB += Get-DirSizeMB $p
}
Write-Host ("    已释放约 {0} MB，剩余产物 {1} MB" -f [math]::Round($totalMB - $remainMB, 1), [math]::Round($remainMB, 1))
if ($failed.Count -gt 0) {
    Write-Host ("    有 {0} 项未能删除（可能被占用）：{1}" -f $failed.Count, ($failed -join '、')) -ForegroundColor Yellow
    Write-Host "    关闭相关程序后重试即可。" -ForegroundColor Yellow
}
Write-Host ""
