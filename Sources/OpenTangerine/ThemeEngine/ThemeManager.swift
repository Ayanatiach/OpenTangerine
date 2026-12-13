//
//  ThemeManager.swift
//  OpenTangerine
//
//  Holds the selected theme, the list of available packs (built-in and
//  community), and reloads community packs live when their files change.
//

import AppKit
import SwiftUI
import Combine

@MainActor
public final class ThemeManager: ObservableObject {
    public static let shared = ThemeManager()

    private enum Keys {
        static let selectedThemeID = "OpenTangerine.selectedThemeID"
        static let migrated = "OpenTangerine.themeSchemaMigrated"
        // Keys used by OpenTangerine 1.1 and earlier, removed on first launch of 1.2.
        static let legacyPreset = "OpenTangerine.selectedThemePreset"
        static let legacyOpacity = "OpenTangerine.liquidGlassOpacity"
        static let legacySync = "OpenTangerine.syncWithSystemSettings"
    }

    @Published public var currentTheme: ThemePack {
        didSet {
            if !isApplyingFallback {
                UserDefaults.standard.set(currentTheme.id, forKey: Keys.selectedThemeID)
            }
        }
    }
    @Published public private(set) var availableThemes: [ThemePack]
    @Published public private(set) var invalidThemes: [InvalidThemePack]

    public let system: SystemAppearance

    private var isApplyingFallback = false
    private var systemSubscription: AnyCancellable?
    private var folderWatchers: [DispatchSourceFileSystemObject] = []
    private var pendingReload: DispatchWorkItem?

    private init() {
        system = SystemAppearance.shared
        ThemeManager.migrateLegacyDefaults()

        let loaded = ThemeRegistry.loadUserThemes(
            reservedIDs: Set(BuiltinThemes.all.map { $0.id }),
            appVersion: AppUpdateService.currentVersion
        )
        let all = BuiltinThemes.all + loaded.valid
        availableThemes = all
        invalidThemes = loaded.invalid
        let savedID = UserDefaults.standard.string(forKey: Keys.selectedThemeID)
        currentTheme = all.first(where: { $0.id == savedID }) ?? BuiltinThemes.tangerine

        // Re-render themed views when macOS display settings or the accent color change.
        systemSubscription = system.objectWillChange.sink { [weak self] _ in
            Task { @MainActor [weak self] in self?.objectWillChange.send() }
        }
        startWatchingThemeFolders()
    }

    // MARK: Resolved values

    public var usesGlass: Bool { currentTheme.usesGlass }
    public var accent: Color { currentTheme.accent }
    public var accentLight: Color { currentTheme.accentLight }
    public var onAccent: Color { currentTheme.onAccent }
    public var glassTint: Color? { currentTheme.glassTint }
    public var wheelGlow: Color? { currentTheme.wheelGlow }
    public var userThemesFolder: URL { ThemeRegistry.userThemesDirectory }

    // MARK: Community packs

    public func reloadThemes() {
        pendingReload?.cancel()
        pendingReload = nil

        let loaded = ThemeRegistry.loadUserThemes(
            reservedIDs: Set(BuiltinThemes.all.map { $0.id }),
            appVersion: AppUpdateService.currentVersion
        )
        let all = BuiltinThemes.all + loaded.valid
        availableThemes = all
        invalidThemes = loaded.invalid

        // Keep the user's choice even while a pack is temporarily broken (e.g. mid-edit).
        let desiredID = UserDefaults.standard.string(forKey: Keys.selectedThemeID) ?? currentTheme.id
        if let match = all.first(where: { $0.id == desiredID }) {
            if match != currentTheme { currentTheme = match }
        } else if currentTheme.id != BuiltinThemes.tangerine.id {
            isApplyingFallback = true
            currentTheme = BuiltinThemes.tangerine
            isApplyingFallback = false
        }
        startWatchingThemeFolders()
    }

    public func openThemesFolder() {
        guard let folder = ThemeRegistry.ensureUserThemesDirectory() else { return }
        NSWorkspace.shared.open(folder)
    }

    /// Copies chosen .otheme folders into the Themes folder.
    public func installThemes() {
        guard let folder = ThemeRegistry.ensureUserThemesDirectory() else { return }
        let panel = NSOpenPanel()
        panel.title = "Install Theme"
        panel.message = "Choose one or more .otheme folders."
        panel.prompt = "Install"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.treatsFilePackagesAsDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }

        let fileManager = FileManager.default
        for source in panel.urls where source.pathExtension.lowercased() == "otheme" {
            let destination = folder.appendingPathComponent(source.lastPathComponent, isDirectory: true)
            if destination.standardizedFileURL == source.standardizedFileURL { continue }
            if fileManager.fileExists(atPath: destination.path) {
                try? fileManager.removeItem(at: destination)
            }
            try? fileManager.copyItem(at: source, to: destination)
        }
        reloadThemes()
    }

    // MARK: Live reload

    private func startWatchingThemeFolders() {
        folderWatchers.forEach { $0.cancel() }
        folderWatchers.removeAll()
        guard let root = ThemeRegistry.ensureUserThemesDirectory() else { return }

        var paths = [root.path]
        for pack in ThemeRegistry.packFolders(in: root) {
            paths.append(pack.path)
            paths.append(pack.appendingPathComponent("theme.json").path)
        }
        for path in paths {
            let descriptor = open(path, O_EVTONLY)
            guard descriptor >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: descriptor,
                eventMask: [.write, .extend, .rename, .delete, .attrib],
                queue: .main
            )
            source.setEventHandler { [weak self] in
                Task { @MainActor [weak self] in self?.scheduleReload() }
            }
            source.setCancelHandler { close(descriptor) }
            source.resume()
            folderWatchers.append(source)
        }
    }

    private func scheduleReload() {
        pendingReload?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in self?.reloadThemes() }
        }
        pendingReload = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    // MARK: Migration from 1.1

    private static func migrateLegacyDefaults() {
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: Keys.migrated) < 1 else { return }
        if defaults.string(forKey: Keys.selectedThemeID) == nil,
           let legacy = defaults.string(forKey: Keys.legacyPreset),
           let id = BuiltinThemes.legacyNames[legacy] {
            defaults.set(id, forKey: Keys.selectedThemeID)
        }
        defaults.removeObject(forKey: Keys.legacyPreset)
        defaults.removeObject(forKey: Keys.legacyOpacity)
        defaults.removeObject(forKey: Keys.legacySync)
        defaults.set(1, forKey: Keys.migrated)
    }
}

@MainActor
public enum Theme {
    public static var manager: ThemeManager { ThemeManager.shared }
    public static var accent: Color { ThemeManager.shared.accent }
    public static var accentLight: Color { ThemeManager.shared.accentLight }
    public static var onAccent: Color { ThemeManager.shared.onAccent }
    public static var usesGlass: Bool { ThemeManager.shared.usesGlass }
}
