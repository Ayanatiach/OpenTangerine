# Making OpenTangerine themes

A theme is a small folder with one JSON file. It changes the accent color, the material of the wheel and windows, and the wheel glow. A theme is data only. It cannot run code.

This guide matches OpenTangerine 1.2.0 (theme `schemaVersion` 1).

## Quick start

1. Copy [`Themes/_template.otheme`](../Themes/_template.otheme) to a new folder name that ends in `.otheme`, for example `my-theme.otheme`.
2. Put the folder in the Themes folder:
   `~/Library/Application Support/OpenTangerine/Themes/`
   The quickest way is **menu bar → Theme & Appearance Settings… (⌘,) → Community Themes → Open Themes Folder**. You can also click **Install Theme…** and pick the folder. The app copies it for you.
3. Open `my-theme.otheme/theme.json` in any editor. Change `id`, `name`, `author` and the colors.
4. Save. The app notices the change and reloads within about 0.3 seconds. Pick your theme in Settings and keep editing. You see the result live.

If a pack is broken, it appears in the **Community Themes** section with the reason. The app keeps your selection while you fix it. **Reload** forces a rescan.

## Complete example

```json
{
  "$schema": "../schema/otheme-v1.schema.json",
  "schemaVersion": 1,
  "id": "io.github.yourname.midnight-plum",
  "name": "Midnight Plum",
  "version": "1.0.0",
  "author": { "name": "Your Name", "url": "https://github.com/yourname" },
  "license": "CC0-1.0",
  "description": "Deep plum accent on clear glass",
  "symbol": "moon.stars.fill",
  "minAppVersion": "1.2.0",
  "colors": {
    "accent": "#8E3B9E",
    "accentLight": "#C07AD0",
    "onAccent": "#FFFFFF"
  },
  "material": {
    "kind": "glass",
    "glassVariant": "clear",
    "tint": "#8E3B9E26"
  },
  "wheel": { "glow": "#8E3B9E6B" }
}
```

The `"$schema"` line gives you autocomplete and error checking in editors such as VS Code. The app ignores it, and it ignores any other key it does not know.

## theme.json reference

| Field | Required? | Format | What it does |
|---|---|---|---|
| `schemaVersion` | Yes | Integer, `1` | Format version. A higher number is rejected as "made for a newer OpenTangerine". |
| `id` | Yes | Lowercase reverse-DNS, such as `io.github.yourname.my-theme` | Unique name of the theme. The app stores your choice by id. |
| `name` | Yes | Text, 1 to 40 characters | Shown on the theme card. |
| `version` | Yes | Text, such as `1.0.0` | Your own version of the theme. |
| `author` | Yes | Object | Who made it. |
| `author.name` | Yes | Text | Your name or handle. |
| `author.url` | No | URL text | Your profile or site. |
| `license` | Yes | `MIT`, `CC0-1.0` or `CC-BY-4.0` | License of the theme. The app only checks that it is not empty. The project accepts the three listed. |
| `description` | Yes | Text | One short line about the look. |
| `symbol` | No | SF Symbol name | Icon on the theme card. Falls back to `paintpalette.fill` if the name is unknown. |
| `minAppVersion` | No | Dotted version, such as `1.2.0` | The theme is rejected on older app versions. |
| `colors` | Yes | Object | See [Colors](#colors). |
| `colors.accent` | Yes | `#RRGGBB`, `#RRGGBBAA` or `"system"` | Main accent. `"system"` follows the Mac's accent color. |
| `colors.accentLight` | No | `#RRGGBB` or `#RRGGBBAA` | Lighter accent for gradients and highlights. Derived from `accent` when omitted. |
| `colors.onAccent` | No | `#RRGGBB` or `#RRGGBBAA` | Color of text and icons drawn on accent fills. Picked for you when omitted. |
| `material` | Yes | Object | See [Materials](#materials). |
| `material.kind` | Yes | `glass`, `frosted` or `solid` | The surface style of windows and the wheel. |
| `material.glassVariant` | No | `regular` or `clear` | Glass style when `kind` is `glass`. Default `regular`. |
| `material.tint` | No | `#RRGGBBAA` (or `#RRGGBB`) | Color laid over the material. |
| `wheel` | No | Object | Wheel options. |
| `wheel.glow` | No | `#RRGGBB` or `#RRGGBBAA` | Ambient glow behind the radial wheel. Omit for none. |

`preview.png` is an optional file next to `theme.json`. See [Sharing and submitting](#sharing-and-submitting).

## Colors

- Write colors as `#RRGGBB` or `#RRGGBBAA`. The last two digits are opacity (`FF` is solid, `80` is about half).
- `colors.accent` also accepts `"system"`. Then the theme uses whatever accent color the person picked in System Settings → Appearance, and follows it live. The built-in Liquid Glass theme does this.
- `accentLight` is optional. If you leave it out, the app blends your accent 35% toward white.
- `onAccent` is the color for labels and icons on top of accent fills. You can leave it out.
  - The app needs at least 3:1 contrast between `onAccent` and `accent` (the WCAG level for bold UI labels).
  - If `onAccent` is missing, or its contrast is below 3:1, the app picks white when white reaches 3:1 against the accent, and black otherwise.
  - With `"system"` the accent changes, so the text color is re-chosen each time.

## Materials

`material.kind` sets the surface of the wheel, windows and panels.

| Kind | On macOS 26 and later | On macOS 13 to 15 |
|---|---|---|
| `glass` | Apple's own Liquid Glass: real refraction, adapts to what is behind it. macOS applies Reduce Transparency, Increase Contrast and the Liquid Glass Clear/Tinted setting for you. | An emulated glass: background blur, a specular rim and a top sheen. It cannot refract, because an app cannot see other apps' pixels. It turns opaque when Reduce Transparency is on. |
| `frosted` | The classic OpenTangerine material: a frosted blur. | Same. It turns opaque when Reduce Transparency is on. |
| `solid` | Opaque surfaces. | Same. |

Apple's real Liquid Glass needs an app built with Xcode 26 or newer. A build from older Xcode shows the emulated glass on every macOS version.

**glassVariant** only matters for `glass`. `regular` is Apple's default look. `clear` is more see-through.

**tint** is a color laid over the material. Keep the alpha low, about 15% to 25% (hex `26` to `40`), for example `#8E3B9E26`. A strong tint hides the glass and can hurt text contrast.

## Wheel glow

`wheel.glow` draws a soft ambient glow behind the radial wheel. Use the accent color at roughly 40% alpha (`6B` in hex) for a subtle look. Leave it out for no glow. The Liquid Glass theme has none. The glow is hidden when Reduce Transparency is on.

## Accessibility

Your theme gets these for free. Do not try to work around them.

- **Reduce Transparency**: frosted and emulated glass become opaque, and the wheel glow is hidden.
- **Increase Contrast**: glass surfaces get stronger edges and drop the soft highlights.
- **Reduce Motion**: wheel animations are simplified.
- **Light and Dark mode**: surfaces adapt. Test both.

Tips: pick an accent that works on light and dark backgrounds, check that `onAccent` is readable, and keep tints light.

## Limits and safety

- `theme.json` must be 64 KB or smaller.
- At most 200 packs are scanned.
- The folder name must end in `.otheme`, and the pack must be a folder inside the Themes folder. A symlink that points outside the Themes folder is rejected.
- `theme.json` must be inside the pack.
- Each `id` must be unique. A pack cannot reuse the id of a built-in theme.
- Packs are data only. No code, no fonts, no network access.
- `preview.png`, if present, should be at most 1 MB and 1024 px on the longest side. The app does not display it yet. GitHub does.
- A broken pack never crashes the app. It is listed with the reason.

## Troubleshooting

These messages appear next to the pack name in **Community Themes**. Messages are copied from the app.

| Message | Fix |
|---|---|
| `Must be a folder inside the Themes folder` | The `.otheme` entry is not a real folder, or a symlink points outside the Themes folder. Copy the real folder in. |
| `theme.json must be inside the pack` | `theme.json` is a symlink to a file outside the pack. Use a normal file. |
| `Missing theme.json` | Put a file named exactly `theme.json` at the top of the `.otheme` folder, not in a subfolder. |
| `theme.json is larger than 64 KB` | Remove unneeded content. A theme needs well under 2 KB. |
| `theme.json could not be read` | The file is unreadable. Check its permissions and re-save it. |
| `theme.json is not valid JSON` | Look for a missing comma, a trailing comma, or a missing quote. Run the file through a JSON linter. |
| `Missing field <path>` (for example `Missing field colors.accent`) | Add the named required field. |
| `Wrong value for <path>` | The field has the wrong type, for example a number where text is needed. |
| `Invalid value for <path>` | The value is not allowed, for example an unknown `material.kind` or `material.glassVariant`. Use `glass`, `frosted`, `solid`, `regular` or `clear`. |
| `Made for a newer OpenTangerine (schemaVersion N)` | Set `schemaVersion` to `1`, or update the app. |
| `schemaVersion must be 1` | Set `schemaVersion` to `1`. |
| `id must be reverse-DNS in lowercase, like io.github.you.my-theme` | Use lowercase letters and digits, dots between parts, and at least two parts. Hyphens are allowed after the first part. No spaces or underscores. |
| `name must be 1 to 40 characters` | Shorten or fill in `name`. |
| `license is required (MIT, CC0-1.0 or CC-BY-4.0)` | Set `license` to one of the three. |
| `colors.accent must be #RRGGBB, #RRGGBBAA or "system"` | Fix the color. It needs a leading `#` and 6 or 8 hex digits. |
| `colors.accentLight must be #RRGGBB or #RRGGBBAA` | Same for the named field. |
| `colors.onAccent must be #RRGGBB or #RRGGBBAA` | Same. Note `"system"` is only allowed for `colors.accent`. |
| `material.tint must be #RRGGBB or #RRGGBBAA` | Same. |
| `wheel.glow must be #RRGGBB or #RRGGBBAA` | Same. |
| `Needs OpenTangerine X or newer` | Update the app, or lower `minAppVersion`. |
| `Another theme already uses the id <id>` | Change `id`. Ids must be unique, and cannot match a built-in theme or another pack. |

Other things to check:

- Theme not listed at all: the folder name must end in `.otheme`, and hidden folders (names starting with a dot) are skipped.
- Edits not showing: click **Reload**. If it is still wrong, quit and reopen the app.
- Glass looks flat: you are on macOS 13 to 15, the app was built with an older Xcode, or Reduce Transparency is on.

## Sharing and submitting

You can validate your theme before sharing:

```bash
python3 -m pip install jsonschema   # once
python3 scripts/validate_themes.py
```

Two ways to share:

1. **Pull request.** Fork the repo and add `Themes/<your-theme>.otheme/` with `theme.json` and a `preview.png` (a screenshot of the wheel or Settings with your theme, at most 1024 px and 1 MB). Run the validator. CI runs it again on every pull request. See [CONTRIBUTING.md](../CONTRIBUTING.md).
2. **Issue.** Open a "Theme submission" issue and attach your `.otheme` folder zipped. The maintainer can add it for you.

You can also just share the folder anywhere. Anyone can drop it into their Themes folder or use **Install Theme…**.

The seven built-in themes in `Themes/` are generated from `Sources/OpenTangerine/ThemeEngine/BuiltinThemes.swift`. Do not edit them by hand. To change one, edit the Swift and run:

```bash
swift run -c release OpenTangerine --export-builtin-themes Themes
```

## Licensing

Community themes accepted into this repository must use one of:

- `MIT`
- `CC0-1.0`
- `CC-BY-4.0`

Set it in the `license` field and make sure the theme is your own work. The app code is MIT licensed.
