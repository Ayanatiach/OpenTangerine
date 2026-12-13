# Contributing to OpenTangerine

Thanks for helping. OpenTangerine is a small, open project and every kind of help is welcome. By taking part you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Ways to help

- **Report bugs.** Open an issue with your macOS version, OpenTangerine version, and steps to reproduce.
- **Suggest or build features.** Open an issue first for anything big, so we can agree on the idea before you spend time.
- **Make themes.** Themes are small JSON packs and a great first contribution. See [docs/THEMES.md](docs/THEMES.md).
- **Improve docs.** Fix a typo, clarify a step, add a missing detail.

## Build and run

You need macOS 13 or later and Xcode 15 or later (Swift 5.9+). To compile Apple's real Liquid Glass you need Xcode 26 or newer. With older Xcode the app builds fine and uses the emulated glass.

```bash
git clone https://github.com/Ayanatiach/OpenTangerine.git
cd OpenTangerine

swift build                  # debug build
swift run -c release         # build and run
./scripts/package_app.sh     # universal (arm64 + x86_64) .app and zip in ./dist
./scripts/package_app.sh --native   # host architecture only
```

OpenTangerine is a menu-bar app. Look for its icon in the menu bar. It needs Accessibility / Input Monitoring permission to see Shift-drags in Finder.

## Self-test

Run this before you open a pull request:

```bash
swift run -c release OpenTangerine --test-stability
```

It checks theme switching, theme JSON round-trips, validation rules, color parsing and version comparison, among other things. Add checks there when you add behaviour that is easy to break.

## Project layout

```
Package.swift                          SwiftPM manifest
Sources/OpenTangerine/
  OpenTangerine.swift                  App, drag monitor, radial wheel, settings UI
  AudioConversion.swift                Audio transcoding and tag editor
  VideoConversion.swift                Video transcoding and inspector
  PhotoPDFStudio.swift                 Multi-photo to PDF studio
  FileIconEditor.swift                 Custom file and folder icon editor
  BackgroundRemoval.swift              Background removal tools
  ThemeEngine/                         ThemePack format, built-in themes, registry, manager, SystemAppearance
  Glass/                               GlassSurface and VisualEffectBackdrop: the material for every surface
Themes/                                Built-in themes (generated), _template.otheme, and the JSON schema
scripts/                               package_app.sh and validate_themes.py
docs/                                  THEMES.md and design notes
.github/                               CI workflow, issue and pull request templates
```

## Code conventions

- **Surfaces.** Use `GlassSurface` (or `LiquidWindowBackground` for window backgrounds) for every new surface. Never use raw `.ultraThinMaterial` or similar. This keeps every theme and accessibility setting working.
- **Accessibility state.** Read Reduce Transparency, Increase Contrast, Reduce Motion, dark mode and the accent color from `SystemAppearance`. Do not query `NSWorkspace` directly in views.
- **Text on accent fills.** Use `theme.onAccent`. Do not hard-code white or black, and do not special-case a theme.
- **Motion.** Respect Reduce Motion. Skip or shorten animations when `SystemAppearance.reduceMotion` is true.
- **Memory.** The app is careful about memory. Use `[weak self]` in closures, call `MemoryOptimizer.reclaimMemory()` after heavy work, and tear down views and observers when a window is dismissed.
- **Themes.** The built-in packs in `Themes/` are generated from `BuiltinThemes.swift`. Change the Swift, then run `swift run -c release OpenTangerine --export-builtin-themes Themes`.
- **Commit messages.** Follow the repo style: a short type prefix and a summary, for example `feat: add sepia filter to photo studio` or `fix: crash when closing the icon editor`.

## Pull request checklist

- [ ] `swift build` passes.
- [ ] `swift run -c release OpenTangerine --test-stability` passes.
- [ ] New surfaces use `GlassSurface` or `LiquidWindowBackground`.
- [ ] I tried the change with Reduce Transparency on, and with Increase Contrast on.
- [ ] Any theme changes pass `python3 scripts/validate_themes.py`.
- [ ] `CHANGELOG.md` is updated.

CI validates themes on every pull request, builds the app on macOS, checks that the built-in themes match the Swift source, and runs the self-test.

To submit a theme, add `Themes/<your-theme>.otheme/` with a `theme.json` and a `preview.png`. See [docs/THEMES.md](docs/THEMES.md#sharing-and-submitting).

## Releases

The maintainer cuts releases. Please do not bump version numbers in your pull request.

## License

OpenTangerine is MIT licensed. By contributing, you agree that your contribution is released under the [MIT license](LICENSE). Community themes must use MIT, CC0-1.0 or CC-BY-4.0.
