import Foundation

public struct NVMDefaultResult: Sendable {
    public let previousRaw: String?
    public let newRaw: String
    public let backupPath: String?
    public let defaultAliasPath: String

    public init(previousRaw: String?, newRaw: String, backupPath: String?, defaultAliasPath: String) {
        self.previousRaw = previousRaw
        self.newRaw = newRaw
        self.backupPath = backupPath
        self.defaultAliasPath = defaultAliasPath
    }
}

public enum NVMDefaultError: LocalizedError {
    case invalidVersion(String)
    case versionNotInstalled(String)
    case writeFailed(String)
    case verificationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidVersion(let value):
            return "无效的 Node 版本：\(value)"
        case .versionNotInstalled(let version):
            return "未找到已安装的 Node 版本：\(version)"
        case .writeFailed(let reason):
            return "写入 nvm 默认版本失败：\(reason)"
        case .verificationFailed(let reason):
            return "写入 nvm 默认版本后校验失败，已恢复原值：\(reason)"
        }
    }
}

public enum NVMAliasResolver {
    /// 将 "26.15.1"、"v22.23.1"、"lts/*"、"lts/lithium" 或自定义别名解析为 vX.Y.Z。
    public static func resolve(raw: String, nvmDir: URL, maxDepth: Int = 6) -> String? {
        guard let normalized = normalizeAliasValue(raw, nvmDir: nvmDir, depth: 0, maxDepth: maxDepth) else {
            return nil
        }
        return VersionComparator.normalizeNodeVersion(normalized)
    }

    private static func normalizeAliasValue(_ raw: String, nvmDir: URL, depth: Int, maxDepth: Int) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return nil }
        if VersionComparator.isVersionString(value), value.contains(".") {
            return value
        }
        guard depth < maxDepth else { return nil }
        guard !value.contains(".."), !value.hasPrefix("/") else { return nil }

        let aliasRoot = nvmDir.appendingPathComponent("alias")
        let candidate = aliasRoot.appendingPathComponent(value)
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        if fm.fileExists(atPath: candidate.path, isDirectory: &isDirectory), !isDirectory.boolValue,
           let content = try? String(contentsOf: candidate, encoding: .utf8) {
            return normalizeAliasValue(content, nvmDir: nvmDir, depth: depth + 1, maxDepth: maxDepth)
        }

        // 形如 22 / 22.23 的版本前缀别名
        if value.allSatisfy({ $0.isNumber || $0 == "." }) {
            return value
        }
        return nil
    }
}

public enum NVMDefaultManager {
    public static func defaultNvmDir(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent(".nvm")
    }

    public static func aliasFilePath(nvmDir: URL) -> String {
        nvmDir.appendingPathComponent("alias/default").path
    }

    /// 将 nvm 默认版本写入 ~/.nvm/alias/default，写入前备份，写入后回读校验。
    /// 版本号只能形如 22.23.1 / v22.23.1，避免路径穿越。
    @discardableResult
    public static func setDefault(version rawVersion: String, nvmDir: URL = defaultNvmDir()) throws -> NVMDefaultResult {
        let trimmed = rawVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.hasPrefix("v") || trimmed.hasPrefix("V") ? String(trimmed.dropFirst()) : trimmed
        let pattern = #"^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$"#
        guard digits.range(of: pattern, options: .regularExpression) != nil else {
            throw NVMDefaultError.invalidVersion(rawVersion)
        }

        let installedDir = nvmDir.appendingPathComponent("versions/node/v\(digits)")
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: installedDir.path, isDirectory: &isDir), isDir.boolValue else {
            throw NVMDefaultError.versionNotInstalled("v\(digits)")
        }

        let fm = FileManager.default
        let aliasDir = nvmDir.appendingPathComponent("alias")
        let aliasFile = aliasDir.appendingPathComponent("default")
        do {
            try fm.createDirectory(at: aliasDir, withIntermediateDirectories: true)
        } catch {
            throw NVMDefaultError.writeFailed(error.localizedDescription)
        }

        let previousData = fm.contents(atPath: aliasFile.path)
        let previousRaw = previousData.flatMap { String(data: $0, encoding: .utf8) }?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var backupPath: String?
        if let previousData {
            let backup = aliasDir.appendingPathComponent("default.envsight.bak")
            do {
                try previousData.write(to: backup, options: .atomic)
                backupPath = backup.path
            } catch {
                throw NVMDefaultError.writeFailed("备份原默认版本失败：\(error.localizedDescription)")
            }
        }

        let newRaw = digits
        guard let data = newRaw.data(using: .utf8) else {
            throw NVMDefaultError.writeFailed("无法编码版本号")
        }
        do {
            try data.write(to: aliasFile, options: .atomic)
        } catch {
            throw NVMDefaultError.writeFailed(error.localizedDescription)
        }

        // 回读校验
        do {
            let readBack = try String(contentsOf: aliasFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let resolved = NVMAliasResolver.resolve(raw: readBack, nvmDir: nvmDir),
                  resolved == "v\(digits)" else {
                try? restore(previousData, to: aliasFile)
                throw NVMDefaultError.verificationFailed("默认版本未解析为目标版本 v\(digits)")
            }
        } catch let error as NVMDefaultError {
            throw error
        } catch {
            try? restore(previousData, to: aliasFile)
            throw NVMDefaultError.verificationFailed(error.localizedDescription)
        }

        return NVMDefaultResult(
            previousRaw: previousRaw,
            newRaw: newRaw,
            backupPath: backupPath,
            defaultAliasPath: aliasFile.path
        )
    }

    private static func restore(_ original: Data?, to url: URL) throws {
        if let original {
            try original.write(to: url, options: .atomic)
        } else if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }
}

// MARK: - fnm 默认版本管理

public struct FNMDefaultResult: Sendable {
    public let previousRaw: String?
    public let newRaw: String
    public let backupPath: String?
    public let defaultAliasPath: String

    public init(previousRaw: String?, newRaw: String, backupPath: String?, defaultAliasPath: String) {
        self.previousRaw = previousRaw
        self.newRaw = newRaw
        self.backupPath = backupPath
        self.defaultAliasPath = defaultAliasPath
    }
}

public enum FNMDefaultError: LocalizedError {
    case invalidVersion(String)
    case versionNotInstalled(String)
    case writeFailed(String)
    case verificationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidVersion(let value):
            return "无效的 Node 版本：\(value)"
        case .versionNotInstalled(let version):
            return "未找到已安装的 Node 版本：\(version)"
        case .writeFailed(let reason):
            return "写入 fnm 默认版本失败：\(reason)"
        case .verificationFailed(let reason):
            return "写入 fnm 默认版本后校验失败，已恢复原值：\(reason)"
        }
    }
}

/// 直接维护 fnm 的 aliases/default 符号链接（等价于 `fnm default <version>`），
/// 这样即使 fnm 可执行文件不在当前进程 PATH 中也能安全切换默认版本。
public enum FNMDefaultManager {
    public static func defaultFnmDir(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent(".local/share/fnm")
    }

    public static func aliasFilePath(fnmDir: URL) -> String {
        fnmDir.appendingPathComponent("aliases/default").path
    }

    /// 备份放在 aliases/ 之外，避免 fnm 把备份文件当成真实别名，并在卸载版本时一并清理。
    public static func backupFilePath(fnmDir: URL) -> String {
        fnmDir.appendingPathComponent(".envsight/default.envsight.bak").path
    }

    @discardableResult
    public static func setDefault(version rawVersion: String, fnmDir: URL = defaultFnmDir()) throws -> FNMDefaultResult {
        let trimmed = rawVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.hasPrefix("v") || trimmed.hasPrefix("V") ? String(trimmed.dropFirst()) : trimmed
        let pattern = #"^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$"#
        guard digits.range(of: pattern, options: .regularExpression) != nil else {
            throw FNMDefaultError.invalidVersion(rawVersion)
        }

        let fm = FileManager.default
        let installationDir = fnmDir.appendingPathComponent("node-versions/v\(digits)/installation")
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: installationDir.path, isDirectory: &isDir), isDir.boolValue else {
            throw FNMDefaultError.versionNotInstalled("v\(digits)")
        }

        let aliasDir = fnmDir.appendingPathComponent("aliases")
        let aliasFile = aliasDir.appendingPathComponent("default")
        let backupDir = fnmDir.appendingPathComponent(".envsight")
        let backupFile = backupDir.appendingPathComponent("default.envsight.bak")
        do {
            try fm.createDirectory(at: aliasDir, withIntermediateDirectories: true)
        } catch {
            throw FNMDefaultError.writeFailed(error.localizedDescription)
        }

        let previousLink = try? fm.destinationOfSymbolicLink(atPath: aliasFile.path)
        let previousData: Data? = previousLink == nil ? fm.contents(atPath: aliasFile.path) : nil
        let previousRaw: String? = previousLink
            ?? previousData.flatMap { String(data: $0, encoding: .utf8) }?
                .trimmingCharacters(in: .whitespacesAndNewlines)

        var backupPath: String?
        do {
            if let previousLink {
                try fm.createDirectory(at: backupDir, withIntermediateDirectories: true)
                try removeExisting(at: backupFile)
                try fm.createSymbolicLink(atPath: backupFile.path, withDestinationPath: previousLink)
                backupPath = backupFile.path
            } else if let previousData {
                try fm.createDirectory(at: backupDir, withIntermediateDirectories: true)
                try removeExisting(at: backupFile)
                try previousData.write(to: backupFile, options: .atomic)
                backupPath = backupFile.path
            }
        } catch {
            throw FNMDefaultError.writeFailed("备份原默认版本失败：\(error.localizedDescription)")
        }

        do {
            try removeExisting(at: aliasFile)
            try fm.createSymbolicLink(atPath: aliasFile.path, withDestinationPath: installationDir.path)
        } catch {
            try? restore(previousLink: previousLink, previousData: previousData, to: aliasFile)
            throw FNMDefaultError.writeFailed(error.localizedDescription)
        }

        // 回读校验：确认 aliases/default 指向目标版本的 installation 目录。
        do {
            let destination = try fm.destinationOfSymbolicLink(atPath: aliasFile.path)
            let standardized = URL(fileURLWithPath: destination).standardizedFileURL.path
            let expected = installationDir.standardizedFileURL.path
            guard standardized == expected,
                  let resolved = SystemPathClassifier.nodeVersion(fromFNMExecutablePath: standardized),
                  resolved == "v\(digits)" else {
                try? restore(previousLink: previousLink, previousData: previousData, to: aliasFile)
                throw FNMDefaultError.verificationFailed("默认版本未解析为目标版本 v\(digits)")
            }
        } catch let error as FNMDefaultError {
            throw error
        } catch {
            try? restore(previousLink: previousLink, previousData: previousData, to: aliasFile)
            throw FNMDefaultError.verificationFailed(error.localizedDescription)
        }

        return FNMDefaultResult(
            previousRaw: previousRaw,
            newRaw: "v\(digits)",
            backupPath: backupPath,
            defaultAliasPath: aliasFile.path
        )
    }

    private static func removeExisting(at url: URL) throws {
        let fm = FileManager.default
        let isLink = (try? fm.destinationOfSymbolicLink(atPath: url.path)) != nil
        if isLink {
            try fm.removeItem(at: url)
            return
        }
        guard fm.fileExists(atPath: url.path) else { return }
        let attributes = try fm.attributesOfItem(atPath: url.path)
        guard (attributes[.type] as? FileAttributeType) == .typeRegular else {
            throw FNMDefaultError.writeFailed("拒绝覆盖非符号链接或普通文件：\(url.path)")
        }
        try fm.removeItem(at: url)
    }

    private static func restore(previousLink: String?, previousData: Data?, to url: URL) throws {
        let fm = FileManager.default
        try removeExisting(at: url)
        if let previousLink {
            try fm.createSymbolicLink(atPath: url.path, withDestinationPath: previousLink)
        } else if let previousData {
            try previousData.write(to: url, options: .atomic)
        }
    }
}
