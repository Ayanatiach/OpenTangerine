//
//  GlassSurface.swift
//  OpenTangerine
//
//  The one material API every OpenTangerine surface uses.
//
//  Tiers:
//   • macOS 26+ (built with Xcode 26+): Apple's own Liquid Glass via SwiftUI
//     glassEffect — real refraction, specular highlights, adaptive tint. The
//     system applies Reduce Transparency, Increase Contrast and the
//     Clear/Tinted glass preference itself.
//   • macOS 13–15: NSVisualEffectView blur plus a hand-built specular rim,
//     top sheen and lens edge. True refraction is not possible there: a window
//     cannot see other apps' pixels without Screen Recording permission.
//   • Reduce Transparency on (older macOS) or a "solid" theme: opaque surface.
//

import AppKit
import SwiftUI

public enum GlassRole {
    /// A floating panel or window background.
    case panel
    /// A smaller interactive piece (a button, a hovered wheel slice).
    case control
    /// Toolbars, headers and sidebars: no shadow.
    case chrome
}

public enum GlassBackdrop {
    /// Blur what is behind the window (desktop, Finder). Default.
    case behindWindow
    /// Blur content inside the same window (overlays, previews). Only matters below macOS 26.
    case withinWindow
}

public enum GlassCapability {
    /// True when Apple's Liquid Glass is available to this build at runtime.
    public static var systemGlassAvailable: Bool {
#if compiler(>=6.2)
        if #available(macOS 26.0, *) { return true }
#endif
        return false
    }
}

public struct GlassSurface<S: Shape>: View {
    public var shape: S
    public var role: GlassRole
    public var tint: Color?
    public var isHovered: Bool
    public var isPressed: Bool
    public var highlightAngle: Angle?
    public var backdrop: GlassBackdrop

    @ObservedObject private var theme = ThemeManager.shared
    @ObservedObject private var system = SystemAppearance.shared

    public init(
        _ shape: S,
        role: GlassRole = .panel,
        tint: Color? = nil,
        isHovered: Bool = false,
        isPressed: Bool = false,
        highlightAngle: Angle? = nil,
        backdrop: GlassBackdrop = .behindWindow
    ) {
        self.shape = shape
        self.role = role
        self.tint = tint
        self.isHovered = isHovered
        self.isPressed = isPressed
        self.highlightAngle = highlightAngle
        self.backdrop = backdrop
    }

    private enum Mode { case systemGlass, emulatedGlass, frosted, opaque }

    private var mode: Mode {
        switch theme.currentTheme.material.kind {
        case .solid:
            return .opaque
        case .frosted:
            return system.reduceTransparency ? .opaque : .frosted
        case .glass:
            if GlassCapability.systemGlassAvailable { return .systemGlass }
            return system.reduceTransparency ? .opaque : .emulatedGlass
        }
    }

    private var effectiveTint: Color? { tint ?? theme.glassTint }

    public var body: some View {
        switch mode {
        case .systemGlass: systemGlass
        case .emulatedGlass: emulatedGlass
        case .frosted: frosted
        case .opaque: opaque
        }
    }

    // MARK: macOS 26+: Apple Liquid Glass

    private var systemGlass: AnyView {
#if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            return AnyView(
                SystemGlassFill(
                    shape: shape,
                    tint: effectiveTint,
                    clear: theme.currentTheme.glassVariant == .clear,
                    interactive: role == .control
                )
            )
        }
#endif
        return AnyView(emulatedGlass)
    }

    // MARK: macOS 13–15: emulated glass

    private var emulatedGlass: some View {
        let dark = system.isDark
        let highContrast = system.increaseContrast
        let boost: Double = isPressed ? 0.8 : (isHovered ? 1.15 : 1.0)
        let angle = highlightAngle ?? .degrees(-135)

        return ZStack {
            VisualEffectBackdrop(
                material: dark ? .hudWindow : .popover,
                blending: backdrop == .withinWindow ? .withinWindow : .behindWindow,
                shape: shape
            )
            if let effectiveTint {
                shape.fill(effectiveTint.opacity(isHovered ? 0.32 : 0.20))
            }
            if !highContrast {
                // Top sheen: light catching the upper surface.
                shape.fill(LinearGradient(
                    colors: [Color.white.opacity(dark ? 0.12 : 0.28), Color.white.opacity(0)],
                    startPoint: .top,
                    endPoint: UnitPoint(x: 0.5, y: 0.38)
                ))
                // Lens edge: a soft bright band where real glass bends light.
                shape.stroke(Color.white.opacity((dark ? 0.20 : 0.42) * boost), lineWidth: 7)
                    .blur(radius: 2.5)
            }
            // Edge definition, then the specular rim on top.
            shape.stroke(Color.black.opacity(dark ? 0.45 : 0.10), lineWidth: 1)
            if highContrast {
                shape.stroke(Color(nsColor: .labelColor).opacity(0.55), lineWidth: 3)
            } else {
                shape.stroke(
                    AngularGradient(gradient: GlassSurface.rimGradient(boost: boost, dark: dark), center: .center, angle: angle),
                    lineWidth: 2
                )
            }
        }
        .clipShape(shape)
        .compositingGroup()
        .shadow(
            color: Color.black.opacity(role == .chrome ? 0 : (dark ? 0.35 : 0.18)),
            radius: role == .control ? 8 : 18,
            x: 0,
            y: role == .control ? 3 : 8
        )
    }

    private static func rimGradient(boost: Double, dark: Bool) -> Gradient {
        let peak = min(1.0, (dark ? 0.75 : 0.95) * boost)
        let opposite = min(1.0, (dark ? 0.32 : 0.50) * boost)
        let low = dark ? 0.08 : 0.16
        return Gradient(stops: [
            Gradient.Stop(color: Color.white.opacity(peak), location: 0.0),
            Gradient.Stop(color: Color.white.opacity(low), location: 0.22),
            Gradient.Stop(color: Color.white.opacity(opposite), location: 0.5),
            Gradient.Stop(color: Color.white.opacity(low), location: 0.78),
            Gradient.Stop(color: Color.white.opacity(peak), location: 1.0)
        ])
    }

    // MARK: Classic frosted (non-glass themes)

    private var frosted: some View {
        let highContrast = system.increaseContrast
        return ZStack {
            shape.fill(.ultraThinMaterial)
            if let effectiveTint {
                shape.fill(effectiveTint.opacity(0.12))
            }
            if highContrast {
                shape.stroke(Color(nsColor: .labelColor).opacity(0.5), lineWidth: 2)
            } else {
                shape.stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(role == .panel ? 0.45 : 0.85), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 2
                )
            }
        }
        .clipShape(shape)
        .compositingGroup()
        .shadow(
            color: Color.black.opacity(role == .chrome ? 0 : 0.28),
            radius: role == .control ? 8 : 22,
            x: 0,
            y: role == .control ? 3 : 10
        )
    }

    // MARK: Reduce Transparency / solid themes

    private var opaque: some View {
        let highContrast = system.increaseContrast
        let edge: NSColor = highContrast ? NSColor.labelColor : NSColor.separatorColor
        return ZStack {
            shape.fill(Color(nsColor: .windowBackgroundColor))
            if let effectiveTint {
                shape.fill(effectiveTint.opacity(0.10))
            }
            shape.stroke(Color(nsColor: edge).opacity(highContrast ? 0.6 : 1), lineWidth: 2)
        }
        .clipShape(shape)
    }
}

#if compiler(>=6.2)
@available(macOS 26.0, *)
struct SystemGlassFill<S: Shape>: View {
    let shape: S
    let tint: Color?
    let clear: Bool
    let interactive: Bool

    var body: some View {
        Color.clear
            .glassEffect(glass, in: shape)
    }

    private var glass: Glass {
        var result: Glass = clear ? Glass.clear : Glass.regular
        if let tint { result = result.tint(tint) }
        if interactive { result = result.interactive() }
        return result
    }
}
#endif

// MARK: - Window background

/// Background used by every OpenTangerine window. Kept under its old name so
/// existing call sites (`.background(LiquidWindowBackground(cornerRadius: 18))`) work.
public struct LiquidWindowBackground: View {
    public var cornerRadius: CGFloat
    public var role: GlassRole

    public init(cornerRadius: CGFloat = 18, role: GlassRole = .panel) {
        self.cornerRadius = cornerRadius
        self.role = role
    }

    public var body: some View {
        GlassSurface(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), role: role)
    }
}
