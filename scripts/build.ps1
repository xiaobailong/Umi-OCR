<#
.SYNOPSIS
    Umi-OCR 本地一键构建脚本（Windows）

.DESCRIPTION
    自动下载官方运行库（Python 3.8.10 runtime + PySide2）、启动器 Umi-OCR.exe
    和 OCR 引擎插件，并把本仓库的业务代码组装成一个可直接运行的绿色版目录。

    产物：
        dist\Umi-OCR\Umi-OCR.exe

.PARAMETER Engine
    OCR 引擎：paddle（默认，PaddleOCR-json）或 rapid（RapidOCR-json，体积更小）。

.PARAMETER Proxy
    下载使用的代理地址，如 http://127.0.0.1:7897 。默认读取系统代理/环境变量。

.PARAMETER Clean
    构建前清空缓存与产物目录，强制重新下载。

.PARAMETER Bump
    构建前自增版本号并写回 UmiOCR-data\about.json：
      auto  —— 自动（默认）：需要打包（未加 -NoPack）时按 patch 自增，
               纯调试构建（-NoPack）时不自增
      none  —— 不自增
      patch —— 2.1.5 -> 2.1.6（修订号 +1）
      minor —— 2.1.5 -> 2.2.0（次版本 +1，修订号清零）
      major —— 2.1.5 -> 3.0.0（主版本 +1，次版本与修订号清零）
    自增会修改源码文件 about.json，构建后请自行提交。

.PARAMETER Release
    （保留兼容）推送 GitHub Release。现在默认就会推送，该参数不再需要。

.PARAMETER NoRelease
    只打包到项目根目录，不推送 GitHub Release。默认是推送，不能跳过。

.PARAMETER ReleaseTag
    推包使用的 tag，默认 v<版本号>-custom.<日期>，如 v2.1.6-custom.20261208。

.PARAMETER ReleaseRepo
    推包目标仓库，默认取 git remote origin 指向的 GitHub 仓库。

.PARAMETER ReleaseForce
    推包时若 tag 已存在，覆盖上传资产。

.PARAMETER InstallTo
    构建完成后把产物覆盖部署到指定目录（如日常使用的
    D:\Tools\DailyToolSoftware\OCR\Umi-OCR_Paddle）。
    - 自动结束目标目录内运行的实例（含 OCR 引擎进程）
    - 保留目标目录原有的 .settings / .pre_settings / themes.json 个性化配置
    - 插件目录名自动对齐配置里的 ocr.api（如 win7_x64_PaddleOCR-json_v141 -> win7_x64_PaddleOCR-json）
    - 不删除目标目录里用户额外添加的文件

.PARAMETER LocalBuildDir
    本地构建资源目录，默认 D:\Tools\DailyToolSoftware\OCR\Umi-OCR-Build。
    目录内按下载文件名存放以下压缩包（存在即优先复用）：
      - Umi-OCR_runtime_win7_x64.zip（Python runtime + PySide2）
      - main.zip（Umi-OCR_runtime_windows 启动器仓库）
      - win7_x64_PaddleOCR-json_v141.7z / win7_x64_RapidOCR-json.7z（OCR 引擎插件）
    构建时优先使用 build-cache 缓存；缓存不存在或大小不一致时直接复用该目录下的本地文件；
    两者都没有才走网络下载（大文件自动多线程分片下载）。

.PARAMETER NoPack
    跳过打包。默认构建完成后会自动打成 7z 放到项目根目录并推送 GitHub Release
    （文件名 Umi-OCR_<Paddle|Rapid>_v<版本>_custom_<日期>.7z），
    只在需要快速构建调试时使用。

.PARAMETER KeepOldPack
    保留项目根目录下的历史发布包。默认打出新包后会自动删除旧的
    Umi-OCR_*_custom_*.7z（只保留本次生成的包）。

.EXAMPLE
    .\scripts\build.ps1 -Proxy http://127.0.0.1:7897                   # 构建 + 打包 + 推送 Release（默认）
    .\scripts\build.ps1 -Engine rapid -Clean
    .\scripts\build.ps1 -NoPack                                        # 只构建，不打包不推送
    .\scripts\build.ps1 -NoRelease                                     # 构建 + 打包，不推送
    .\scripts\build.ps1 -Bump patch                                    # 指定自增级别后构建
    .\scripts\build.ps1 -InstallTo 'D:\Tools\DailyToolSoftware\OCR\Umi-OCR_Paddle'
    .\scripts\build.ps1 -Proxy http://127.0.0.1:7897 -Bump minor       # 次版本自增 + 打包 + 推包

.NOTES
    首次构建约需下载 160 MB（paddle）/ 130 MB（rapid），请确保网络可用。
#>

param(
    [ValidateSet('paddle', 'rapid')]
    [string]$Engine = 'paddle',
    [string]$Proxy = '',
    [switch]$Clean,
    [ValidateSet('auto', 'none', 'patch', 'minor', 'major')]
    [string]$Bump = 'auto',
    [switch]$Release,   # 兼容旧写法；推送已默认开启
    [switch]$NoRelease, # 只打包、不推送
    [string]$ReleaseTag = '',
    [string]$ReleaseRepo = '',
    [switch]$ReleaseForce,
    [switch]$NoPack,
    [switch]$KeepOldPack,
    [string]$InstallTo = '',
    [string]$LocalBuildDir = 'D:\Tools\DailyToolSoftware\OCR\Umi-OCR-Build'
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ============================ 路径 ============================
$Root     = Split-Path $PSScriptRoot -Parent          # 仓库根目录（scripts 的上一级）
$CacheDir = Join-Path $Root 'build-cache'              # 下载缓存
$DistDir  = Join-Path $Root 'dist'                     # 产物目录
$AppDir   = Join-Path $DistDir 'Umi-OCR'               # 最终可运行目录

# ============================ 版本与下载地址 ============================
$RuntimeVersion = '2.1.5'
$RuntimeZipUrl  = "https://github.com/hiroi-sora/Umi-OCR_runtime_windows/releases/download/$RuntimeVersion/Umi-OCR_runtime_win7_x64.zip"
$RuntimeRepoUrl = 'https://github.com/hiroi-sora/Umi-OCR_runtime_windows/archive/refs/heads/main.zip'

$EngineMap = @{
    paddle = @{
        Name      = 'win7_x64_PaddleOCR-json'
        LocalName = 'win7_x64_PaddleOCR-json_v141.7z'
        Url       = 'https://github.com/hiroi-sora/Umi-OCR_plugins/releases/download/2.0.0/win7_x64_PaddleOCR-json_v141.7z'
    }
    rapid  = @{
        Name      = 'win7_x64_RapidOCR-json'
        LocalName = 'win7_x64_RapidOCR-json.7z'
        Url       = 'https://github.com/hiroi-sora/Umi-OCR_plugins/releases/download/2.0.0/win7_x64_RapidOCR-json.7z'
    }
}
$EngineInfo = $EngineMap[$Engine]

# ============================ 工具函数 ============================
function Write-Step($msg) {
    Write-Host ""
    Write-Host "==> $msg" -ForegroundColor Cyan
}

function Write-Ok($msg) {
    Write-Host "    [OK] $msg" -ForegroundColor Green
}

# 为 Start-Process 构造参数时给含空格/引号的值加引号
function ConvertTo-QuotedArg([string]$Value) {
    if ($Value -match '[\s"]') {
        return '"' + ($Value -replace '"', '\"') + '"'
    }
    return $Value
}

# 通过 HEAD 请求获取远端文件大小（跟随重定向，取最后一个 Content-Length）
function Get-RemoteFileSize([string]$Url, [string]$Proxy) {
    $headArgs = @('-sIL', '--fail', '--retry', '2', '--connect-timeout', '20', $Url)
    if ($Proxy) { $headArgs = @('--proxy', $Proxy) + $headArgs }
    $headers = & curl.exe @headArgs 2>$null
    $len = [int64]0
    foreach ($line in $headers) {
        if ($line -match '(?i)^content-length:\s*(\d+)') { $len = [int64]$Matches[1] }
    }
    return $len
}

# 多线程分片下载：每个分片一个 curl 进程，通过 HTTP Range 并行下载后合并
function Invoke-MultiThreadDownload([string]$Url, [string]$OutFile, [int64]$TotalSize, [int]$Threads, [string]$Proxy) {
    if ($Threads -lt 1) { $Threads = 1 }
    $curlExe = (Get-Command curl.exe).Source
    $chunk = [math]::Ceiling($TotalSize / $Threads)
    $items = @()
    $idx = 0
    for ($start = [int64]0; $start -lt $TotalSize; $start += $chunk) {
        $end = [math]::Min($TotalSize - 1, $start + $chunk - 1)
        $part = "$OutFile.part$idx"
        $argList = @('-L', '--fail', '--silent', '--show-error', '--retry', '3', '--retry-delay', '2', '--connect-timeout', '20')
        if ($Proxy) { $argList += @('--proxy', $Proxy) }
        $argList += @('-r', "$start-$end", '-o', $part, $Url)
        $argStr = ($argList | ForEach-Object { ConvertTo-QuotedArg $_ }) -join ' '
        $proc = Start-Process -FilePath $curlExe -ArgumentList $argStr -NoNewWindow -PassThru
        $items += @{
            Proc = $proc
            Part = $part
            Expected = ($end - $start + 1)
        }
        $idx++
    }

    $lastPrint = [DateTime]::MinValue
    while ($true) {
        $running = $false
        foreach ($it in $items) {
            if (-not $it.Proc.HasExited) { $running = $true; break }
        }
        if (-not $running) { break }
        if (([DateTime]::Now - $lastPrint).TotalMilliseconds -ge 1000) {
            $done = [int64]0
            foreach ($it in $items) {
                if (Test-Path $it.Part) { $done += (Get-Item $it.Part).Length }
            }
            $pct = [math]::Round($done * 100.0 / $TotalSize, 1)
            Write-Host "`r    多线程下载中：$pct% ($([math]::Round($done/1MB,1)) / $([math]::Round($TotalSize/1MB,1)) MB)  " -NoNewline
            $lastPrint = [DateTime]::Now
        }
        Start-Sleep -Milliseconds 200
    }
    Write-Host ""

    $ok = $true
    foreach ($it in $items) {
        $it.Proc.WaitForExit()
        if ($it.Proc.ExitCode -ne 0 -or -not (Test-Path $it.Part) -or (Get-Item $it.Part).Length -ne $it.Expected) {
            $ok = $false
            break
        }
    }
    if (-not $ok) {
        foreach ($it in $items) {
            if (Test-Path $it.Part) { Remove-Item $it.Part -Force -ErrorAction SilentlyContinue }
        }
        return $false
    }

    # 按分片顺序合并成完整文件
    $outStream = [IO.File]::Open($OutFile, [IO.FileMode]::Create, [IO.FileAccess]::Write)
    try {
        foreach ($it in $items) {
            $inStream = [IO.File]::OpenRead($it.Part)
            try { $inStream.CopyTo($outStream, 1MB) } finally { $inStream.Close() }
            Remove-Item $it.Part -Force -ErrorAction SilentlyContinue
        }
    } finally {
        $outStream.Close()
    }
    return $true
}

# 下载文件（带缓存；优先本地文件，其次多线程分片下载，最后单线程断点续传）
function Get-RemoteFile([string]$Url, [string]$OutFile, [string]$LocalFallback = '', [int]$Threads = 8) {
    $minValidSize = 100KB  # 小于该值视为无效/残留文件（main.zip 约 680KB）

    # 清理上次中断残留的分片临时文件
    Get-ChildItem -Path "$OutFile.part*" -ErrorAction SilentlyContinue |
        Remove-Item -Force -ErrorAction SilentlyContinue

    # 1) 项目缓存存在且有效则直接使用
    if (Test-Path $OutFile) {
        $size = (Get-Item $OutFile).Length
        if ($size -gt $minValidSize) {
            # 若配置了本地兜底文件且缓存大小与其不一致，视为缓存不完整，改走本地文件
            $sizeMatches = $true
            if ($LocalFallback -and (Test-Path $LocalFallback)) {
                $localSize = (Get-Item $LocalFallback).Length
                if ($localSize -gt $minValidSize -and $size -ne $localSize) { $sizeMatches = $false }
            }
            if ($sizeMatches) {
                Write-Ok "使用缓存 $([IO.Path]::GetFileName($OutFile)) ($([math]::Round($size/1MB,1)) MB)"
                return
            }
        }
        Remove-Item $OutFile -Force
    }

    # 2) 项目无缓存时，尝试直接复用本地指定路径的文件
    if ($LocalFallback -and (Test-Path $LocalFallback)) {
        $localSize = (Get-Item $LocalFallback).Length
        if ($localSize -gt $minValidSize) {
            Copy-Item -Path $LocalFallback -Destination $OutFile -Force
            Write-Ok "复用本地文件 $LocalFallback ($([math]::Round($localSize/1MB,1)) MB) -> 缓存"
            return
        }
    }

    # 3) 本地也没有，走网络下载
    $totalSize = Get-RemoteFileSize $Url $Proxy
    if ($totalSize -ge 4MB) {
        Write-Host "    下载 $Url （$([math]::Round($totalSize/1MB,1)) MB，$Threads 线程）"
        $multiOk = $false
        try {
            $multiOk = Invoke-MultiThreadDownload $Url $OutFile $totalSize $Threads $Proxy
        } catch {
            Write-Host "    多线程下载异常：$($_.Exception.Message)" -ForegroundColor Yellow
            $multiOk = $false
        }
        if ($multiOk -and (Test-Path $OutFile) -and (Get-Item $OutFile).Length -eq $totalSize) {
            $size = (Get-Item $OutFile).Length
            Write-Ok "下载完成 $([IO.Path]::GetFileName($OutFile)) ($([math]::Round($size/1MB,1)) MB)"
            return
        }
        Write-Host "    多线程下载失败，回退到单线程断点续传..." -ForegroundColor Yellow
        if (Test-Path $OutFile) { Remove-Item $OutFile -Force -ErrorAction SilentlyContinue }
    }

    $curlArgs = @('-L', '--fail', '--retry', '3', '--retry-delay', '2', '-C', '-', '-o', $OutFile, $Url)
    if ($Proxy) {
        $curlArgs = @('--proxy', $Proxy) + $curlArgs
    }
    Write-Host "    下载 $Url"
    & curl.exe @curlArgs
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $OutFile)) {
        throw "下载失败：$Url （可尝试 -Proxy http://127.0.0.1:7897 走代理）"
    }
    $size = (Get-Item $OutFile).Length
    Write-Ok "下载完成 $([IO.Path]::GetFileName($OutFile)) ($([math]::Round($size/1MB,1)) MB)"
}

# 解压 zip 到目录（已存在则先清空）
function Expand-ZipTo([string]$Zip, [string]$Target) {
    if (Test-Path $Target) { Remove-Item $Target -Recurse -Force }
    New-Item -ItemType Directory -Path $Target -Force | Out-Null
    Expand-Archive -Path $Zip -DestinationPath $Target -Force
}

# ============================ 0. 环境检查 ============================
Write-Step "检查环境"
if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue)) {
    throw "未找到 curl.exe，请使用 Windows 10/11 自带版本或安装 curl。"
}
if (-not $PSVersionTable.PSVersion.Major) { throw "PowerShell 环境异常。" }
if ($Clean) {
    Write-Host "    清理缓存与产物..."
    if (Test-Path $CacheDir) { Remove-Item $CacheDir -Recurse -Force }
    if (Test-Path $DistDir)  { Remove-Item $DistDir -Recurse -Force }
}
New-Item -ItemType Directory -Path $CacheDir -Force | Out-Null
Write-Ok "工作目录：$Root"

# ============================ 0.5 版本号自增 ============================
# 版本号保存在 UmiOCR-data/about.json 的 version 块中，自增后写回源码，
# 产出的程序与 Release tag 都会使用新版本号。
$AboutJson = Join-Path $Root 'UmiOCR-data/about.json'
$bumpPart = $Bump
# auto（默认）：产物要打包/发布时自增修订号，避免覆盖上一版压缩包、同版本重复发布；
#   纯调试构建（-NoPack）不改版本号。
# 显式传入 none 时始终不自增。
if ($bumpPart -eq 'auto') {
    $bumpPart = if ($NoPack) { 'none' } else { 'patch' }
}

if ($bumpPart -ne 'none') {
    Write-Step "自增版本号（$bumpPart）"
    if (-not (Test-Path $AboutJson)) { throw "未找到版本文件：$AboutJson" }

    $text = Get-Content $AboutJson -Raw -Encoding UTF8
    $verPattern = '(?s)("version"\s*:\s*\{)(.*?)(\})'
    $vm = [regex]::Match($text, $verPattern)
    if (-not $vm.Success) { throw "about.json 中未找到 version 配置块。" }
    $body = $vm.Groups[2].Value

    $oldMajor = [int]([regex]::Match($body, '"major"\s*:\s*(\d+)').Groups[1].Value)
    $oldMinor = [int]([regex]::Match($body, '"minor"\s*:\s*(\d+)').Groups[1].Value)
    $oldPatch = [int]([regex]::Match($body, '"patch"\s*:\s*(\d+)').Groups[1].Value)
    $oldVer = "$oldMajor.$oldMinor.$oldPatch"

    $newMajor = $oldMajor
    $newMinor = $oldMinor
    $newPatch = $oldPatch
    switch ($bumpPart) {
        'major' { $newMajor++; $newMinor = 0; $newPatch = 0 }
        'minor' { $newMinor++; $newPatch = 0 }
        'patch' { $newPatch++ }
    }
    $newVer = "$newMajor.$newMinor.$newPatch"

    $body = [regex]::Replace($body, '("major"\s*:\s*)\d+', "`${1}$newMajor")
    $body = [regex]::Replace($body, '("minor"\s*:\s*)\d+', "`${1}$newMinor")
    $body = [regex]::Replace($body, '("patch"\s*:\s*)\d+', "`${1}$newPatch")
    $text = $text.Substring(0, $vm.Groups[2].Index) + $body + $text.Substring($vm.Groups[2].Index + $vm.Groups[2].Length)

    Set-Content -Path $AboutJson -Value $text -Encoding UTF8 -NoNewline
    Write-Ok "版本号：$oldVer -> $newVer"
    Write-Host "    about.json 已更新，构建完成后记得提交该文件。" -ForegroundColor Yellow
} else {
    Write-Step "版本号"
    if (Test-Path $AboutJson) {
        $cur = Get-Content $AboutJson -Raw -Encoding UTF8 | ConvertFrom-Json
        Write-Ok "保持当前版本：$($cur.version.major).$($cur.version.minor).$($cur.version.patch)（不自增）"
    }
}

# ============================ 1. 下载运行库与启动器 ============================
# 本地资源目录（存在同名文件时优先复用，避免每次构建重复下载）
$LocalRuntimeZip    = Join-Path $LocalBuildDir 'Umi-OCR_runtime_win7_x64.zip'
$LocalRuntimeRepoZip = Join-Path $LocalBuildDir 'main.zip'
$LocalEngineZip     = Join-Path $LocalBuildDir $EngineInfo.LocalName

Write-Step "下载运行库（Python runtime + PySide2）"
$RuntimeZip = Join-Path $CacheDir "Umi-OCR_runtime_win7_x64_$RuntimeVersion.zip"
Get-RemoteFile $RuntimeZipUrl $RuntimeZip $LocalRuntimeZip

Write-Step "下载启动器仓库（Umi-OCR.exe / 7zr 工具）"
$RuntimeRepoZip = Join-Path $CacheDir 'Umi-OCR_runtime_windows_main.zip'
Get-RemoteFile $RuntimeRepoUrl $RuntimeRepoZip $LocalRuntimeRepoZip

Write-Step "下载 OCR 引擎插件：$Engine"
$EngineZip = Join-Path $CacheDir "$($EngineInfo.Name).7z"
Get-RemoteFile $EngineInfo.Url $EngineZip $LocalEngineZip

# ============================ 2. 解压 ============================
Write-Step "解压运行库"
$RuntimeTmp = Join-Path $CacheDir 'runtime_extract'
Expand-ZipTo $RuntimeZip $RuntimeTmp
# 压缩包内可能有一层同名目录，若如此则下钻一层
if (-not (Test-Path (Join-Path $RuntimeTmp 'UmiOCR-data'))) {
    $sub = Get-ChildItem $RuntimeTmp -Directory | Select-Object -First 1
    if ($sub -and (Test-Path (Join-Path $sub.FullName 'UmiOCR-data'))) {
        $RuntimeTmp = $sub.FullName
    }
}
Write-Ok "runtime 解压完成：$RuntimeTmp"

Write-Step "解压启动器仓库"
$RuntimeRepoTmp = Join-Path $CacheDir 'runtime_repo_extract'
Expand-ZipTo $RuntimeRepoZip $RuntimeRepoTmp
# GitHub 压缩包内有一层 Umi-OCR_runtime_windows-main 目录
$RuntimeRepoDir = Get-ChildItem $RuntimeRepoTmp -Directory | Select-Object -First 1
if (-not $RuntimeRepoDir) { throw "启动器仓库解压结果异常。" }
$RuntimeRepoDir = $RuntimeRepoDir.FullName
Write-Ok "启动器仓库解压完成：$RuntimeRepoDir"

Write-Step "解压 OCR 引擎插件"
$EngineTmp = Join-Path $CacheDir "engine_$Engine"
if (Test-Path $EngineTmp) { Remove-Item $EngineTmp -Recurse -Force }
New-Item -ItemType Directory -Path $EngineTmp -Force | Out-Null
$7zr = Join-Path $RuntimeRepoDir 'dev-tools/7z/7zr.exe'
if (-not (Test-Path $7zr)) { throw "未找到 7zr.exe：$7zr" }
& $7zr x $EngineZip "-o$EngineTmp" -y | Out-Null
if ($LASTEXITCODE -ne 0) { throw "7z 解压失败：$EngineZip" }
Write-Ok "引擎插件解压完成"

# ============================ 3. 组装产物目录 ============================
Write-Step "组装产物目录"
# 结束仍在运行的旧产物，避免文件被占用导致清理失败
Get-CimInstance Win32_Process -Filter "Name='Umi-OCR.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($DistDir, 'OrdinalIgnoreCase') } |
    ForEach-Object {
        Write-Host "    结束正在运行的旧产物进程：$($_.ProcessId)"
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }
Start-Sleep -Milliseconds 500
if (Test-Path $AppDir) { Remove-Item $AppDir -Recurse -Force }
New-Item -ItemType Directory -Path $AppDir -Force | Out-Null

# 3.1 本仓库业务代码（排除版本库、缓存、产物与发布压缩包）
$robocopyArgs = @(
    $Root, $AppDir,
    '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP',
    '/XD', '.git', 'build-cache', 'dist', 'release', '.vscode', 'scripts',
    '/XF', '*.7z', '*.zip', '*.ps1'
)
& robocopy @robocopyArgs | Out-Null
if ($LASTEXITCODE -ge 8) { throw "复制业务代码失败（robocopy $LASTEXITCODE）" }
Write-Ok "业务代码已复制"

# 3.2 启动器仓库（补充 Umi-OCR.exe、dev-tools、bat 等，不覆盖已有文件）
& robocopy $RuntimeRepoDir $AppDir /E /NFL /NDL /NJH /NJS /NP /XC /XN /XO /XD '.git' '.vscode' | Out-Null
if ($LASTEXITCODE -ge 8) { throw "复制启动器失败（robocopy $LASTEXITCODE）" }
Write-Ok "启动器已复制"

# 3.3 运行库（runtime + site-packages，不覆盖已有文件）
& robocopy $RuntimeTmp $AppDir /E /NFL /NDL /NJH /NJS /NP /XC /XN /XO | Out-Null
if ($LASTEXITCODE -ge 8) { throw "复制运行库失败（robocopy $LASTEXITCODE）" }
Write-Ok "运行库已复制"

# 3.4 OCR 引擎插件 -> UmiOCR-data/plugins/<引擎名>
$PluginsDir = Join-Path $AppDir 'UmiOCR-data/plugins'
New-Item -ItemType Directory -Path $PluginsDir -Force | Out-Null
$EngineSrc = Get-ChildItem $EngineTmp -Directory | Where-Object { $_.Name -like '*OCR*' } | Select-Object -First 1
if (-not $EngineSrc) { $EngineSrc = Get-ChildItem $EngineTmp -Directory | Select-Object -First 1 }
if (-not $EngineSrc) { throw "引擎插件目录结构异常。" }
$EngineDst = Join-Path $PluginsDir $EngineSrc.Name
if (Test-Path $EngineDst) { Remove-Item $EngineDst -Recurse -Force }
& robocopy $EngineSrc.FullName $EngineDst /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "复制引擎插件失败（robocopy $LASTEXITCODE）" }
Write-Ok "引擎插件已安装：UmiOCR-data/plugins/$($EngineSrc.Name)"

# ============================ 4. 校验 ============================
Write-Step "校验产物"
$ExePath = Join-Path $AppDir 'Umi-OCR.exe'
$MainPy  = Join-Path $AppDir 'UmiOCR-data/main.py'
$PyExe   = Join-Path $AppDir 'UmiOCR-data/runtime/python.exe'
$PySide  = Join-Path $AppDir 'UmiOCR-data/site-packages/PySide2'
$EngInit = Join-Path $EngineDst '__init__.py'

$checks = @(
    @{ Name = '启动器 Umi-OCR.exe';      Path = $ExePath },
    @{ Name = '业务入口 main.py';         Path = $MainPy  },
    @{ Name = 'Python 运行时';            Path = $PyExe   },
    @{ Name = 'PySide2 库';               Path = $PySide  },
    @{ Name = '引擎插件 __init__.py';     Path = $EngInit }
)
$failed = @()
foreach ($c in $checks) {
    if (Test-Path $c.Path) { Write-Ok $c.Name }
    else { Write-Host "    [缺失] $($c.Name)：$($c.Path)" -ForegroundColor Red; $failed += $c.Name }
}
if ($failed.Count -gt 0) {
    throw "构建产物不完整，缺失：$($failed -join '、')"
}

$totalMB = [math]::Round(((Get-ChildItem $AppDir -Recurse -File | Measure-Object Length -Sum).Sum / 1MB), 1)
$engineDesc = if ($Engine -eq 'paddle') { 'PaddleOCR-json（Paddle 版）' } else { 'RapidOCR-json（Rapid 版）' }
Write-Step "构建完成"
Write-Host "    产物目录：$AppDir"
Write-Host "    可执行文件：$ExePath"
Write-Host "    引擎：$engineDesc    总大小：$totalMB MB"
Write-Host ""
Write-Host "    双击 Umi-OCR.exe 即可运行。" -ForegroundColor Yellow
Write-Host ""

# ============================ 4.5 部署到指定目录（可选） ============================
if ($InstallTo) {
    Write-Step "部署到 $InstallTo"
    if (-not (Test-Path $InstallTo)) { throw "目标目录不存在：$InstallTo" }
    $installData = Join-Path $InstallTo 'UmiOCR-data'

    # 结束目标目录内正在运行的实例（含 OCR 引擎进程，否则插件 dll 被锁）
    Get-CimInstance Win32_Process -Filter "Name='Umi-OCR.exe' OR Name='PaddleOCR-json.exe' OR Name='RapidOCR-json.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($InstallTo, 'OrdinalIgnoreCase') } |
        ForEach-Object {
            Write-Host "    结束运行中的实例：$($_.ProcessId)  $($_.Name)"
            Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
        }
    Start-Sleep -Milliseconds 800

    # 覆盖复制：排除运行期配置与日志，避免覆盖用户的个性化设置
    & robocopy $AppDir $InstallTo /E /NFL /NDL /NJH /NJS /NP `
        /XF '.settings' '.pre_settings' 'themes.json' `
        /XD 'logs' 'temp' 'temp_doc' | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "部署失败（robocopy $LASTEXITCODE）" }
    Write-Ok "程序本体已覆盖部署（保留 .settings 等个性化配置）"

    # 插件目录名与用户配置里的 ocr.api 对齐：
    # 例如配置是 win7_x64_PaddleOCR-json，而新包目录是 win7_x64_PaddleOCR-json_v141，
    # 直接部署会导致找不到插件、插件参数（线程数等）失效，这里自动改名。
    $settingsPath = Join-Path $installData '.settings'
    $pluginRoot = Join-Path $installData 'plugins'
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
                    Write-Ok "插件目录已对齐配置：$($newerDir.Name) -> $api"
                }
            } elseif (Test-Path $exactDir) {
                Write-Ok "插件目录已匹配配置：$api"
            }
        }
    }

    # 校验个性化配置仍在
    if (Test-Path $settingsPath) {
        $s = Get-Content $settingsPath -Raw -Encoding UTF8
        foreach ($k in @('ui.theme', 'ui.scale', 'ocr.api')) {
            $m = [regex]::Match($s, "(?m)^$([regex]::Escape($k))=(.*)$")
            if ($m.Success) { Write-Ok ("配置保留 {0} = {1}" -f $k, $m.Groups[1].Value.Trim()) }
        }
    }
    Write-Ok "已部署到：$InstallTo"
    Write-Host ""
}

# ============================ 5. 打包并推送 GitHub Release（默认） ============================
# 构建完成后默认把产物打成 7z 放到项目根目录，并上传到 GitHub Release。
# 只在需要快速调试时用 -NoPack（不打包不推送）或 -NoRelease（打包但不推送）。
if (-not $NoPack) {
    $releaseScript = Join-Path $PSScriptRoot 'release-gh.ps1'
    if (-not (Test-Path $releaseScript)) { throw "未找到打包脚本：$releaseScript" }
    $releaseArgs = @{ Proxy = $Proxy }
    if ($ReleaseTag)   { $releaseArgs.Tag   = $ReleaseTag }
    if ($ReleaseRepo)  { $releaseArgs.Repo  = $ReleaseRepo }
    if ($ReleaseForce) { $releaseArgs.Force = $true }
    if ($KeepOldPack)  { $releaseArgs.KeepOldPack = $true }
    if ($NoRelease) {
        # 显式关闭推送：只打包到项目根目录
        $releaseArgs.NoPush = $true
        Write-Step "打包到项目根目录（-NoRelease，不推送）"
    } else {
        Write-Step "打包并推送 GitHub Release"
    }
    & $releaseScript @releaseArgs
    if (-not $?) { throw "打包/推包失败。" }
} else {
    Write-Step "已跳过打包（-NoPack）"
    Write-Host "    仅生成运行目录：$AppDir" -ForegroundColor Yellow
    Write-Host ""
}
