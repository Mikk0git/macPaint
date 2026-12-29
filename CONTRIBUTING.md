# Contributing to MacPaint

Contributions are welcome! Whether it's fixing a pixel-level rendering quirk, adding a missing Windows 10 MS Paint shortcut, or improving macOS integration, feel free to open an issue or pull request.

## Development Setup

1. Clone the repository:
   ```bash
   git clone https://github.com/mikk0git/MacPaint.git
   cd MacPaint
   ```
2. Build and run the app:
   ```bash
   ./scripts/build_app.sh debug
   open build/MacPaint.app
   ```
3. Run the unit test suite:
   ```bash
   swift test
   ```

## Guidelines

- Keep the project **zero-dependency** (pure Swift, SwiftUI, AppKit, CoreGraphics, ImageIO).
- Preserve faithful **Windows 10 MS Paint** UX and pixel-exact raster behavior.
- Add or update unit tests in `Tests/MacPaintTests/` for any changes to `Engine/` or `Models/`.
- Ensure both `swift test` and `./scripts/build_app.sh debug` pass with zero errors before opening a PR.
