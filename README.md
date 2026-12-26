# Luma

原生 macOS 看图工具。打开一张图片，用 **← / →** 翻看同一文件夹里的图片，无需提前全选。直接为照片评分、对比和选片。旋转、缩放和标记都不会改动原图。

**macOS 14+ · Swift / AppKit / ImageIO / SQLite · 简体中文 / English**

![Luma 主窗口，当前图片及底部缩略图](docs/Viewer.png)

## 开始使用

打开 `Luma.app`，把一张图片或一个文件夹拖进窗口，也可以按 **⌘O** 选择。要从访达打开，右键图片，选择 **打开方式 → Luma**。Luma 不会自动更改默认看图应用。

- 单张图片会定位到它在文件夹里的位置。文件名按自然顺序排列，例如 1、2、10，末尾循环到开头。
- 文件夹会从第一张开始，跳过隐藏文件和子文件夹。选择多张图片时只浏览选中项。如果只能读取单张图片，请用 ⌘O 打开所在文件夹。
- 常见格式包括 JPEG、PNG、HEIC、WebP、GIF、TIFF 和 BMP。解码取决于系统支持，GIF 自动循环播放，其他动图和多页文件只显示首帧或第一页。静态图片解码长边上限为 8192 像素，GIF 为 3072 像素。
- 应用跟随系统语言。这份构建使用本地临时签名，未经 Apple 公证。

## 用 Luma 1.2 选片

1. 打开文件夹，按 **B** 或点顶部星星进入选片模式。按 **1–5** 评分，**0** 清除评分。普通浏览时 0 和 1 仍然是适应窗口和实际像素，选片时可用 **⌘0 / ⌘1**。
2. 按 **P** 保留，**X** 淘汰，**U** 取消标记。**⌘Z** 撤销本次打开后最近一次评分或标记。评分和保留状态独立，淘汰的照片仍留在原处。
3. 按 **⌘L** 或点击缩略图上方的「全部照片」按保留、淘汰、待定或最低星级筛选。可启用「标记后自动下一张」。如果最后一张不再符合条件，会返回全部照片。
4. 点击 **导出保留** 或按 **⇧⌘E**。导出范围是这次打开的全部照片中标为保留的原图，包括被当前筛选隐藏的保留项。仅打星不会导出。通过 Cove 多选打开时，范围限于这些选中项。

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

安装 Luma 1.1 及以上版本和 Cove 1.3.1 后，在 Cove 选中一张或多张图片，按空格打开独立的 Luma 预览窗口。按 ← → 切换，空格或 Esc 关闭。选中多张图片只浏览选中项。右键选择「用 Luma 打开」可进入完整窗口。

在 Cove 的「设置 → 快速查看」中可以关闭「优先使用 Luma 预览图片」。其他文件或未安装兼容版本的 Luma 时使用系统快速查看。在 Luma 按 ⌘R 可在默认文件管理器中定位当前图片。

## 快捷键

| 操作 | 按键或手势 |
| --- | --- |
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

## English

### Review and compare

Press **B** to review photos. Rate with **1–5**, clear the rating with **0**, pick with **P**, reject with **X**, or clear the flag with **U**. Rejection leaves the file untouched. Use **⌘Z** to undo the last edit, and **⌘L** to filter by flag or minimum rating. Ratings and flags are independent.

Press **C** to pin the current image on the left. Use the arrows to change the candidate on the right. Zoom and pan are linked. Click either side or use **Tab** to choose which image to rate. Press **C** again to return to the active photo. Comparison uses still frames.

**⇧⌘E** copies all explicitly picked originals in the current album, including picks hidden by a filter, into a new **Luma Picks** folder. **⌥⇧⌘E** lets you choose the parent directory. Repeated exports and duplicate names get numbered. Copies retain metadata, including GPS. Flags and ratings are kept locally by path in `~/Library/Application Support/Luma/Selections.sqlite3`. They do not follow moves or renames.

### Browse

Open one picture in Luma to browse its siblings with the **left and right arrow keys**. Use **⌘O**, drop an image or folder, or choose **Open With → Luma** in Finder. Multiple selected images form a separate list. Navigation wraps at either end. Use the thumbnail strip or swipe horizontally in fit mode. Pinch to zoom, drag to pan, double-click for actual pixels, and press **R** to rotate the view or **F** for full screen.

Luma leaves files unchanged. Press **S** to sort by name, capture date, modification date or file size. Missing capture dates fall back to modification dates. **H** toggles immersive viewing and **I** shows local image metadata, including GPS when available. GIFs loop automatically. Press **K** to pause or resume, and **,** or **.** to step between frames. Other animations and multi-page images show only their first frame or page. Decoding is limited to 8192 pixels on the long edge for stills and 3072 for GIFs.

In Cove 1.3.1, press Space on selected images to preview them in a separate Luma window. Close the preview with Space or Esc. Use **Open in Luma** for the full viewer. You can opt out in **Cove → Settings → Quick Look**.

The local build is ad hoc signed and has not been notarized by Apple.

## 构建与测试 / Build and test

在装有 Apple Command Line Tools 的 Mac 上运行以下命令。构建脚本生成当前架构的 Luma.app，测试使用临时生成的图片。

```sh
./test.sh
./build.sh
open Luma.app
```
