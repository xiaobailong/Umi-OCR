<#
.SYNOPSIS
    Umi-OCR 打包并推送 GitHub Release（Windows）

.DESCRIPTION
    把 scripts\build.ps1 产出的 dist\Umi-OCR 目录压缩成 7z 包，
    再用 gh CLI 上传到 GitHub 仓库的 Release。

    前置条件：
      1. 已执行 scripts\build.ps1，存在 dist\Umi-OCR\Umi-OCR.exe
      2. 已安装并登录 gh CLI（gh auth login）
      3. 网络可访问 github.com（国内建议带 -Proxy）

.PARAMETER Tag
    Release 标签，默认 v<版本号>-custom.<日期>，如 v2.1.5-custom.20261208。

.PARAMETER Title
    Release 标题，默认 "Umi-OCR v<版本号> 自定义构建 <日期>"。

.PARAMETER Notes
    Release 说明，默认自动生成一段说明。

.PARAMETER Proxy
    上传使用的代理地址，如 http://127.0.0.1:7897 。

.PARAMETER Repo
    目标仓库（owner/name），默认取当前 git 仓库的 origin。

.PARAMETER Draft
    创建为草稿（不公开）。

.PARAMETER Prerelease
    标记为预发布版本。

.PARAMETER SkipPack
    跳过压缩，直接上传项目根目录下已有的发布包（自动匹配最新的 Umi-OCR_*_custom_*.7z）。

.PARAMETER NoPush
    只打包到项目根目录，不上传 GitHub（用于本地留存或手动上传）。

.PARAMETER KeepOldPack
    保留项目根目录下的历史发布包。默认打出新包后会自动删除旧的
    Umi-OCR_*_custom_*.7z（只保留本次生成的包）。

.PARAMETER CompressLevel
    7z 压缩等级 0-9，默认 1（快速打包，包体较大；追求小体积可用 5）。

.PARAMETER Force
    tag 已存在时，覆盖上传资产（gh release upload --clobber）。

.EXAMPLE
    .\scripts\release-gh.ps1 -Proxy http://127.0.0.1:7897
    .\scripts\release-gh.ps1 -NoPush                        # 只打包到项目根目录
    .\scripts\release-gh.ps1 -KeepOldPack                   # 保留根目录历史包（默认会清理）
    .\scripts\release-gh.ps1 -Tag v2.1.5-custom.1 -Draft -Proxy http://127.0.0.1:7897
    .\scripts\release-gh.ps1 -SkipPack -Tag v2.1.5-custom.1 -Force
#>

param(
    [string]$Tag = '',
    [string]$Title = '',
    [string]$Notes = '',
    [string]$Proxy = '',
    [string]$Repo = '',
    [switch]$Draft,
    [switch]$Prerelease,
    [switch]$SkipPack,
    [switch]$NoPush,
    [switch]$KeepOldPack,
    [int]$CompressLevel = 1,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ============================ 路径 ============================
$Root    = Split-Path $PSScriptRoot -Parent     # 仓库根目录
$DistDir = Join-Path $Root 'dist'
$AppDir  = Join-Path $DistDir 'Umi-OCR'
$About   = Join-Path $Root 'UmiOCR-data/about.json'

function Write-Step($msg) {
    Write-Host ""
    Write-Host "==> $msg" -ForegroundColor Cyan
}
function Write-Ok($msg) {
    Write-Host "    [OK] $msg" -ForegroundColor Green
}

# ============================ 0. 环境检查 ============================
Write-Step "检查环境"
if (-not (Test-Path (Join-Path $AppDir 'Umi-OCR.exe'))) {
    throw "未找到构建产物：$AppDir\Umi-OCR.exe，请先运行 scripts\build.ps1"
}
Write-Ok "构建产物存在：$AppDir"

# ============================ 1. 读取版本与目标仓库 ============================
Write-Step "读取版本信息"
$ver = '0.0.0'
if (Test-Path $About) {
    $json = Get-Content $About -Raw -Encoding UTF8 | ConvertFrom-Json
    $ver = "$($json.version.major).$($json.version.minor).$($json.version.patch)"
}
$date = Get-Date -Format 'yyyyMMdd'

# 从产物插件目录推断 OCR 引擎，包名与标题都带上引擎标识，避免与另一种引擎混淆
$EngineName = 'Paddle'
$EngineDesc = 'PaddleOCR-json'
$pluginDir = Join-Path $AppDir 'UmiOCR-data/plugins'
if (Test-Path $pluginDir) {
    $plug = Get-ChildItem $pluginDir -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($plug) {
        if ($plug.Name -match 'Rapid') {
            $EngineName = 'Rapid'
            $EngineDesc = 'RapidOCR-json'
        } elseif ($plug.Name -match 'Paddle') {
            $EngineName = 'Paddle'
            $EngineDesc = 'PaddleOCR-json'
        }
    }
}

if (-not $Tag) { $Tag = "v$ver-custom.$date" }
if (-not $Title) { $Title = "Umi-OCR v$ver 自定义构建 $date（$EngineName 版）" }
if (-not $Notes) {
    $Notes = @"
Umi-OCR v$ver 自定义构建（$date）

OCR 引擎：$EngineDesc（$EngineName 版）

基于 hiroi-sora/Umi-OCR v$ver 源码，改动：
- 主窗口按屏幕分辨率自适应尺寸，限制最大占屏比例，不会铺满屏幕
- 启动时主窗口强制居中，修复窗口跑到屏幕外只露出一角的问题
- 新增本地一键构建脚本（scripts/build.ps1）与推包脚本（scripts/release-gh.ps1）

解压后双击 Umi-OCR.exe 即可运行（绿色版，无需安装）。
"@
}
Write-Ok "版本：$ver    引擎：$EngineDesc    标签：$Tag"

# ============================ 2. 打包 ============================
# 发布包直接输出到项目根目录，方便查找与拖拽上传
$Asset = Join-Path $Root "Umi-OCR_${EngineName}_v${ver}_custom_${date}.7z"

if ($SkipPack) {
    Write-Step "跳过打包，使用已有压缩包"
    if (-not (Test-Path $Asset)) {
        $latest = Get-ChildItem $Root -Filter 'Umi-OCR_*_custom_*.7z' -File -ErrorAction SilentlyContinue |
                  Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $latest) { throw "项目根目录下没有发布包，请先不带 -SkipPack 运行一次。" }
        $Asset = $latest.FullName
    }
    Write-Ok "使用压缩包：$Asset"
} else {
    Write-Step "打包（7z 压缩等级 $CompressLevel）"
    # 7zr 优先取产物内的 dev-tools，其次取构建缓存里的启动器仓库
    $7zr = Join-Path $AppDir 'dev-tools/7z/7zr.exe'
    if (-not (Test-Path $7zr)) {
        $cached = Get-ChildItem (Join-Path $Root 'build-cache/runtime_repo_extract') -Recurse -Filter '7zr.exe' -ErrorAction SilentlyContinue |
                  Select-Object -First 1
        if ($cached) { $7zr = $cached.FullName }
    }
    if (-not (Test-Path $7zr)) {
        throw "未找到 7zr.exe，请先运行 scripts\build.ps1 生成运行环境。"
    }
    if (Test-Path $Asset) { Remove-Item $Asset -Force }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Push-Location $DistDir
    try {
        & $7zr a -t7z "-mx=$CompressLevel" $Asset 'Umi-OCR' | Out-Null
    } finally {
        Pop-Location
    }
    $sw.Stop()
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Asset)) {
        throw "7z 打包失败（退出码 $LASTEXITCODE）"
    }
    $mb = [math]::Round((Get-Item $Asset).Length / 1MB, 1)
    Write-Ok ("打包完成：{0}（{1} MB，耗时 {2:N0}s）" -f (Split-Path $Asset -Leaf), $mb, $sw.Elapsed.TotalSeconds)

    # 清理项目根目录下的历史发布包：打新包后只保留本次生成的包，
    # 避免根目录堆积旧版本（如需保留可加 -KeepOldPack）。
    if (-not $KeepOldPack) {
        $assetPath = [IO.Path]::GetFullPath($Asset)
        $oldPacks = Get-ChildItem $Root -Filter 'Umi-OCR_*_custom_*.7z' -File -ErrorAction SilentlyContinue |
                    Where-Object { [IO.Path]::GetFullPath($_.FullName) -ne $assetPath }
        foreach ($old in $oldPacks) {
            try {
                Remove-Item $old.FullName -Force -ErrorAction Stop
                Write-Ok "已清理旧包：$($old.Name)"
            } catch {
                Write-Host "    [警告] 旧包删除失败：$($old.Name)（$($_.Exception.Message)）" -ForegroundColor Yellow
            }
        }
    }
}

# ============================ 3. 推送 Release ============================
if ($NoPush) {
    Write-Step "已跳过推送（-NoPush）"
    Write-Host "    压缩包：$Asset" -ForegroundColor Yellow
    Write-Host ""
    exit 0
}

# 只在需要推送时才检查 gh 与解析目标仓库（-NoPush 打包无需 gh）
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "未找到 gh CLI，请先安装 GitHub CLI 并执行 gh auth login。"
}
$auth = & gh auth status 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    throw "gh 未登录，请先执行：gh auth login`n$auth"
}
Write-Ok "gh 已登录"

if (-not $Repo) {
    Push-Location $Root
    try {
        $Repo = (& gh repo view --json nameWithOwner --jq '.nameWithOwner' 2>&1 | Out-String).Trim()
    } finally {
        Pop-Location
    }
    if ($LASTEXITCODE -ne 0 -or -not $Repo) {
        throw "无法识别目标仓库，请用 -Repo owner/name 指定。"
    }
}
Write-Ok "目标仓库：$Repo"

if ($Proxy) {
    $env:HTTP_PROXY  = $Proxy
    $env:HTTPS_PROXY = $Proxy
    Write-Ok "使用代理：$Proxy"
}

Write-Step "推送 GitHub Release"
Push-Location $Root
# 说明文字写入临时文件，用 --notes-file 传入。
# 不直接传多行 --notes：Windows 下 PowerShell 对含换行/空格的参数重新引用时容易把 gh 参数拆错。
$notesFile = Join-Path $env:TEMP ("umi_release_notes_{0}.md" -f $PID)
try {
    Set-Content -Path $notesFile -Value $Notes -Encoding UTF8

    & gh release view $Tag --repo $Repo 2>&1 | Out-Null
    $exists = ($LASTEXITCODE -eq 0)

    if ($exists) {
        if (-not $Force) {
            throw "Release 标签已存在：$Tag 。如需覆盖上传，请加 -Force，或换一个 -Tag。"
        }
        Write-Host "    Release 已存在，覆盖上传资产..."
        & gh release upload $Tag $Asset --repo $Repo --clobber
        if ($LASTEXITCODE -ne 0) { throw "上传资产失败（gh release upload）。" }
        $url = (& gh release view $Tag --repo $Repo --json url --jq '.url' | Out-String).Trim()
    } else {
        # 显式逐个传参（不用数组 splatting，避免参数错位）
        if ($Draft -and $Prerelease) {
            $out = & gh release create $Tag $Asset --repo $Repo --title $Title --notes-file $notesFile --draft --prerelease 2>&1
        } elseif ($Draft) {
            $out = & gh release create $Tag $Asset --repo $Repo --title $Title --notes-file $notesFile --draft 2>&1
        } elseif ($Prerelease) {
            $out = & gh release create $Tag $Asset --repo $Repo --title $Title --notes-file $notesFile --prerelease 2>&1
        } else {
            $out = & gh release create $Tag $Asset --repo $Repo --title $Title --notes-file $notesFile 2>&1
        }
        if ($LASTEXITCODE -ne 0) { throw "创建 Release 失败：`n$($out | Out-String)" }
        $url = ($out | Out-String).Trim()
    }
} finally {
    if (Test-Path $notesFile) { Remove-Item $notesFile -Force -ErrorAction SilentlyContinue }
    Pop-Location
}

Write-Step "推送完成"
Write-Host "    标签：$Tag"
Write-Host "    资产：$Asset"
Write-Host "    地址：$url" -ForegroundColor Yellow
Write-Host ""
