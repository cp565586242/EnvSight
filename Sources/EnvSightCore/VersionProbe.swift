import Foundation

public enum VersionProbe {
    /// 从命令输出中提取第一个版本号，例如 "uv 0.9.5 (abc)" → "0.9.5"。
    public static func firstVersion(in text: String) -> String? {
        let pattern = #"(?<![0-9.])(\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > 1 else { return nil }
        var value = ns.substring(with: match.range(at: 1))
        while value.hasSuffix(".") { value.removeLast() }
        return value.isEmpty ? nil : value
    }

    /// 使用绝对路径直接执行命令并解析版本，不经过 shell。
    public static func probe(executable: String, arguments: [String], timeout: TimeInterval = 1.5) -> String? {
        let result = ProcessRunner.run(
            executable: executable,
            arguments: arguments,
            environment: ["NO_COLOR": "1", "CLICOLOR": "0", "HOMEBREW_NO_AUTO_UPDATE": "1", "HOMEBREW_NO_ANALYTICS": "1"],
            timeout: timeout
        )
        guard !result.timedOut, result.status == 0 else { return nil }
        let output = result.stdoutText.isEmpty ? result.stderrText : result.stdoutText + "\n" + result.stderrText
        return firstVersion(in: output)
    }
}
