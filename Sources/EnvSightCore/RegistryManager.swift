import Foundation

public struct RegistryUpdateResult: Sendable {
    public let previousURL: String
    public let newURL: String
    public let backupPath: String?
    public let npmrcPath: String

    public init(previousURL: String, newURL: String, backupPath: String?, npmrcPath: String) {
        self.previousURL = previousURL
        self.newURL = newURL
        self.backupPath = backupPath
        self.npmrcPath = npmrcPath
    }
}

public enum RegistryError: LocalizedError {
    case invalidURL(String)
    case readFailed(String)
    case writeFailed(String)
    case verificationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let value):
            return "不支持的 registry 地址：\(value)。仅允许 https 地址，且不能包含空白或换行。"
        case .readFailed(let reason):
            return "读取 ~/.npmrc 失败：\(reason)"
        case .writeFailed(let reason):
            return "写入 ~/.npmrc 失败：\(reason)"
        case .verificationFailed(let reason):
            return "写入后校验失败，已尝试恢复原配置：\(reason)"
        }
    }
}

public enum RegistryPresets {
    public static let officialURL = "https://registry.npmjs.org/"

    public static let all: [RegistryPreset] = [
        RegistryPreset(
            id: "npm",
            name: "npm 官方源",
            url: officialURL,
            note: "npm 公共仓库，发布包与使用最新包时最稳妥。"
        ),
        RegistryPreset(
            id: "npmmirror",
            name: "npmmirror（淘宝）",
            url: "https://registry.npmmirror.com/",
            note: "国内常用镜像，同步频率高，适合日常安装依赖。"
        ),
        RegistryPreset(
            id: "tencent",
            name: "腾讯云镜像",
            url: "https://mirrors.cloud.tencent.com/npm/",
            note: "腾讯云提供的 npm 公共镜像。"
        ),
        RegistryPreset(
            id: "huawei",
            name: "华为云镜像",
            url: "https://repo.huaweicloud.com/repository/npm/",
            note: "华为云提供的 npm 公共镜像。"
        )
    ]

    public static func normalize(_ url: String) -> String {
        var value = url.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.count > 1 && value.hasSuffix("/") {
            value.removeLast()
        }
        return value.lowercased()
    }

    public static func match(url: String) -> RegistryPreset? {
        let normalized = normalize(url)
        return all.first(where: { normalize($0.url) == normalized })
    }
}

/// 只读写 ~/.npmrc 中的 registry 行。其余配置（例如 authToken）不会被展示、修改或写入日志。
public enum NPMRCManager {
    public static func defaultNPMRCURL(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent(".npmrc")
    }

    public static func backupURL(for npmrcURL: URL) -> URL {
        npmrcURL.deletingLastPathComponent().appendingPathComponent(npmrcURL.lastPathComponent + ".envsight.bak")
    }

    public static func parseRegistry(from content: String) -> String? {
        var found: String?
        for rawLine in content.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("#") || line.hasPrefix(";") { continue }
            guard let range = line.range(of: "registry", options: [.caseInsensitive]),
                  line[..<range.lowerBound].trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            let afterKey = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
            guard afterKey.hasPrefix("=") else { continue }
            var value = afterKey.dropFirst().trimmingCharacters(in: .whitespaces)
            if value.count >= 2, (value.hasPrefix("\"") && value.hasSuffix("\"")) || (value.hasPrefix("'") && value.hasSuffix("'")) {
                value.removeFirst()
                value.removeLast()
            }
            if !value.isEmpty {
                found = value
            }
        }
        return found
    }

    /// 返回当前生效的 registry 与是否显式写在 ~/.npmrc 中。
    public static func effectiveRegistry(from npmrcURL: URL) -> (url: String, isExplicit: Bool, exists: Bool, error: String?) {
        let fm = FileManager.default
        let exists = fm.fileExists(atPath: npmrcURL.path)
        guard exists else {
            return (RegistryPresets.officialURL, false, false, nil)
        }
        do {
            let content = try String(contentsOf: npmrcURL, encoding: .utf8)
            if let explicit = parseRegistry(from: content), !explicit.isEmpty {
                return (explicit, true, true, nil)
            }
            return (RegistryPresets.officialURL, false, true, nil)
        } catch {
            return (RegistryPresets.officialURL, false, exists, error.localizedDescription)
        }
    }

    public static func validateRegistryURL(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.contains(where: { $0.isWhitespace || $0.isNewline }),
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty else {
            throw RegistryError.invalidURL(raw)
        }
        return trimmed
    }

    /// 替换第一条 registry=... 行，删除后续重复 registry 行，其余行保持原样；不存在时追加。
    public static func replaceRegistryLine(in content: String, with newURL: String) -> String {
        var lines = content.components(separatedBy: "\n")
        var output: [String] = []
        var replaced = false
        for line in lines {
            if isRegistryLine(line) {
                if !replaced {
                    output.append("registry=\(newURL)")
                    replaced = true
                }
                continue
            }
            output.append(line)
        }
        lines = output
        var result = lines.joined(separator: "\n")
        if !replaced {
            if result.isEmpty {
                result = "registry=\(newURL)\n"
            } else if result.hasSuffix("\n") {
                result += "registry=\(newURL)\n"
            } else {
                result += "\nregistry=\(newURL)\n"
            }
        }
        return result
    }

    private static func isRegistryLine(_ rawLine: String) -> Bool {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.hasPrefix("#") || line.hasPrefix(";") { return false }
        guard let equal = line.firstIndex(of: "=") else { return false }
        let key = line[..<equal].trimmingCharacters(in: .whitespaces).lowercased()
        return key == "registry"
    }

    @discardableResult
    public static func updateRegistry(_ newURL: String, npmrcURL: URL = defaultNPMRCURL()) throws -> RegistryUpdateResult {
        let validated = try validateRegistryURL(newURL)
        let fm = FileManager.default
        let existed = fm.fileExists(atPath: npmrcURL.path)
        let originalData: Data?
        let originalContent: String

        if existed {
            do {
                originalData = try Data(contentsOf: npmrcURL)
                originalContent = String(decoding: originalData ?? Data(), as: UTF8.self)
            } catch {
                throw RegistryError.readFailed(error.localizedDescription)
            }
        } else {
            originalData = nil
            originalContent = ""
        }

        let previousURL = parseRegistry(from: originalContent) ?? RegistryPresets.officialURL
        let updated = replaceRegistryLine(in: originalContent, with: validated)
        guard let updatedData = updated.data(using: .utf8) else {
            throw RegistryError.writeFailed("无法编码配置内容")
        }

        var backupPath: String?
        if existed, let originalData {
            let backup = backupURL(for: npmrcURL)
            do {
                try originalData.write(to: backup, options: .atomic)
                try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backup.path)
                backupPath = backup.path
            } catch {
                throw RegistryError.writeFailed("备份原配置失败：\(error.localizedDescription)")
            }
        }

        do {
            try updatedData.write(to: npmrcURL, options: .atomic)
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: npmrcURL.path)
        } catch {
            throw RegistryError.writeFailed(error.localizedDescription)
        }

        // 回读校验：确认 registry 指向目标值。
        do {
            let readBack = try String(contentsOf: npmrcURL, encoding: .utf8)
            let parsed = parseRegistry(from: readBack)
            guard let parsed, RegistryPresets.normalize(parsed) == RegistryPresets.normalize(validated) else {
                try? restore(original: originalData, to: npmrcURL)
                throw RegistryError.verificationFailed("registry 行未指向目标地址")
            }
        } catch let error as RegistryError {
            throw error
        } catch {
            try? restore(original: originalData, to: npmrcURL)
            throw RegistryError.verificationFailed(error.localizedDescription)
        }

        return RegistryUpdateResult(
            previousURL: previousURL,
            newURL: validated,
            backupPath: backupPath,
            npmrcPath: npmrcURL.path
        )
    }

    private static func restore(original: Data?, to url: URL) throws {
        let fm = FileManager.default
        if let original {
            try original.write(to: url, options: .atomic)
        } else if fm.fileExists(atPath: url.path) {
            try fm.removeItem(at: url)
        }
    }
}
