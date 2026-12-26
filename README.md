<div align="center">
  <img src="docs/Luma.png" width="96" alt="Luma">
  <h1>Luma</h1>
  <p>打开一张照片，用 ← → 浏览整个文件夹。并排比较，标记喜欢的照片，再导出原图。</p>
  <p><strong>简体中文</strong> · <a href="README.en.md">English</a></p>
  <p>
    <a href="https://github.com/DoubleYellow-key/Luma/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/DoubleYellow-key/Luma?color=E9AD39"></a>
    <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-32343A">
    <img alt="Swift and AppKit" src="https://img.shields.io/badge/Swift-AppKit-E96638">
    <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-E9AD39"></a>
  </p>
  <p><strong><a href="https://github.com/DoubleYellow-key/Luma/releases/download/v1.2.0/Luma-1.2.0-macOS-arm64.zip">下载 Luma 1.2.0 · Apple Silicon</a></strong> · <a href="https://github.com/DoubleYellow-key/Luma/releases">所有版本</a> · <a href="#快捷键">快捷键</a> · <a href="https://github.com/DoubleYellow-key/Luma/issues">反馈问题</a></p>
</div>

Luma 是用 Swift 和 AppKit 开发的原生 macOS 图片查看器，支持简体中文和英文。无需导入图库或提前全选。旋转、缩放、评分和淘汰都不会改写原图。

![Luma 主窗口和底部缩略图](docs/Viewer.png)

## 安装

1. 在运行 macOS 14 或更高版本的 Apple 芯片 Mac 上，下载 [Luma-1.2.0-macOS-arm64.zip](https://github.com/DoubleYellow-key/Luma/releases/download/v1.2.0/Luma-1.2.0-macOS-arm64.zip)。
2. 解压，把 `Luma.app` 拖入「应用程序」。升级前请先退出旧版。
3. 双击启动，拖入图片或文件夹。按 **← / →** 翻页，按 **B** 进入选片，按 **C** 比较相邻两张照片。

发布包使用本地临时签名，未经 Apple 公证。可在下载目录运行以下命令，对照 [发布页](https://github.com/DoubleYellow-key/Luma/releases/tag/v1.2.0) 中的 SHA-256。也可以[从源码构建](#从源码构建)。

```sh
shasum -a 256 Luma-1.2.0-macOS-arm64.zip
```

## 开始使用

打开 `Luma.app`，把一张图片或一个文件夹拖进窗口，也可以按 **⌘O** 选择。要从访达打开，右键图片，选择 **打开方式 → Luma**。Luma 不会自动更改默认看图应用。

- 单张图片会定位到它在文件夹里的位置。文件名按自然顺序排列，例如 1、2、10，末尾循环到开头。
- 文件夹会从第一张开始，跳过隐藏文件和子文件夹。选择多张图片时只浏览选中项。如果只能读取单张图片，请用 ⌘O 打开所在文件夹。
- 常见格式包括 JPEG、PNG、HEIC、WebP、GIF、TIFF 和 BMP。解码取决于系统支持，GIF 自动循环播放，其他动图和多页文件只显示首帧或第一页。静态图片解码长边上限为 8192 像素，GIF 为 3072 像素。
- 应用跟随系统语言。要将某种格式默认交给 Luma，选中该格式的一张图片，在访达中按 **⌘I**，在「打开方式」选择 Luma，再点「全部更改」。每种格式需分别设置。

## 选片与导出

1. 打开文件夹，按 **B** 或点顶部星星进入选片模式。按 **1–5** 评分，**0** 清除评分。普通浏览时 0 和 1 仍然是适应窗口和实际像素，选片时可用 **⌘0 / ⌘1**。
2. 按 **P** 保留，**X** 淘汰，**U** 取消标记。**⌘Z** 撤销本次打开后最近一次评分或标记。评分和保留状态独立，淘汰的照片仍留在原处。
3. 按 **⌘L** 或点击缩略图上方的「全部照片」按保留、淘汰、待定或最低星级筛选。可启用「标记后自动下一张」。如果最后一张不再符合条件，会返回全部照片。
4. 点击 **导出保留** 或按 **⇧⌘E**。导出范围是这次打开的全部照片中标为保留的原图，包括被当前筛选隐藏的保留项。仅打星不会导出。多选打开时，范围限于这些选中项。

![评分、保留、淘汰与导出](docs/Review.png)

### 对比两张照片

按 **C** 把当前图片固定在左侧 A，右侧 B 显示下一张。方向键或缩略图可更换 B。捏合、滚轮和拖动会同步改变两张图的相对倍率和观察位置。点击任意一侧或按 **Tab** 切换要标记的照片，黄色下划线标出当前侧。再按 **C** 或 **Esc** 返回单图。对比时使用静态首帧，单侧解码长边最多 4096 像素，旋转和 EXIF 面板在单图模式下可用。

![双图对比与当前评分对象](docs/Compare.png)

### 数据和导出位置

- 评分与标记保存在本机 `~/Library/Application Support/Luma/Selections.sqlite3`，按文件路径识别。移动或重命名后标记不会跟随，替换同一路径的文件会沿用原标记。不会写入照片或生成旁车文件。
- 默认在来源目录新建「精选照片」（英文系统为 Luma Picks）。再导出会用新的编号目录。同名照片自动加编号，导出不覆盖原图。跨目录、来源目录只读或使用 **⌥⇧⌘E** 时可以指定位置。
- 导出直接复制原文件，保留原始格式和 EXIF 信息，包括照片中可能存在的位置数据。复制结束后会报告成功数量和失败项目。导出期间请等待复制完成再退出。

## 浏览与图片信息

- **切换图片**。Luma 在后台预读相邻两张图片，主图缓存最多保留四张，目标容量为 88 MiB。离开当前目录或打开新选区时重新加载。
- **排序**。按 S，按名称、拍摄时间、修改时间或文件大小排序。可选降序。缺少拍摄时间时使用修改时间。切换顺序会保留当前图片，所选排序方式在下次启动时沿用。
- **照片信息**。按 I 查看文件尺寸、色彩配置和可用的 EXIF 信息，包括相机、镜头、焦距、光圈、快门、ISO 和 GPS。所有信息都从本机读取。分享窗口截图前，留意是否包含位置数据。
- **沉浸模式**。按 H 隐藏工具栏和缩略图。移动鼠标可暂时显示控件，静止约两秒后再次隐藏。全屏时自动开启，按 Esc 退出。
- **GIF**。打开后循环播放。按 K 暂停或继续，按逗号和句号逐帧浏览。逐帧操作会暂停播放。

![EXIF 信息面板示例，使用测试图片和模拟拍摄参数](docs/Inspector.png)

## 配合 Cove

[Cove](https://github.com/DoubleYellow-key/Cove) 是同一作者的 macOS 双栏文件管理器，支持文件整理和磁盘空间分析。Luma 可以独立运行。

**以下联动需要 Cove 1.3.1 或更高版本和 Luma 1.1 或更高版本。Cove 1.2.1 尚不包含此功能。**

在 Cove 选中一张或多张图片，按空格打开独立的 Luma 预览窗口。按 ← → 切换，空格或 Esc 关闭。选中多张图片只浏览选中项。右键选择「用 Luma 打开」可进入完整窗口。

在 Cove 的「设置 → 快速查看」中可以关闭「优先使用 Luma 预览图片」。其他文件或未安装兼容版本的 Luma 时使用系统快速查看。在 Luma 按 ⌘R 可在默认文件管理器中定位当前图片。

## 快捷键

| 操作 | 按键或手势 |
| --- | --- |
| 打开图片或文件夹 | ⌘O |
| 上一张 / 下一张 | ← / →，或 Shift + 空格 / 空格 |
| 切换图片 | 适应窗口时用触控板双指横滑，或点底部缩略图 |
| 第一张 / 最后一张 | Home / End |
| 放大 / 缩小 | + / −、触控板捏合、鼠标滚轮 |
| 平移 | 放大后拖动或用触控板双指滚动 |
| 适应窗口 / 实际像素 | 0 / 1，双击在两种模式间切换 |
| 顺时针旋转 | R |
| 全屏 / 退出全屏 | F / Esc |
| 切换信息面板 / 沉浸模式 | I / H |
| 排序 | S |
| 播放或暂停 GIF / 上一帧 / 下一帧 | K / , / . |
| 在默认文件管理器中显示 | ⌘R |
| 选片 / 按标记和星级筛选 | B / ⌘L |
| 评分 / 清除评分（选片时） | 1–5 / 0 |
| 保留 / 淘汰 / 取消标记 | P / X / U |
| 撤销上一次评分或标记 | ⌘Z |
| 双图对比 / 选择操作侧 | C / Tab |
| 导出保留 / 选择导出位置 | ⇧⌘E / ⌥⇧⌘E |

## 从源码构建

在装好 Apple Command Line Tools 的 Mac 上，进入项目根目录。测试会生成临时图片，构建脚本按当前 Mac 的架构生成 `Luma.app`。

```sh
./test.sh
./build.sh
open Luma.app
```

## 反馈与许可

在 [Issues](https://github.com/DoubleYellow-key/Luma/issues) 中注明 macOS 和 Luma 版本、图片格式和复现步骤。附图前请遮住文件路径、位置和其他私人信息。

Copyright © 2026 DoubleYellow-key · [MIT 许可证](LICENSE)。发布包内的许可原文位于 `Luma.app/Contents/Resources/LICENSE`。
