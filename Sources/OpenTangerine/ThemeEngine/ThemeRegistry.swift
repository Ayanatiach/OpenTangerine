//
//  ThemeRegistry.swift
//  OpenTangerine
//
//  Finds and validates community theme packs in
//  ~/Library/Application Support/OpenTangerine/Themes/<name>.otheme/theme.json
//  Packs are data only. Anything unexpected is reported, never executed.
//

import Foundation

public struct InvalidThemePack: Identifiable, Hashable {
    public var id: String { folderName }
    public let folderName: String
    public let reason: String
}

enum ThemeRegistry {
    static let maxPacks = 200
    static let maxManifestBytes = 64 * 1024

    static var userThemesDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return base
            .appendingPathComponent("OpenTangerine", isDirectory: true)
            .appendingPathComponent("Themes", isDirectory: true)
    }

    /// Creates the Themes folder if needed; nil when it cannot be created.
    @discardableResult
    static func ensureUserThemesDirectory() -> URL? {
        let directory = userThemesDirectory
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory
        } catch {
            return nil
        }
    }

    static func packFolders(in root: URL) -> [URL] {
        let entries = (try? FileManager.default.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        let packs = entries
            .filter { $0.pathExtension.lowercased() == "otheme" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        return Array(packs.prefix(maxPacks))
    }

    static func loadUserThemes(reservedIDs: Set<String>, appVersion: String) -> (valid: [ThemePack], invalid: [InvalidThemePack]) {
        let fileManager = FileManager.default
        let root = userThemesDirectory.resolvingSymlinksInPath()
        var valid: [ThemePack] = []
        var invalid: [InvalidThemePack] = []
        var seenIDs = reservedIDs

        for folder in packFolders(in: root) {
            let folderName = folder.lastPathComponent
            let resolved = folder.resolvingSymlinksInPath()

            var isDirectory: ObjCBool = false
            guard resolved.path.hasPrefix(root.path + "/"),
                  fileManager.fileExists(atPath: resolved.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                invalid.append(InvalidThemePack(folderName: folderName, reason: "Must be a folder inside the Themes folder"))
                continue
            }

            let manifest = resolved.appendingPathComponent("theme.json").resolvingSymlinksInPath()
            guard manifest.path.hasPrefix(resolved.path + "/") else {
                invalid.append(InvalidThemePack(folderName: folderName, reason: "theme.json must be inside the pack"))
                continue
            }
            guard let attributes = try? fileManager.attributesOfItem(atPath: manifest.path),
                  let size = (attributes[.size] as? NSNumber)?.intValue else {
                invalid.append(InvalidThemePack(folderName: folderName, reason: "Missing theme.json"))
                continue
            }
            guard size <= maxManifestBytes else {
                invalid.append(InvalidThemePack(folderName: folderName, reason: "theme.json is larger than 64 KB"))
                continue
            }
            guard let data = try? Data(contentsOf: manifest) else {
                invalid.append(InvalidThemePack(folderName: folderName, reason: "theme.json could not be read"))
                continue
            }

            var pack: ThemePack
            do {
                pack = try JSONDecoder().decode(ThemePack.self, from: data)
            } catch {
                invalid.append(InvalidThemePack(folderName: folderName, reason: describe(error)))
                continue
            }
            if let problem = pack.validationProblems(appVersion: appVersion).first {
                invalid.append(InvalidThemePack(folderName: folderName, reason: problem))
                continue
            }
            guard !seenIDs.contains(pack.id) else {
                invalid.append(InvalidThemePack(folderName: folderName, reason: "Another theme already uses the id \(pack.id)"))
                continue
            }
            seenIDs.insert(pack.id)
            pack.isBuiltIn = false
            pack.sourceURL = resolved
            valid.append(pack)
        }
        return (valid, invalid)
    }

    private static func describe(_ error: Error) -> String {
        guard let decodingError = error as? DecodingError else {
            return "theme.json is not valid JSON"
        }
        switch decodingError {
        case .keyNotFound(let key, let context):
            return "Missing field \(fieldPath(context.codingPath + [key]))"
        case .typeMismatch(_, let context), .valueNotFound(_, let context):
            return "Wrong value for \(fieldPath(context.codingPath))"
        case .dataCorrupted(let context):
            return context.codingPath.isEmpty
                ? "theme.json is not valid JSON"
                : "Invalid value for \(fieldPath(context.codingPath))"
        @unknown default:
            return "theme.json could not be read"
        }
    }

    private static func fieldPath(_ keys: [CodingKey]) -> String {
        let path = keys.map { key in key.stringValue }.joined(separator: ".")
        return path.isEmpty ? "theme.json" : path
    }
}
