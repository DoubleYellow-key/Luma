<div align="center">
  <img src="docs/Luma.png" width="96" alt="Luma">
  <h1>Luma</h1>
  <p>Open one photo. Browse the folder with ← and →, compare two shots side by side, and export your picks.</p>
  <p><a href="README.md">简体中文</a> · <strong>English</strong></p>
  <p>
    <a href="https://github.com/DoubleYellow-key/Luma/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/DoubleYellow-key/Luma?color=E9AD39"></a>
    <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-32343A">
    <img alt="Swift and AppKit" src="https://img.shields.io/badge/Swift-AppKit-E96638">
    <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-E9AD39"></a>
  </p>
  <p><strong><a href="https://github.com/DoubleYellow-key/Luma/releases/download/v1.2.0/Luma-1.2.0-macOS-arm64.zip">Download Luma 1.2.0 · Apple Silicon</a></strong> · <a href="https://github.com/DoubleYellow-key/Luma/releases">All releases</a> · <a href="#shortcuts">Shortcuts</a> · <a href="https://github.com/DoubleYellow-key/Luma/issues">Report an issue</a></p>
</div>

Luma is a native macOS image viewer built with Swift and AppKit. Open a file directly to browse nearby photos without importing a library. The interface follows your system language and supports English and Simplified Chinese.

![Luma showing a photo and its folder’s thumbnail strip](docs/Viewer.png)

## Install

1. On an Apple Silicon Mac running macOS 14 or later, download [Luma-1.2.0-macOS-arm64.zip](https://github.com/DoubleYellow-key/Luma/releases/download/v1.2.0/Luma-1.2.0-macOS-arm64.zip).
2. Unzip and drag `Luma.app` to Applications. Quit the previous version before replacing it.
3. Launch Luma and drop in an image or folder. Press **← / →** to browse, **B** to review, or **C** to compare adjacent shots.

The download is ad hoc signed and has not been notarized by Apple. Run this command in your download directory and compare the SHA-256 with the [release notes](https://github.com/DoubleYellow-key/Luma/releases/tag/v1.2.0). You can also [build from source](#build-from-source).

```sh
shasum -a 256 Luma-1.2.0-macOS-arm64.zip
```

## Browse

Open one image in Finder with **Open With → Luma**. The viewer starts on that image and wraps at the end of the folder. Names sort naturally, so 2 comes before 10. Opening a folder skips hidden items and nested folders. Opening multiple files limits navigation to that selection. If the other images are missing, use **⌘O** to open the folder directly.

To make Luma the default for one format, select an image in Finder, press **⌘I**, select Luma under **Open with**, then click **Change All**. Repeat for other formats as needed.

- **Zoom and move.** Pinch or scroll to zoom, drag to pan, and double-click to switch between fit and actual pixels. Swipe horizontally in fit mode to change photos. Rotation only affects the view.
- **Sort.** Press **S** to sort by name, capture time, modification time or size. Luma remembers the order. Files without capture dates use their modification dates.
- **Inspect.** Press **I** for dimensions, color profile and available EXIF metadata such as camera, lens, exposure and GPS. Check for private location data before sharing a screenshot.
- **Focus.** Press **H** to hide the controls. Moving the pointer briefly brings them back. Full screen starts in immersive mode.
- **Formats.** Luma uses macOS image decoders for JPEG, PNG, HEIC, WebP, GIF, TIFF, BMP and other supported formats. GIFs loop. Press **K** to pause or resume and **,** or **.** to step through frames. Other animations and multi-page images show only the first frame or page. The longest decoded edge is capped at 8192 pixels for stills and 3072 for GIFs.

![Image information with simulated shooting data](docs/Inspector.png)

## Review and export

1. Press **B** or click the star. Rate the photo with **1–5** or clear its rating with **0**. Use **⌘0** and **⌘1** for fit and actual pixels while reviewing.
2. Press **P** to pick, **X** to reject, **U** to clear the flag, or **⌘Z** to undo the last change. Flags and ratings are independent. Rejecting a shot leaves the file untouched.
3. Press **⌘L** to filter by flag or minimum rating. Enable auto-advance to move on after flagging. If the last match no longer qualifies, Luma returns to all photos.
4. Press **⇧⌘E** to copy all picks in the open folder or selection, including picks hidden by the filter. A star rating alone does not select a photo for export.

![Photo ratings, flags and the export button](docs/Review.png)

### Compare two photos

Press **C** to pin the current image on the left. Change the right image with the arrow keys or thumbnails. Zoom and pan stay linked. Click either side or press **Tab** to choose which photo to rate. The yellow underline marks the active side. Press **C** or **Esc** to return to that photo. Comparison uses still frames up to 4096 pixels per side on the longest edge. Return to single view for rotation and EXIF.

![Two photos with linked zoom and a fixed reference on the left](docs/Compare.png)

### Storage and privacy

Flags and ratings live in `~/Library/Application Support/Luma/Selections.sqlite3`. They are keyed by path. Moving or renaming a photo leaves the marks behind, and a replacement at the same path inherits them. Luma writes no marks to the originals or sidecar files.

Exports go into a new **Luma Picks** folder next to the source images. Duplicate names and repeated exports get numbered. Press **⌥⇧⌘E** to choose the parent folder. Luma also asks for a destination when sources span folders or the source directory is read-only. Copies retain all original metadata, including GPS. Wait for the completion report before quitting.

## Use with Cove

[Cove](https://github.com/DoubleYellow-key/Cove) is a dual-pane file manager for macOS with disk usage analysis. Luma runs independently.

**The optional preview integration requires Cove 1.3.1 or later and Luma 1.1 or later. Cove 1.2.1 does not include it.** In a compatible version, select images and press Space to preview them in a separate Luma window. Navigate with the arrows and close with Space or Esc. Choose **Open in Luma** for the full viewer. To return to system Quick Look, turn off Luma previews in **Cove → Settings → Quick Look**.

## Shortcuts

| Action | Keys |
| --- | --- |
| Open an image or folder | ⌘O |
| Previous / next photo | ← / → or Shift + Space / Space |
| First / last photo | Home / End |
| Zoom in / out | + / − |
| Fit / actual pixels | 0 / 1, or ⌘0 / ⌘1 in review mode |
| Rotate clockwise | R |
| Full screen / exit | F / Esc |
| Image information / immersive mode | I / H |
| Sort | S |
| Play or pause GIF / previous frame / next frame | K / , / . |
| Reveal in the default file manager | ⌘R |
| Review / filter | B / ⌘L |
| Rate / clear rating in review mode | 1–5 / 0 |
| Pick / reject / clear flag | P / X / U |
| Undo rating or flag | ⌘Z |
| Compare / switch active side | C / Tab |
| Export picks / choose destination | ⇧⌘E / ⌥⇧⌘E |

## Build from source

Install Apple Command Line Tools, then run the following in the project root. The tests generate temporary images. The build produces `Luma.app` for your Mac’s architecture.

```sh
./test.sh
./build.sh
open Luma.app
```

## Feedback and license

When [reporting an issue](https://github.com/DoubleYellow-key/Luma/issues), include the Luma and macOS versions, image format and steps to reproduce. Redact private paths and location data from screenshots.

Copyright © 2026 DoubleYellow-key · [MIT License](LICENSE). The app includes a copy in `Luma.app/Contents/Resources/LICENSE`.
