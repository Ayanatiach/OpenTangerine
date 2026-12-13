//
//  BuiltinThemes.swift
//  OpenTangerine
//
//  The themes that ship with the app, written in the same format as community
//  packs. Themes/*.otheme in the repo holds the same data as theme.json files.
//

import Foundation

enum BuiltinThemes {
    static let tangerine = make(
        slug: "tangerine", name: "Tangerine Sunset",
        description: "Citrus orange with warm glow", symbol: "sun.max.fill",
        accent: "#F04D1F", accentLight: "#FF8F3D", onAccent: "#FFFFFF",
        material: .frosted, glow: "#F04D1F6B"
    )

    static let liquidGlass = make(
        slug: "liquid-glass", name: "Liquid Glass",
        description: "Apple Liquid Glass in your Mac's accent color", symbol: "drop.fill",
        accent: "system", accentLight: nil, onAccent: nil,
        material: .glass, glow: nil
    )

    static let cyberCyan = make(
        slug: "cyber-cyan", name: "Cyber Cyan",
        description: "Vibrant electric neon cyan", symbol: "bolt.fill",
        accent: "#00D9F2", accentLight: "#73F2FF", onAccent: nil,
        material: .frosted, glow: "#00D9F26B"
    )

    static let neonViolet = make(
        slug: "neon-violet", name: "Neon Violet",
        description: "Luminous ultraviolet & magenta", symbol: "sparkles",
        accent: "#AD52FA", accentLight: "#E085FF", onAccent: "#FFFFFF",
        material: .frosted, glow: "#AD52FA6B"
    )

    static let emeraldMint = make(
        slug: "emerald-mint", name: "Emerald Mint",
        description: "Fresh botanical mint & emerald", symbol: "leaf.fill",
        accent: "#14CC85", accentLight: "#66F0B8", onAccent: nil,
        material: .frosted, glow: "#14CC856B"
    )

    static let solarGold = make(
        slug: "solar-gold", name: "Solar Gold",
        description: "Radiant amber & golden warmth", symbol: "flame.fill",
        accent: "#FAA81F", accentLight: "#FFD161", onAccent: nil,
        material: .frosted, glow: "#FAA81F6B"
    )

    static let monochrome = make(
        slug: "monochrome", name: "Monochrome",
        description: "Clean minimalist slate & frosty white", symbol: "circle.lefthalf.filled",
        accent: "#EBEBEB", accentLight: "#FFFFFF", onAccent: "#000000",
        material: .frosted, glow: "#EBEBEB6B"
    )

    static let all: [ThemePack] = [tangerine, liquidGlass, cyberCyan, neonViolet, emeraldMint, solarGold, monochrome]

    /// Names stored by OpenTangerine 1.1 and earlier, mapped to the new ids.
    static let legacyNames: [String: String] = [
        "Tangerine": tangerine.id,
        "Liquid Glass": liquidGlass.id,
        "Cyber Cyan": cyberCyan.id,
        "Neon Violet": neonViolet.id,
        "Emerald Mint": emeraldMint.id,
        "Solar Gold": solarGold.id,
        "Monochrome": monochrome.id
    ]

    private static func make(
        slug: String, name: String, description: String, symbol: String,
        accent: String, accentLight: String?, onAccent: String?,
        material: ThemePack.MaterialKind, glow: String?
    ) -> ThemePack {
        var pack = ThemePack(
            schemaVersion: 1,
            id: "io.github.ayanatiach.\(slug)",
            name: name,
            version: "1.0.0",
            author: ThemePack.Author(name: "Ayanatiach", url: "https://github.com/Ayanatiach"),
            license: "MIT",
            description: description,
            symbol: symbol,
            minAppVersion: "1.2.0",
            colors: ThemePack.Colors(accent: accent, accentLight: accentLight, onAccent: onAccent),
            material: ThemePack.Material(kind: material, glassVariant: material == .glass ? .regular : nil, tint: nil),
            wheel: glow.map { ThemePack.Wheel(glow: $0) }
        )
        pack.isBuiltIn = true
        return pack
    }
}
