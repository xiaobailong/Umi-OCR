<p align="left">
    <span>
        <b>中文</b>
    </span>
    <span> • </span>
    <a href="README_en.md">
        English
    </a>
    <span> • </span>
    <a href="README_ja.md">
        日本語
    </a>
</p>

<p align="center">
  <a href="https://github.com/xiaobailong/Umi-OCR">
    <img width="200" height="128" src="https://tupian.li/images/2022/10/27/icon---256.png" alt="Umi-OCR">
  </a>
</p>

<h1 align="center">Umi-OCR 文字识别工具（自定义构建版）</h1>

<p align="center">
  <a href="https://github.com/xiaobailong/Umi-OCR/releases/latest">
    <img src="https://img.shields.io/github/v/release/xiaobailong/Umi-OCR?style=flat-square" alt="release">
  </a>
  <a href="https://github.com/xiaobailong/Umi-OCR/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/xiaobailong/Umi-OCR?style=flat-square" alt="LICENSE">
  </a>
  <a href="https://github.com/xiaobailong/Umi-OCR/releases">
    <img src="https://img.shields.io/github/downloads/xiaobailong/Umi-OCR/total?style=flat-square" alt="downloads">
  </a>
</p>

<div align="center">
  <h3>
    <a href="#目录">
      使用说明
    </a>
    <span> • </span>
    <a href="#下载发行版">
      下载地址
    </a>
    <span> • </span>
    <a href="#本仓库改动">
      本仓库改动
    </a>
    <span> • </span>
    <a href="#构建与打包">
      构建与打包
    </a>
    <span> • </span>
    <a href="CHANGE_LOG.md">
      更新日志
    </a>
    <span> • </span>
    <a href="https://github.com/xiaobailong/Umi-OCR/issues">
      提交Bug
    </a>
  </h3>
</div>
<br>

<div align="center">
  <strong>免费，开源，可批量的离线OCR软件</strong><br>
  <sub>适用于 Windows7 x64 、Linux x64<br>
  本仓库是 <a href="https://github.com/hiroi-sora/Umi-OCR">hiroi-sora/Umi-OCR</a> 的个人自定义构建版，遵循 MIT 协议</sub>
</div><br>

- **免费**：本项目所有代码开源，完全免费。
- **方便**：解压即用，离线运行，无需网络。
- **高效**：自带高效率的离线OCR引擎，内置多种语言识别库。
- **灵活**：支持命令行、HTTP接口等外部调用方式。
- **功能**：截图OCR / 批量OCR / PDF识别 / 二维码 / 公式识别

<p align="center"><img src="https://tupian.li/images/2023/11/19/65599097ab5f4.png" alt="1-标题-1.png" style="width: 80%;"></p>

![1-标题-2.png](https://tupian.li/images/2023/11/19/6559909fdeeba.png)

## 目录

- [截图识别](#截图OCR)
  - [排版解析](#文本后处理) - 识别不同排版，按正确顺序输出文字
- [批量识别](#批量OCR)
  - [忽略区域](#忽略区域) - 排除截图水印处的文字
- [二维码](#二维码) 支持扫码或生成二维码图片
- [文档识别](#文档识别) 从PDF扫描件中提取文本，或转为双层可搜索PDF
- [全局设置](#全局设置)
- [命令行调用](docs/README_CLI.md)
- [HTTP接口](docs/http/README.md)
- [本仓库改动](#本仓库改动)
- [构建与打包](#构建与打包)

## 使用源码

开发者请阅读 [构建与打包](#构建与打包) ，一条命令即可下载运行库并产出可执行的绿色版目录。

## 本仓库改动

本仓库 fork 自 [hiroi-sora/Umi-OCR](https://github.com/hiroi-sora/Umi-OCR) ，在保持原有功能不变的前提下做了以下改动：

### 1. 主窗口按屏幕分辨率自适应

- 首次启动按屏幕尺寸的比例计算窗口大小并居中，1080p 下约 `800x500`，不再是固定尺寸直接出现在左上角。
- 窗口尺寸上限为屏幕宽 80% / 高 75%，且不超过 `1000x660`，任何分辨率下都不会铺满屏幕。
- 修复「最大化后关闭，下次启动直接撑满屏幕」的问题：最大化/全屏状态不写入尺寸记录。
- 修复多显示器下误用「虚拟桌面聚合尺寸」（`desktopAvailable*` 返回所有屏幕之和）导致窗口过大并跑到屏幕外的问题，改用单屏尺寸计算。

### 2. 启动时主窗口强制居中

- 启动时位置一律按主屏居中，不再受历史记录影响。
- 新增位置合法性校验：窗口至少要有 120px 落在屏幕内，否则自动重新居中。
- 从托盘/截图后恢复窗口时，位置非法同样会回到屏幕中央，避免「点开却找不到窗口」。

### 3. 界面元素随分辨率温和缩放

- 界面缩放系数跟随窗口大小（`0.9 ~ 1.15`），高分屏不过小、低分屏不过大。

### 4. 构建与发布自动化

`scripts/` 目录下提供三个脚本：

| 脚本 | 作用 |
|---|---|
| `scripts/build.ps1` | 下载官方运行库（Python 3.8.10 + PySide2）、启动器与 OCR 引擎，组装出 `dist\Umi-OCR` 可运行目录 |
| `scripts/release-gh.ps1` | 打包为 7z 并通过 `gh` 上传到 GitHub Release |
| `scripts/clean.ps1` | 清理构建与运行产生的全部文件，把仓库恢复为纯源码状态 |

构建产物、下载缓存、运行期生成文件均已写入 `.gitignore`，不会污染仓库。

## 下载发行版

- **GitHub Releases**：https://github.com/xiaobailong/Umi-OCR/releases/latest

发布包为 PaddleOCR 引擎版，文件名形如 `Umi-OCR_Paddle_v2.1.7_custom_20261208.7z`。下载后解压，双击 `Umi-OCR.exe` 即可启动，无需安装。

## 开始使用

软件发布包下载为 `.7z` 压缩包。本软件无需安装，解压后点击 `Umi-OCR.exe` 即可启动程序。

遇到任何问题，请在本仓库提 [Issue](https://github.com/xiaobailong/Umi-OCR/issues) 。

## 界面语言

Umi-OCR 支持的界面多国语言。在第一次打开软件时，将会按照你的电脑的系统设置，自动切换语言。

如果需要手动切换语言，请参考下图，`全局设置`→`语言/Language` 。

<p align="center"><img src="https://tupian.li/images/2023/11/19/65599c3f9e600.png" alt="1-标题-1.png" style="width: 80%;"></p>

## 标签页

Umi-OCR v2 由一系列灵活好用的**标签页**组成。您可按照自己的喜好，打开需要的标签页。

标签栏左上角可以切换**窗口置顶**。右上角能够**锁定标签页**，以防止日常使用中误触关闭标签页。

### 截图OCR

<p align="center"><img src="https://tupian.li/images/2023/11/19/65599097aba8e.png" alt="2-截图-1.png" style="width: 80%;"></p>

**截图OCR**：打开这一页后，就可以用快捷键唤起截图，识别图中的文字。
- 左侧的图片预览栏，可直接用鼠标划选复制。
- 右侧的识别记录栏，可以编辑文字，允许划选多个记录复制。
- 也支持在别处复制图片，粘贴到Umi-OCR进行识别。
- 关于 [公式识别](https://github.com/hiroi-sora/Umi-OCR/issues/254) 功能

#### 文本后处理

<p align="center"><img src="https://tupian.li/images/2023/11/19/6559909f3e378.png" alt="2-截图-2.png" style="width: 80%;"></p>

关于 **OCR文本后处理 - 排版解析方案**： 可以整理OCR结果的排版和顺序，使文本更适合阅读和使用。预设方案：
- `多栏-按自然段换行`：适合大部分情景，自动识别多栏布局，按自然段规则进行换行。
- `多栏-总是换行`：每段语句都进行换行。
- `多栏-无换行`：强制将所有语句合并到同一行。
- `单栏-按自然段换行`/`总是换行`/`无换行`：与上述类似，不过 不区分多栏布局。
- `单栏-保留缩进`：适用于解析代码截图，保留行首缩进和行中空格。
- `不做处理`：OCR引擎的原始输出，默认每段语句都进行换行。

上述方案，均能自动处理横排和竖排（从右到左）的排版。（竖排文字还需要OCR引擎本身支持）

---

### 批量OCR

<p align="center"><img src="https://tupian.li/images/2023/11/19/655990a2511e0.png" alt="3-批量-1.png" style="width: 80%;"></p>

**批量OCR**：这一页用于批量导入本地图片进行识别。
- 支持格式：`jpg, jpe, jpeg, jfif, png, webp, bmp, tif, tiff`。
- 保存识别结果的支持格式：`txt, jsonl, md, csv(Excel)`。
- 与截图OCR一样，支持`文本后处理`功能，整理OCR文本的排版和顺序。
- 没有数量上限，可一次性导入几百张图片进行任务。
- 支持任务完成后自动关机/待机。
- 如果要识别像素超大的长图或大图，请调整：**页面的设置→文字识别→限制图像边长→【调高数值】**。
- 拥有特殊功能 `忽略区域` 。

#### 忽略区域

<p align="center"><img src="https://tupian.li/images/2023/11/19/6559911d28be7.png" alt="3-批量-2.png" style="width: 80%;"></p>

关于 **OCR文本后处理 - 忽略区域**： 批量OCR中的一种特殊功能，适用于排除图片中的不想要的文字。
- 在批量识别页的右栏设置中可进入忽略区域编辑器。
- 如上方样例，图片顶部和右下角存在多个水印 / LOGO。如果批量识别这类图片，水印会对识别结果造成干扰。
- 按住右键，绘制多个矩形框。这些区域内的文字将在任务中被忽略。
- 请尽量将矩形框画得大一些，完全包裹住水印所有可能出现的位置。
- 注意，只有处于忽略区域框内部的整个文本块（而不是单个字符）会被忽略。如下图所示，黄色边框的深色矩形是一个忽略区域。那么只有`key_mouse`才会被忽略。`pubsub_connector.py`、`pubsub_service.py` 这两个文本块得以保留。
<p align="center"><img src="https://tupian.li/images/2024/05/30/66587bf03ae15.png" alt="忽略区域范围示例.png" style="width: 80%;"></p>

---

### 文档识别

<p align="center"><img src="https://github.com/hiroi-sora/Umi-OCR/assets/56373419/fc2266ee-b9b7-4079-8b10-6610e6da6cf5" alt="" style="width: 80%;"></p>

**文档识别**：
- 支持格式：`pdf, xps, epub, mobi, fb2, cbz`。
- 对扫描件进行OCR，或提取原有文本。可输出为 **双层可搜索PDF** 。
- 支持设定 **忽略区域** ，可用于排除页眉页脚的文字。
- 可设置任务完成后 **自动关机/休眠** 。

---

### 二维码

<p align="center"><img src="https://tupian.li/images/2023/11/19/655991268d6b1.png" alt="4-二维码-1.png" style="width: 80%;"></p>

**扫码**：
- 截图/粘贴/拖入本地图片，读取其中的二维码、条形码。
- 支持一图多码。
- 支持19种协议，如下：

`Aztec`,`Codabar`,`Code128`,`Code39`,`Code93`,`DataBar`,`DataBarExpanded`,`DataMatrix`,`EAN13`,`EAN8`,`ITF`,`LinearCodes`,`MatrixCodes`,`MaxiCode`,`MicroQRCode`,`PDF417`,`QRCode`,`UPCA`,`UPCE`

<p align="center"><img src="https://tupian.li/images/2023/11/19/6559911cda737.png" alt="4-二维码-2.png" style="width: 80%;"></p>

**生成码**：
- 输入文本，生成二维码图片。
- 支持19种协议和**纠错等级**等参数。

---

### 全局设置

<p align="center"><img src="https://tupian.li/images/2023/11/19/655991252e780.png" alt="5-全局设置-1.png" style="width: 80%;"></p>

**全局设置**：在这里可以调整软件的全局参数。常用功能如下：
- 一键添加快捷方式或设置开机自启。
- 更改界面**语言**。Umi支持繁中、英语、日语等语言。
- 切换界面**主题**。Umi拥有多个亮/暗主题。
- 调整界面**文字的大小**和**字体**。
- 切换OCR插件。
- **渲染器**：软件界面默认支持显卡加速渲染。如果在你的机器上出现截屏闪烁、UI错位的情况，请调整`界面和外观` → `渲染器` ，尝试切换到不同渲染方案，或关闭硬件加速。

## 调用接口：

- [命令行手册](docs/README_CLI.md)
- [HTTP接口手册](docs/http/README.md)

---

## 构建与打包

脚本位于 `scripts/` 目录，需要 PowerShell 7 与 `gh` CLI（推包时使用）。

### 1. 构建

```powershell
# 默认构建 PaddleOCR 引擎版（与日常使用的 Umi-OCR_Paddle 一致）
.\scripts\build.ps1 -Proxy http://127.0.0.1:7897

# 构建 RapidOCR 引擎版（体积更小）
.\scripts\build.ps1 -Engine rapid

# 只构建，不打包
.\scripts\build.ps1 -NoPack

# 清空缓存后重新构建
.\scripts\build.ps1 -Clean
```

产物：

- `dist\Umi-OCR\Umi-OCR.exe` —— 可运行目录（约 480 MB，含 Python 运行环境与 OCR 引擎）
- `Umi-OCR_Paddle_v<版本>_custom_<日期>.7z` —— **默认自动打包到项目根目录**，方便查找与手动上传

首次构建会下载约 160 MB（Paddle 版）/ 130 MB（Rapid 版），缓存在 `build-cache\`，后续构建秒级复用。

### 2. 版本号自增

```powershell
.\scripts\build.ps1 -Bump patch     # 2.1.7 -> 2.1.8
.\scripts\build.ps1 -Bump minor     # 2.1.7 -> 2.2.0
.\scripts\build.ps1 -Bump major     # 2.1.7 -> 3.0.0
```

版本号保存在 `UmiOCR-data/about.json`，自增后会写回源码，产物与 Release 标签同步使用新版本。

### 3. 打包并推送 GitHub Release

```powershell
# 构建 + 自动自增修订号 + 推包（一条命令完成）
.\scripts\build.ps1 -Proxy http://127.0.0.1:7897 -Release

# 单独推包（不重新构建）
.\scripts\release-gh.ps1 -Proxy http://127.0.0.1:7897

# 只打包到项目根目录，不上传
.\scripts\release-gh.ps1 -NoPush

# 指定标签 / 草稿 / 覆盖上传
.\scripts\release-gh.ps1 -Tag v2.1.8-custom.1 -Draft
.\scripts\release-gh.ps1 -SkipPack -Force
```

压缩包命名规则：`Umi-OCR_<Paddle|Rapid>_v<版本>_custom_<日期>.7z`，**默认输出到项目根目录**（如 `Umi-OCR_Paddle_v2.1.8_custom_20261208.7z`），便于查找与手动上传；随后自动上传到本仓库的 Releases。

### 4. 部署到本地使用目录

两种方式，都会保留目标目录的个性化配置（主题、界面缩放、快捷键、OCR 参数等）：

```powershell
# 方式一：构建后直接部署
.\scripts\build.ps1 -InstallTo 'D:\Tools\DailyToolSoftware\OCR\Umi-OCR_Paddle'

# 方式二：用已有产物/发布包单独部署（推荐，不需要重新构建）
.\scripts\deploy.ps1
.\scripts\deploy.ps1 -Force                                          # 跳过确认
.\scripts\deploy.ps1 -Package .\Umi-OCR_Paddle_v2.1.8_custom_20261208.7z
.\scripts\deploy.ps1 -Target 'D:\Other\Umi-OCR'
```

`deploy.ps1` 默认目标为 `D:\Tools\DailyToolSoftware\OCR\Umi-OCR_Paddle`，自动完成：

1. 结束目标目录内运行的程序与 OCR 引擎进程
2. 备份现有配置到 `{目标目录}_config_backup_{时间戳}`
3. 覆盖部署程序本体，保留 `.settings` / `.pre_settings` / `themes.json`
4. 插件目录名与配置里的 `ocr.api` 对齐（否则插件参数会失效）
5. 校验版本与关键配置项

### 5. 清理

```powershell
.\scripts\clean.ps1              # 列出待删项，确认后清理
.\scripts\clean.ps1 -DryRun      # 只预览
.\scripts\clean.ps1 -KeepCache   # 保留下载缓存，只清产物
```

清理范围包括 `dist\`、`build-cache\`、运行环境目录、运行期配置与日志，不会删除任何源码文件。

---

## 关于项目结构

### 上游仓库：

- [主仓库](https://github.com/hiroi-sora/Umi-OCR)（本仓库的 fork 来源）
- [插件库](https://github.com/hiroi-sora/Umi-OCR_plugins)
- [Windows 运行库](https://github.com/hiroi-sora/Umi-OCR_runtime_windows)
- [Linux 运行库](https://github.com/hiroi-sora/Umi-OCR_runtime_linux)

### 工程结构：

`**` 后缀表示本仓库包含的内容。

```
Umi-OCR
├─ scripts **
│  ├─ build.ps1        构建脚本
│  ├─ release-gh.ps1   推包脚本
│  └─ clean.ps1        清理脚本
├─ Umi-OCR.exe         启动器（构建时从运行库仓库获取）
└─ UmiOCR-data
   ├─ main.py **
   ├─ about.json **
   ├─ qt_res **
   │  └─ 项目qt资源，包括图标和qml源码
   ├─ py_src **
   │  └─ 项目python源码
   ├─ plugins
   │  └─ 插件（构建时下载）
   └─ i18n **
      └─ 翻译文件
```

支持的离线OCR引擎：

- [PaddleOCR-json](https://github.com/hiroi-sora/PaddleOCR-json)（默认）
- [RapidOCR-json](https://github.com/hiroi-sora/RapidOCR-json)

运行环境框架：

- [PyStand](https://github.com/skywind3000/PyStand) 定制版

--- 

## 软件本地化翻译：

本项目使用 Weblate 平台进行UI界面的本地化翻译协作。我们欢迎任何译者参与翻译工作，您可进入此链接 [Weblate: Umi-OCR](https://hosted.weblate.org/engage/umi-ocr/) ，在线校对、补充现有语言，或添加新语言。

感谢以下译者，为 Umi-OCR 贡献了本地化翻译工作：

| 译者                                                                                 | 贡献语言                  |
| ------------------------------------------------------------------------------------ | ------------------------- |
| [bob](https://hosted.weblate.org/user/q021)                                          | English, 繁體中文, 日本語 |
| [Qingzheng Gao](https://github.com/QZGao)                                            | English, 繁體中文         |
| [Weng, Chia-Ling](https://hosted.weblate.org/user/ChiaLingWeng)                      | English, 繁體中文         |
| [linzow](https://hosted.weblate.org/user/linzow)                                     | English, 繁體中文         |
| [Marcos i](https://hosted.weblate.org/user/ultramarkorj9)                            | English, Português        |
| [Eric Guo](https://github.com/qwedc001)                                              | English                   |
| [steven0081](https://hosted.weblate.org/user/steven0081)                             | English                   |
| [Brandon Cagle](https://hosted.weblate.org/user/random4t4x14)                        | English                   |
| [plum7x](https://hosted.weblate.org/user/plum7x)                                     | 繁體中文                  |
| [hugoalh](https://hosted.weblate.org/user/hugoalh)                                   | 繁體中文                  |
| [Anarkiisto](https://hosted.weblate.org/user/Anarkiisto)                             | 繁體中文                  |
| [ドコモ光](https://hosted.weblate.org/user/umren190402)                              | 日本語                    |
| [杨鹏](https://hosted.weblate.org/user/ypf)                                          | Português                 |
| [Вячеслав Анатольевич Малышев](https://hosted.weblate.org/user/1969)                 | Русский                   |
| [Muhammadyusuf Kurbonov](https://hosted.weblate.org/user/muhammadyusuf.kurbonov2002) | Русский                   |
| [தமிழ்நேரம்](https://hosted.weblate.org/user/TamilNeram/)                                | தமிழ்                       |

---

## 致谢

- 软件由 [hiroi-sora](https://github.com/hiroi-sora) 开发并维护，本项目仅为个人使用而做的自定义构建，遵循 [MIT 协议](LICENSE) ，保留了原始作者的版权声明。
- 如果喜欢这款软件，欢迎到上游仓库 [hiroi-sora/Umi-OCR](https://github.com/hiroi-sora/Umi-OCR) 点 Star，或通过 [爱发电](https://afdian.com/a/hiroi-sora) 赞助原作者。

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=xiaobailong/Umi-OCR&type=Date)](https://star-history.com/#xiaobailong/Umi-OCR&Date)

## [更新日志](CHANGE_LOG.md)

## 开发计划

<details>
<summary>已完成的工作</summary>

- 标签页框架。
- OCR API控制器。
- OCR 任务控制器。
- 主题管理器，支持切换浅色/深色主题主题。
- 实现 **批量OCR**。
- 实现 **截图OCR**。
- 快捷键机制。
- 系统托盘菜单。
- 文本块后处理（排版优化）。
- 引擎内存清理。
- 软件界面多国语言。
- 命令行模式。
- Win7兼容。
- Excel（csv）输出格式。
- `Esc`中断截图操作
- 外置主题文件
- 字体切换
- 加载动画
- 忽略区域。
- 二维码识别。
- 批量识别页面的图片预览窗口。
- PDF识别。
- 调用本地图片浏览器打开图片。 [#335](https://github.com/hiroi-sora/Umi-OCR/issues/335)
- 重复上一次截图。 [#357](https://github.com/hiroi-sora/Umi-OCR/issues/357)
- 修Bug：文档识别在Windows7系统的兼容性问题。
- HTTP/命令行接口添加二维码识别/生成功能。 (#423)
- 二维码接口的文档。
- Linux 平台移植。
- HTTP 文档识别接口。

</details>

<!-- ##### 正在进行的工作 -->

##### 远期计划

<details>
<summary>展开</summary>

这些是预想中的功能，在开发初期已预留好接口，将在远期慢慢实现。

但开发途中受限于实际情况，可能更改功能设计、新增及取消功能。

- [ ] 重构底层插件机制。
- [ ] 在线 OCR API 插件。
- [ ] 独立的数学公式识别插件。
- [ ] “数学公式”标签页，提供独立的数学公式识别/Latex渲染。
- [ ] 检查更新机制。
- [ ] 排版解析之外的文本后处理模块（如保留数字、半全角字符转换、文本纠错）。
- [ ] 关键接口函数添加事件触发方式。

- 基于GPU的离线OCR。
- 图片翻译
- 离线翻译。
- 固定区域识别。
- 识别表格图片，输出为Excel。
- 历史记录系统。
- 兼容 MacOS / Ubuntu 等平台。

</details>
