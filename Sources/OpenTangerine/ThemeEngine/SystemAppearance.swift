//
//  SystemAppearance.swift
//  OpenTangerine
//
//  Live mirror of the macOS display settings OpenTangerine follows.
//  Every glass surface reads from here, so a change in System Settings
//  reaches every window at once. There is no setting for this inside the app.
//

import AppKit
import SwiftUI
import Combine

@MainActor
public final class SystemAppearance: ObservableObject {
    public static let shared = SystemAppearance()

    /// System Settings → Accessibility → Display → Reduce transparency
    @Published public private(set) var reduceTransparency: Bool
    /// System Settings → Accessibility → Display → Increase contrast
    @Published public private(set) var increaseContrast: Bool
    /// System Settings → Accessibility → Motion → Reduce motion
    @Published public private(set) var reduceMotion: Bool
    /// System Settings → Appearance → Light / Dark / Auto
    @Published public private(set) var isDark: Bool
    /// Bumped whenever the macOS accent or highlight color changes.
    @Published public private(set) var accentRevision: Int = 0

    public static let accessibilitySettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.universalaccess?Display")
    public static let appearanceSettingsURL = URL(string: "x-apple.systempreferences:com.apple.Appearance-Settings.extension")

    private var tokens: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var appearanceObservation: NSKeyValueObservation?

    private init() {
        let workspace = NSWorkspace.shared
        reduceTransparency = workspace.accessibilityDisplayShouldReduceTransparency
        increaseContrast = workspace.accessibilityDisplayShouldIncreaseContrast
        reduceMotion = workspace.accessibilityDisplayShouldReduceMotion
        isDark = SystemAppearance.currentIsDark()

        // macOS posts this on NSWorkspace's own notification center.
        // Listen on the default center as well, to be safe.
        for center in [workspace.notificationCenter, NotificationCenter.default] {
            let token = center.addObserver(
                forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.refreshAccessibility() }
            }
            tokens.append((center, token))
        }

        let colorToken = NotificationCenter.default.addObserver(
            forName: NSColor.systemColorsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.accentRevision &+= 1 }
        }
        tokens.append((NotificationCenter.default, colorToken))

        appearanceObservation = NSApplication.shared.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let dark = SystemAppearance.currentIsDark()
                if dark != self.isDark { self.isDark = dark }
                self.accentRevision &+= 1
            }
        }
    }

    private func refreshAccessibility() {
        let workspace = NSWorkspace.shared
        let transparency = workspace.accessibilityDisplayShouldReduceTransparency
        let contrast = workspace.accessibilityDisplayShouldIncreaseContrast
        let motion = workspace.accessibilityDisplayShouldReduceMotion
        if transparency != reduceTransparency { reduceTransparency = transparency }
        if contrast != increaseContrast { increaseContrast = contrast }
        if motion != reduceMotion { reduceMotion = motion }
    }

    private static func currentIsDark() -> Bool {
        NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }
}
