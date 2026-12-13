//
//  ThemePack.swift
//  OpenTangerine
//
//  A theme pack is data only: a folder named <something>.otheme that holds a
//  theme.json manifest (and optionally preview.png). Packs cannot run code.
//  Format reference: Themes/schema/otheme-v1.schema.json and docs/THEMES.md.
//

import AppKit
import SwiftUI

public struct ThemePack: Codable, Identifiable, Hashable {
    public static let supportedSchemaVersion = 1

    public struct Author: Codable, Hashable {
        public var name: String
        public var url: String?
    }

    public struct Colors: Codable, Hashable {
        /// "#RRGGBB", "#RRGGBBAA", or "system" for the Mac's accent color.
        public var accent: String
        public var accentLight: String?
        /// Text/icon color drawn on top of accent fills. Picked automatically when omitted.
        public var onAccent: String?
    }

    public enum MaterialKind: String, Codable, Hashable {
        /// Apple Liquid Glass (macOS 26+), emulated on older macOS.
        case glass
        /// The classic OpenTangerine frosted material.
        case frosted
        /// Opaque cards, no transparency.
        case solid
    }

    public enum GlassVariant: String, Codable, Hashable {
        case regular
        case clear
    }

    public struct Material: Codable, Hashable {
        public var kind: MaterialKind
        public var glassVariant: GlassVariant?
        /// Optional tint laid over the glass, "#RRGGBBAA".
        public var tint: String?
    }

    public struct Wheel: Codable, Hashable {
        /// Ambient glow behind the radial wheel, "#RRGGBBAA". Omit for none.
        public var glow: String?
    }

    public var schemaVersion: Int
    public var id: String
    public var name: String
    public var version: String
    public var author: Author
    public var license: String
    public var description: String
    public var symbol: String?
    public var minAppVersion: String?
    public var colors: Colors
    public var material: Material
    public var wheel: Wheel?

    // Runtime only, never read from or written to theme.json.
    public var isBuiltIn: Bool = false
    public var sourceURL: URL? = nil

    enum CodingKeys: String, CodingKey {
        case schemaVersion, id, name, version, author, license, description
        case symbol, minAppVersion, colors, material, wheel
    }
}

// MARK: - Resolved values

public extension ThemePack {
    var usesGlass: Bool { material.kind == .glass }
    var glassVariant: GlassVariant { material.glassVariant ?? .regular }

    var usesSystemAccent: Bool {
        colors.accent.trimmingCharacters(in: .whitespaces).lowercased() == "system"
    }

    /// SF Symbol for the theme card; falls back when the name is unknown.
    var systemIcon: String {
        if let symbol, NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil {
            return symbol
        }
        return "paintpalette.fill"
    }

    var accentNSColor: NSColor {
        ThemeColor.parse(colors.accent, allowSystem: true) ?? .controlAccentColor
    }

    var accentLightNSColor: NSColor {
        if let explicit = ThemeColor.parse(colors.accentLight) { return explicit }
        let base = accentNSColor.usingColorSpace(.sRGB) ?? accentNSColor
        return base.blended(withFraction: 0.35, of: .white) ?? base
    }

    /// Readable color for text and icons on accent fills.
    var onAccentNSColor: NSColor {
        let accent = accentNSColor
        if let explicit = ThemeColor.parse(colors.onAccent),
           ThemeColor.contrast(explicit, accent) >= ThemeColor.minimumOnAccentContrast {
            return explicit
        }
        return ThemeColor.contrast(.white, accent) >= ThemeColor.minimumOnAccentContrast ? .white : .black
    }

    var accent: Color { Color(nsColor: accentNSColor) }
    var accentLight: Color { Color(nsColor: accentLightNSColor) }
    var onAccent: Color { Color(nsColor: onAccentNSColor) }
    var glassTint: Color? { ThemeColor.parse(material.tint).map { Color(nsColor: $0) } }
    var wheelGlow: Color? { ThemeColor.parse(wheel?.glow).map { Color(nsColor: $0) } }
}

// MARK: - Validation

public extension ThemePack {
    /// Human-readable problems; empty when the pack can be used.
    func validationProblems(appVersion: String) -> [String] {
        var problems: [String] = []

        if schemaVersion > ThemePack.supportedSchemaVersion {
            problems.append("Made for a newer OpenTangerine (schemaVersion \(schemaVersion))")
        } else if schemaVersion < 1 {
            problems.append("schemaVersion must be 1")
        }
        if id.range(of: "^[a-z0-9]+(\\.[a-z0-9-]+)+$", options: .regularExpression) == nil {
            problems.append("id must be reverse-DNS in lowercase, like io.github.you.my-theme")
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty || trimmedName.count > 40 {
            problems.append("name must be 1 to 40 characters")
        }
        if license.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            problems.append("license is required (MIT, CC0-1.0 or CC-BY-4.0)")
        }
        if ThemeColor.parse(colors.accent, allowSystem: true) == nil {
            problems.append("colors.accent must be #RRGGBB, #RRGGBBAA or \"system\"")
        }
        let optionalColors: [(String, String?)] = [
            ("colors.accentLight", colors.accentLight),
            ("colors.onAccent", colors.onAccent),
            ("material.tint", material.tint),
            ("wheel.glow", wheel?.glow)
        ]
        for (field, value) in optionalColors {
            if let value, ThemeColor.parse(value) == nil {
                problems.append("\(field) must be #RRGGBB or #RRGGBBAA")
            }
        }
        if let minimum = minAppVersion,
           ThemeColor.compareVersions(minimum, appVersion) == .orderedDescending {
            problems.append("Needs OpenTangerine \(minimum) or newer")
        }
        return problems
    }
}

// MARK: - Color helpers

public enum ThemeColor {
    /// WCAG contrast for bold UI labels on accent fills.
    public static let minimumOnAccentContrast: CGFloat = 3.0

    public static func parse(_ raw: String?, allowSystem: Bool = false) -> NSColor? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        if allowSystem && raw.lowercased() == "system" { return .controlAccentColor }
        guard raw.hasPrefix("#") else { return nil }
        let hex = String(raw.dropFirst())
        guard hex.count == 6 || hex.count == 8, let value = UInt64(hex, radix: 16) else { return nil }
        let red, green, blue, alpha: CGFloat
        if hex.count == 6 {
            red = CGFloat((value >> 16) & 0xFF) / 255
            green = CGFloat((value >> 8) & 0xFF) / 255
            blue = CGFloat(value & 0xFF) / 255
            alpha = 1
        } else {
            red = CGFloat((value >> 24) & 0xFF) / 255
            green = CGFloat((value >> 16) & 0xFF) / 255
            blue = CGFloat((value >> 8) & 0xFF) / 255
            alpha = CGFloat(value & 0xFF) / 255
        }
        return NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    public static func relativeLuminance(_ color: NSColor) -> CGFloat {
        guard let rgb = color.usingColorSpace(.sRGB) else { return 0.5 }
        func linear(_ channel: CGFloat) -> CGFloat {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.redComponent)
            + 0.7152 * linear(rgb.greenComponent)
            + 0.0722 * linear(rgb.blueComponent)
    }

    public static func contrast(_ first: NSColor, _ second: NSColor) -> CGFloat {
        let a = relativeLuminance(first)
        let b = relativeLuminance(second)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// Compares dotted versions like "1.2.0" (a leading "v" is ignored).
    public static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        func components(_ version: String) -> [Int] {
            let trimmed = version.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
            return trimmed.split(separator: ".").map { part in
                Int(String(part.prefix(while: { character in character.isNumber }))) ?? 0
            }
        }
        let left = components(lhs)
        let right = components(rhs)
        for index in 0..<max(left.count, right.count) {
            let l = index < left.count ? left[index] : 0
            let r = index < right.count ? right[index] : 0
            if l != r { return l < r ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }
}
