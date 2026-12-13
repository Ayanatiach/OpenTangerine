# Liquid Glass rework & open theme packs — implementation plan

Target: v1.2.0. Status: shipped in 1.2.0 (see [As shipped](#as-shipped) for differences from this plan).

## Goals
1. Liquid Glass looks and behaves like Apple's: real refraction, specular rim, adaptive tint, interactive hover and press.
2. Follow macOS System Settings live on every surface: Reduce Transparency, Increase Contrast, Reduce Motion, light/dark, accent color, and (macOS 26.1+) the Clear/Tinted glass preference.
3. Remove the transparency slider, its presets, the "Sync with macOS System Settings" toggle and the menu-bar "% Transparent" line.
4. Themes become data-only packs anyone can make, share and submit. The repo gets the docs, schema, templates and CI an open project needs.

## Findings (current code)
- Theme system: `OpenTangerine.swift` 1710–1871. `ThemePreset` enum (7 cases, colors hard-coded), `ThemeManager` (UserDefaults keys `OpenTangerine.selectedThemePreset`, `OpenTangerine.liquidGlassOpacity`, `OpenTangerine.syncWithSystemSettings`; already observes `NSWorkspace.accessibilityDisplayOptionsDidChangeNotification`), `Theme` facade.
- `LiquidWindowBackground` (1873–1931) is the background of ~12 windows: AudioConversion 1444, 1760; BackgroundRemoval 589; FileIconEditor 488, 944; OpenTangerine 1578, 2708, 3037, 3642, 4108, 4508; PhotoPDFStudio 625; VideoConversion 1105. Changing it changes every window.
- Raw materials outside it: PhotoPDFStudio 617, 1645 (`.ultraThinMaterial` cards); OpenTangerine 1915, 2113.
- Wheel: `RadialWheelView` 2053–2140 (glow + disc), slice view ~2188–2265 (hover fill/stroke), `WheelHub` 2276–2300. Hover and commit are state-driven (`hoveredID`, `committedID`) from the drag monitor; slices use `allowsHitTesting(false)`, so system pointer interactivity will not fire by itself.
- Windows: `WheelPanel` 2334 (borderless, clear, `hasShadow = false`); editor windows built at 5239–5265 (clear background, 18pt continuous mask on the hosting layer).
- Settings: `ThemeSettingsView` 3767–4185 (theme grid; slider + presets 3816–3929; preview disc; sync toggle card 3933–3965; reset 4052–4057; `presetOpacityButton` 4171).
- Menu bar: 5960–5975 (theme list + "Glass: N% Transparent").
- `--test-stability` 5570–5590 touches `effectiveGlassOpacity` and `liquidGlassOpacity`.
- `theme.currentTheme == .monochrome ? .black : .white` appears ~20 times to pick text color on accent fills.
- Build: Package.swift tools 5.9, macOS 13. `scripts/package_app.sh` copies only the binary, not a SwiftPM resource bundle, so built-in themes must not depend on `Bundle.module`.

## Architecture

### Rendering tiers
| Tier | When | Result |
|---|---|---|
| A | macOS 26+, built with Xcode 26 (Swift 6.2+) | System Liquid Glass: SwiftUI `glassEffect(_:in:)`, `GlassEffectContainer`, `glassEffectID(_:in:)`. Real lensing, specular highlights, adaptive tint. The system itself applies Reduce Transparency, Increase Contrast and the Clear/Tinted preference. |
| B | macOS 13–15, or an older toolchain | `NSVisualEffectView` behind-window blur + layered highlights (below). No true refraction: a window cannot sample other apps' pixels without Screen Recording permission, so the lens edge is approximated. |
| C | Reduce Transparency ON, any OS | Opaque: `windowBackgroundColor` fill, 1pt separator rim, no blur, glow or sheen. Tier A gets this from the system; tier B must do it explicitly. |

Guard every tier A call with `#if compiler(>=6.2)` and `if #available(macOS 26.0, *)`, so the project still builds on Xcode 15/16 (tier B only).

### New files (Sources/OpenTangerine/)
- `Glass/SystemAppearance.swift` — `@MainActor final class SystemAppearance: ObservableObject`, publishing `reduceTransparency`, `increaseContrast`, `reduceMotion`, `isDark`, `accentColor`. Sources: `NSWorkspace.shared.accessibilityDisplayShould…` + `accessibilityDisplayOptionsDidChangeNotification`; KVO on `NSApp.effectiveAppearance`; `NSColor.systemColorsDidChangeNotification` for the accent. Replaces the observer now inside ThemeManager.
- `Glass/GlassSurface.swift` — the one API every view uses: `GlassSurface<S: Shape>` with `shape`, `role: .panel | .control | .chrome`, `tint: Color?`, `isHovered`, `isPressed`, `highlightAngle: Angle?`, plus a `.glassSurface(in:role:…)` modifier. Picks the tier from `SystemAppearance` and the theme's material.
- `Glass/VisualEffectBackdrop.swift` — `NSViewRepresentable` around `NSVisualEffectView` (`blendingMode = .behindWindow`, `state = .active`, material `.hudWindow` in dark / `.popover` in light). Shape it with `maskImage` built from the shape's path: clipShape/CALayer masks don't reliably clip behind-window blur.
- `Glass/SpecularRim.swift` — tier B layers: (1) tint wash 6–10%; (2) top highlight, white elliptical gradient 0.18→0 over the top ~35%; (3) specular rim, 1pt `AngularGradient` stroke, brightest (0.9) at `highlightAngle` (default −135°, light from top-left) fading to 0.12, plus a 0.5pt dark inner line for edge definition; (4) lens-edge band, 4–6pt inner stroke, soft white→clear, blurred 2pt; (5) drop shadow 0.18, radius 18, y 8. With Increase Contrast: rim 1.5pt `labelColor` at 0.55, drop layers 1, 2 and 4.
- `Themes/ThemePack.swift` — Codable model + validation (format below).
- `Themes/BuiltinThemes.swift` — the 7 shipped themes as `ThemePack` values. Single source of truth; avoids the resource-bundle problem.
- `Themes/ThemeRegistry.swift` — loads built-ins + user packs, publishes `[ThemePack]` and invalid packs with reasons, watches the user folder (`DispatchSource.makeFileSystemObjectSource`) for live reload.

### ThemeManager changes
- `currentTheme: ThemePreset` → `currentThemeID: String` + computed `current: ThemePack`.
- Expose `accent`, `accentLight`, `onAccent`, `material`, `glassVariant`, `glassTint`, `wheelGlow`, `usesGlass`.
- Delete `liquidGlassOpacity`, `syncWithSystemSettings`, `effectiveGlassOpacity`, `transparencyPercentage`, `Theme.glassOpacity`, `isLiquidGlass`.
- Migration on first 1.2.0 launch: map old `selectedThemePreset` raw values ("Tangerine", "Liquid Glass", …) to new ids; `removeObject` for `liquidGlassOpacity` and `syncWithSystemSettings`; set `OpenTangerine.themeSchemaMigrated = 1`.

### The Liquid Glass theme
- Material `glass`, variant `regular`, no tint (Apple's default look), accent `"system"`, meaning the user's macOS accent color (`NSColor.controlAccentColor`), which changes live from System Settings → Appearance.
- The cyan/purple glow, cyan/purple rim gradient and cyan shadow are removed.

### Which surfaces get glass
- Small floating panels (wheel, settings, inspectors, metadata editors, update window): full glass, `role: .panel`.
- Large content windows (Photo PDF Studio, Background Removal, Icon Editor canvas): glass on chrome only (header, toolbar, sidebar), `role: .chrome`; the content area stays on `windowBackgroundColor` / regular material so images stay legible. This follows Apple's guidance that Liquid Glass is the control layer floating above content.
- Non-glass themes (`frosted`) keep today's look through the same API; `solid` is an opaque card.

### Wheel behavior
- Tier A: put disc, hub and the hovered slice in `GlassEffectContainer(spacing: 14)`. The hovered slice gets its own glass (`.regular.tint(accent.opacity(0.35))`) with `glassEffectID(slice.id, in: namespace)`, so it morphs out of the disc on hover and back on exit. Unhovered slices are not separate glass shapes (GPU cost, visual noise): they are vibrant labels plus 0.5pt separators on the disc.
- Tiers A and B: the specular highlight follows the pointer (`highlightAngle` = hovered slice's mid angle, or the live pointer angle).
- Commit (press): committed slice scales 1.0 → 0.94 → 1.0 with a spring (response 0.25, damping 0.6) + the existing haptic; the hub ring flashes the accent.
- Reduce Motion: no morph, no spring, 0.12s crossfade. Reduce Transparency: tier C disc, accent-filled hovered slice.
- Text: `.foregroundStyle(.primary)` with vibrancy on glass; `theme.onAccent` on accent fills (replaces every `== .monochrome` ternary).
- `WheelPanel.hasShadow` stays false; the glass draws its own shadow.

### Settings and menu bar
- Delete: slider, presets, `presetOpacityButton`, sync toggle card, opacity reset, opacity-driven preview.
- Theme grid driven by `ThemeRegistry` (built-in + installed). Cards show author and a "Community" badge for non-built-ins; invalid packs are listed greyed with the reason.
- New read-only "System Appearance" row: live chips for Reduce Transparency, Increase Contrast, Reduce Motion, Light/Dark; on macOS 26 a note that the glass style follows System Settings → Appearance. Button "Open Accessibility Settings" (existing URL).
- New theme actions: Open Themes Folder, Install Theme… (`NSOpenPanel` for `.otheme` folders, copies into the user folder), Reload.
- Menu bar: remove the "% Transparent" line.

## Theme pack format v1
A folder `<id>.otheme/` with `theme.json` (required, ≤ 64 KB) and `preview.png` (optional, ≤ 1 MB, ≤ 1024 px).
Locations: built-ins (compiled in) and `~/Library/Application Support/OpenTangerine/Themes/`.

```json
{
  "schemaVersion": 1,
  "id": "io.github.ayanatiach.tangerine",
  "name": "Tangerine Sunset",
  "version": "1.0.0",
  "author": { "name": "Ayanatiach", "url": "https://github.com/Ayanatiach" },
  "license": "MIT",
  "description": "Citrus orange with warm glow",
  "symbol": "sun.max.fill",
  "minAppVersion": "1.2.0",
  "colors": { "accent": "#F04D1F", "accentLight": "#FF8F3D", "onAccent": "#FFFFFF" },
  "material": { "kind": "frosted", "glassVariant": "regular", "tint": null },
  "wheel": { "glow": "#F04D1F6B" }
}
```

Rules:
- Colors: `#RRGGBB`, `#RRGGBBAA`, or `"system"` (accent only).
- `material.kind`: `glass` | `frosted` | `solid`. `glassVariant`: `regular` | `clear`.
- `onAccent` optional; if missing, black or white by contrast. If given with contrast < 4.5:1 against accent, the app overrides it and logs a warning.
- `id` reverse-DNS and unique; a user pack reusing a built-in id is rejected.
- Unknown keys are ignored; `schemaVersion` above the supported one → shown as "needs a newer OpenTangerine".
- Data only: no scripts, no fonts, nothing fetched from the network. Symlinks resolving outside the pack folder are rejected. At most 200 packs are scanned. A broken pack never crashes the app.
- Schema file: `Themes/schema/otheme-v1.schema.json`.

## Open-source deliverables
- `Themes/` in the repo: the 7 built-ins exported as `.otheme` folders (generated by `OpenTangerine --export-builtin-themes <dir>`; CI checks they match), `Themes/_template.otheme/`, and the schema.
- `docs/THEMES.md`: authoring guide (fields, testing with live reload, screenshots, submitting a PR).
- `CONTRIBUTING.md`: build/run, `--test-stability`, code layout, PR checklist, theme submission flow.
- `CODE_OF_CONDUCT.md` (Contributor Covenant 2.1).
- `.github/ISSUE_TEMPLATE/` (bug, feature, theme submission) and `.github/PULL_REQUEST_TEMPLATE.md`.
- `.github/workflows/ci.yml`: macOS job runs `swift build` + `--test-stability`; Ubuntu job validates every `Themes/**/theme.json` against the schema.
- Licensing: code stays MIT. Community themes must declare MIT, CC0-1.0 or CC-BY-4.0.
- README: new Liquid Glass description, "Themes & community packs" section, links to THEMES.md and CONTRIBUTING.md. CHANGELOG entry for 1.2.0; bump version strings (README badges, install links, updater).

## Implementation steps (each ends with a check)
Builds run on the Mac (`swift build`), not in the Linux shell.
1. `SystemAppearance.swift`; move the observer out of ThemeManager. Check: builds; flipping Reduce Transparency in System Settings updates a debug label live.
2. `ThemePack`, `BuiltinThemes`, `ThemeRegistry` (no UI yet). Port the 7 enum themes 1:1 (Liquid Glass → glass + system accent). Check: `--test-stability` iterates the registry; encode→decode round-trips equal.
3. ThemeManager refactor + migration; replace `ThemePreset` usages and every `== .monochrome` ternary with `theme.onAccent`. Check: `grep -rn "ThemePreset\|liquidGlassOpacity\|effectiveGlassOpacity\|transparencyPercentage\|syncWithSystemSettings" Sources` matches only migration code.
4. Glass layer: `VisualEffectBackdrop`, `SpecularRim`, `GlassSurface` with tiers A/B/C, plus a `--glass-gallery` debug window showing panel/control/chrome. Check: builds with Xcode 26; gallery looks right with RT off/on and Increase Contrast on. Verify early that glass in a borderless clear window samples what's behind it; if SwiftUI `glassEffect` doesn't, host the surface in `NSGlassEffectView`.
5. Rebuild `LiquidWindowBackground` on `GlassSurface` (keep the name as a thin wrapper so the 12 call sites don't change), set roles per window, replace the 4 raw `.ultraThinMaterial` uses. Check: open every window under Liquid Glass, Tangerine, RT on, Increase Contrast on.
6. Wheel per "Wheel behavior". Check: hover morph, pointer-following rim, press squish, Reduce Motion crossfade, RT opaque.
7. Settings + menu bar cleanup and new sections. Check: no slider anywhere; system chips update live.
8. User theme packs: folder creation, Install Theme…, live reload, invalid-pack display, `--export-builtin-themes`. Check: dropping `_template.otheme` into the folder shows it without relaunch; corrupt JSON shows as invalid, no crash.
9. Repo files, README, CHANGELOG 1.2.0, version bump. Check: every `Themes/**/theme.json` validates against the schema; links resolve.
10. Verify: `swift build -c release`, `--test-stability`, `/usr/bin/leaks` after 50 wheel open/close cycles, `scripts/package_app.sh` universal build.

## Risks
- Tier A needs the macOS 26 SDK (Xcode 26). With an older Xcode the app builds tier B only.
- Glass inside the borderless clear `WheelPanel` must sample the desktop/Finder behind it; check in step 4 before building the wheel on it.
- Tier B cannot refract real background content; it is close to Apple's look, not identical. The README should say so.
- Several live glass shapes cost GPU; keep the wheel to at most 3 at once.

## As shipped
Differences between this plan and 1.2.0:
- The `onAccent` contrast threshold is 3:1 (bold UI labels), not 4.5:1.
- Large content windows use full-window glass for now. Toolbar-only glass is not done yet.
- Unhovered wheel slices are not separate glass. Only the hovered slice is.
- `preview.png` is not displayed in the app yet.
- Double-click install of an `.otheme` folder is not done yet. Use Install Theme… or the Themes folder.
