import Foundation

public struct ProcessResult: Sendable {
    public let status: Int32
    public let stdout: Data
    public let stderr: Data
    public let timedOut: Bool

    public var stdoutText: String {
        String(decoding: stdout, as: UTF8.self)
    }

    public var stderrText: String {
        String(decoding: stderr, as: UTF8.self)
    }

    public var combinedOutput: String {
        let out = stdoutText.trimmingCharacters(in: .whitespacesAndNewlines)
        let err = stderrText.trimmingCharacters(in: .whitespacesAndNewlines)
        if out.isEmpty { return err }
        if err.isEmpty { return out }
        return out + "\n" + err
    }

    public var isSuccess: Bool { status == 0 && !timedOut }
}

/// 安全的外部命令执行器：始终以可执行文件 + 参数数组启动，不经过 shell 拼接。
public enum ProcessRunner {
    private final class DataBox: @unchecked Sendable {
        private let lock = NSLock()
        private var data = Data()

        func append(_ chunk: Data) {
            lock.lock()
            data.append(chunk)
            lock.unlock()
        }

        func value() -> Data {
            lock.lock()
            defer { lock.unlock() }
            return data
        }
    }

    public static func run(
        executable: String,
        arguments: [String] = [],
        environment overrides: [String: String] = [:],
        currentDirectory: String? = nil,
        timeout: TimeInterval = 10
    ) -> ProcessResult {
        guard FileManager.default.isExecutableFile(atPath: executable) else {
            let message = Data("找不到可执行文件：\(executable)".utf8)
            return ProcessResult(status: -1, stdout: Data(), stderr: message, timedOut: false)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let currentDirectory {
            process.currentDirectoryURL = URL(fileURLWithPath: currentDirectory)
        }

        var environment = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        environment["HOME"] = environment["HOME"] ?? home
        environment["PATH"] = environment["PATH"] ?? "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        for (key, value) in overrides {
            environment[key] = value
        }
        process.environment = environment

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        process.standardInput = FileHandle.nullDevice

        let outBox = DataBox()
        let errBox = DataBox()
        let readGroup = DispatchGroup()

        readGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            outBox.append(data)
            readGroup.leave()
        }

        readGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = errPipe.fileHandleForReading.readDataToEndOfFile()
            errBox.append(data)
            readGroup.leave()
        }

        do {
            try process.run()
        } catch {
            // 关闭写端，让读取线程退出
            try? outPipe.fileHandleForWriting.close()
            try? errPipe.fileHandleForWriting.close()
            _ = readGroup.wait(timeout: .now() + 1)
            let message = Data("无法启动 \(executable)：\(error.localizedDescription)".utf8)
            return ProcessResult(status: -1, stdout: Data(), stderr: message, timedOut: false)
        }

        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }

        var timedOut = false
        if finished.wait(timeout: .now() + max(0.05, timeout)) == .timedOut {
            timedOut = true
            process.terminate()
            if finished.wait(timeout: .now() + 1.0) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                _ = finished.wait(timeout: .now() + 1.0)
            }
        }

        // 子进程已结束，正常情况下管道很快 EOF；设置上限避免后台服务继承管道导致卡死。
        _ = readGroup.wait(timeout: .now() + 2.0)

        let status: Int32 = timedOut ? -2 : process.terminationStatus
        return ProcessResult(status: status, stdout: outBox.value(), stderr: errBox.value(), timedOut: timedOut)
    }

    /// 快捷方法：在登录 shell PATH 中查找并执行命令，不经过 shell 字符串拼接。
    public static func runCommand(
        _ name: String,
        arguments: [String] = [],
        path: String,
        environment overrides: [String: String] = [:],
        timeout: TimeInterval = 10
    ) -> ProcessResult? {
        guard let executable = ExecutableLocator.find(name, inPath: path) else { return nil }
        return run(executable: executable, arguments: arguments, environment: overrides, timeout: timeout)
    }
}

public enum ExecutableLocator {
    public static func find(_ name: String, inPath path: String) -> String? {
        for directory in path.split(separator: ":", omittingEmptySubsequences: true) {
            let candidate = URL(fileURLWithPath: String(directory)).appendingPathComponent(name).path
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    public static func find(_ name: String, inDirectories directories: [String]) -> String? {
        for directory in directories {
            let candidate = URL(fileURLWithPath: directory).appendingPathComponent(name).path
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }
}
