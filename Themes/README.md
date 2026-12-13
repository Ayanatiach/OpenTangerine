# Themes

Every folder ending in `.otheme` is a theme pack: a `theme.json` manifest and an optional `preview.png`. Packs are data only and can't run code.

Built-in packs (folder name, display name):

- `tangerine.otheme`: Tangerine Sunset
- `liquid-glass.otheme`: Liquid Glass
- `cyber-cyan.otheme`: Cyber Cyan
- `neon-violet.otheme`: Neon Violet
- `emerald-mint.otheme`: Emerald Mint
- `solar-gold.otheme`: Solar Gold
- `monochrome.otheme`: Monochrome

These mirror the themes compiled into the app (`Sources/OpenTangerine/ThemeEngine/BuiltinThemes.swift`), and CI checks that they match. Change the Swift file and re-export instead of editing them by hand:

```sh
swift run -c release OpenTangerine --export-builtin-themes Themes
```

- `_template.otheme`: copy it to start your own theme.
- `schema/`: the JSON Schema used by editors and CI.

See [../docs/THEMES.md](../docs/THEMES.md) for the full guide and [../CONTRIBUTING.md](../CONTRIBUTING.md) for how to submit.
