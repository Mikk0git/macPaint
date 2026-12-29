# MacPaint

[![Platform: macOS 14+](https://img.shields.io/badge/platform-macOS%2014%2B-blue.svg)](#requirements)
[![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-orange.svg)](#requirements)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

A native macOS clone of **Windows 10 MS Paint**, built in pure **Swift** (SwiftUI + AppKit + CoreGraphics) with zero external dependencies.

> **Disclaimer:** Unofficial open-source clone inspired by Windows 10 MS Paint. Not affiliated with Microsoft or Apple.

## Features

- **Faithful Windows 10 MS Paint UI**
  - Classic light Ribbon with **File** menu, **Home**, **View**, and contextual **Text** tabs, plus Quick Access Toolbar (*Save*, *Undo*, *Redo*).
  - Classic blue-gray workspace with white drop-shadowed canvas and interactive canvas resize handles.
  - Status bar with live cursor coordinates, active selection/shape size, canvas dimensions, and zoom slider (`12.5%` – `800%`).
- **Tools & Brushes**
  - **Pencil** (pixel-exact), **Fill with color** (fast scanline flood fill), **Text** (live resizable/movable text box + font family, size, Bold/Italic/Underline/Strikethrough, Opaque/Transparent background), **Eraser** (erases to Color 2 with live square preview), **Color picker** (auto-returns to previous tool), and **Magnifier**.
  - **All 9 Windows 10 Brushes:** Brush, Calligraphy 1 & 2, Airbrush, Oil brush, Crayon, Marker, Natural pencil, Watercolor brush.
  - Left-click uses **Color 1**; right-click uses **Color 2**.
- **All 23 Windows 10 Shapes**
  - Line, 2-stage Bézier **Curve**, Oval, Rectangle, Rounded rectangle, **Polygon**, Triangle, Right triangle, Diamond, Pentagon, Hexagon, 4 Arrows, 3 Stars, 3 Callouts, Heart, and Lightning.
  - Live editing with 8 resize handles before committing, `Shift` aspect/45° lock, and procedural **Outline** & **Fill** textures (*Solid, Crayon, Marker, Oil, Natural pencil, Watercolor*).
- **Selection, Clipboard & Image Transforms**
  - Rectangular & Free-form (lasso) selection, **Transparent selection**, Select all, Invert selection, Delete, arrow-key nudging, right-click context menu, and macOS clipboard integration (`Cut`, `Copy`, `Paste`, `Paste from...`).
  - **Crop**, **Resize and Skew** (`%`/`px`, aspect ratio lock, horizontal/vertical skew), **Rotate/Flip** (90° R/L, 180°, vertical/horizontal), and **Invert Colors**.
- **Colors & View**
  - 20 classic Windows 10 default colors, 10 custom slots, and classic **Edit Colors** dialog (48 basic colors, Hue/Sat spectrum, Luminance bar, RGB/HSL).
  - Crisp nearest-neighbor zoom, pinch-to-zoom, synchronized pixel **Rulers**, **Gridlines**, floating **Thumbnail** preview, and Full Screen.
- **File I/O & macOS Integration**
  - Open, Save, Save As (**PNG, JPEG, HEIC, WebP, BMP, GIF, TIFF**), Recent pictures, Drag & Drop images onto the canvas, Finder *Open With*, Image **Properties** (incl. Black & White mode), **Print**, custom `AppIcon.icns`, and unsaved changes prompt.

## Installation

### Download (macOS 14+ — Apple Silicon & Intel)
1. Download the latest **`MacPaint-x.x.x.dmg`** from [GitHub Releases](https://github.com/mikk0git/MacPaint/releases).
2. Open the `.dmg` and drag **MacPaint.app** into your **Applications** folder.
3. **First launch (unsigned app):** Because this open-source build is not notarized with a paid Apple Developer account, macOS Gatekeeper may block the first launch. To allow it once:
   - Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to MacPaint — *or* run:
     ```bash
     xattr -cr /Applications/MacPaint.app
     ```
4. To edit any photo, use **File → Open**, drag & drop the image onto the canvas, or right-click a photo in Finder and choose **Open With → MacPaint**.

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 5.9+ toolchain (Xcode Command Line Tools or Xcode)

## Build, Run & Test

```bash
# Debug build & package into build/MacPaint.app
./scripts/build_app.sh debug
open build/MacPaint.app

# Optimized release build
./scripts/build_app.sh release
open build/MacPaint.app

# Build drag-to-Applications .dmg installer
./scripts/build_dmg.sh
# Or Universal Binary (Apple Silicon + Intel) .dmg:
./scripts/build_dmg.sh --universal

# Run unit tests
swift test
```

## Project Structure

```text
MacPaint/
├── Package.swift
├── Sources/MacPaint/
│   ├── App/        # MacPaintApp entry point, menus, shortcuts, AppState
│   ├── Engine/     # BitmapCanvas, BrushEngine, ShapeRenderer, TransformEngine, HistoryManager
│   ├── Models/     # PaintTypes, SelectionState, ShapeType
│   └── Views/      # Ribbon, Win10Icons, CanvasNSView, Rulers, Thumbnail, StatusBar, Dialogs
├── Tests/MacPaintTests/
├── scripts/        # build_app.sh, generate_icon.swift
└── .github/        # CI workflow & issue templates
```

## Keyboard Shortcuts

| Action | Shortcut |
|---|---|
| New / Open / Save / Save As | `Cmd+N` / `Cmd+O` / `Cmd+S` / `Cmd+Shift+S` |
| Print / Image Properties | `Cmd+P` / `Cmd+E` |
| Undo / Redo | `Cmd+Z` / `Cmd+Shift+Z` (or `Cmd+Y`) |
| Cut / Copy / Paste / Select All | `Cmd+X` / `Cmd+C` / `Cmd+V` / `Cmd+A` |
| Crop / Resize & Skew / Invert Colors | `Cmd+Shift+X` / `Cmd+W` / `Cmd+Shift+I` |
| Increase / Decrease Tool Size | `Cmd+]` / `Cmd+[` |
| Zoom In / Out / 100% | `Cmd++` / `Cmd+-` / `Cmd+0` |
| Rulers / Gridlines | `Cmd+R` / `Cmd+G` |

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

This project is licensed under the [MIT License](LICENSE).
