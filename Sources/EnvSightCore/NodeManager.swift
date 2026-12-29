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
