import Foundation

public enum ServiceAction: String, Codable, Sendable {
    case start
    case stop
    case restart

    public var brewSubcommand: String { rawValue }

    public var title: String {
        switch self {
        case .start: return "启动服务"
        case .stop: return "停止服务"
        case .restart: return "重启服务"
        }
    }
}

public struct ServiceActionResult: Sendable {
    public let success: Bool
    public let status: Int32
    public let output: String
    public let timedOut: Bool

    public var summary: String {
        let first = output.split(separator: "\n").map(String.init)
            .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?
            .trimmingCharacters(in: .whitespaces) ?? ""
        if timedOut { return "brew services 执行超时" }
        if success { return first.isEmpty ? "操作完成" : first }
        if first.isEmpty { return "退出码 \(status)" }
        return first
    }
}

public enum ServiceActionError: LocalizedError {
    case invalidFormula(String)
    case brewUnavailable

    public var errorDescription: String? {
        switch self {
        case .invalidFormula(let name):
            return "非法的 Homebrew 服务名：\(name)"
        case .brewUnavailable:
            return "未找到 Homebrew，无法管理后台服务"
        }
    }
}

public enum EnvironmentActions {
    public static func isValidFormula(_ name: String) -> Bool {
        guard !name.isEmpty, name.count <= 128 else { return false }
        let pattern = #"^[A-Za-z0-9][A-Za-z0-9@._+-]*$"#
        guard name.range(of: pattern, options: .regularExpression) != nil else { return false }
        return !name.contains("..")
    }

    /// 通过 brew services 管理服务（用户级 LaunchAgent），不调用 sudo。
    public static func runServiceAction(_ action: ServiceAction, formula: String, brewPath: String) throws -> ServiceActionResult {
        guard isValidFormula(formula) else { throw ServiceActionError.invalidFormula(formula) }
        guard FileManager.default.isExecutableFile(atPath: brewPath) else { throw ServiceActionError.brewUnavailable }

        let result = ProcessRunner.run(
            executable: brewPath,
            arguments: ["services", action.brewSubcommand, formula],
            environment: HomebrewScanner.brewEnvironment,
            timeout: 30
        )
        let output = result.combinedOutput
        return ServiceActionResult(
            success: result.isSuccess,
            status: result.status,
            output: output,
            timedOut: result.timedOut
        )
    }
}

public enum ActionLogger {
    public static func defaultLogURL(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent("Library/Logs/EnvSight/actions.log")
    }

    /// 追加操作日志。严禁传入 ~/.npmrc 内容或任何凭证。
    public static func log(action: String, success: Bool, detail: String, logURL: URL = defaultLogURL()) {
        let fm = FileManager.default
        let directory = logURL.deletingLastPathComponent()
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let timestamp = formatter.string(from: Date())
        let cleanedDetail = detail
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " | ")
        let line = "[\(timestamp)] \(success ? "OK " : "ERR") \(action) :: \(cleanedDetail.prefix(800))\n"

        if let attributes = try? fm.attributesOfItem(atPath: logURL.path),
           let size = attributes[.size] as? NSNumber, size.intValue > 2_000_000 {
            let rotated = logURL.deletingLastPathComponent().appendingPathComponent(logURL.lastPathComponent + ".1")
            try? fm.removeItem(at: rotated)
            try? fm.moveItem(at: logURL, to: rotated)
        }

        if let data = line.data(using: .utf8) {
            if fm.fileExists(atPath: logURL.path) {
                if let handle = try? FileHandle(forWritingTo: logURL) {
                    _ = try? handle.seekToEnd()
                    try? handle.write(contentsOf: data)
                    try? handle.close()
                }
            } else {
                try? data.write(to: logURL, options: .atomic)
            }
        }
    }
}
