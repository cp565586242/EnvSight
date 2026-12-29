import Foundation
import EnvSightCore

let arguments = Array(CommandLine.arguments.dropFirst())
let wantsJSON = arguments.contains("--json")
let quiet = arguments.contains("--quiet")

let snapshot = EnvironmentScanner.scan { phase in
    if !quiet && !wantsJSON {
        FileHandle.standardError.write(Data("… \(phase)\n".utf8))
    }
}

if wantsJSON {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let data = try encoder.encode(snapshot)
    FileHandle.standardOutput.write(data)
    FileHandle.standardOutput.write(Data("\n".utf8))
} else {
    var lines: [String] = []
    let formatter = ISO8601DateFormatter()
    lines.append("EnvSight 环境快照 · \(formatter.string(from: snapshot.scannedAt)) · 用时 \(String(format: "%.2f", snapshot.duration))s")
    lines.append("Shell PATH：\(snapshot.shellName) · \(snapshot.pathFromLoginShell ? "登录 shell" : "进程环境回退") · \(snapshot.pathEntries.count) 项")
    lines.append("已发现工具与命令：\(snapshot.tools.count)（内置目录 \(snapshot.catalogTools.count) · 其他 \(snapshot.otherTools.count) · 自定义命令 \(snapshot.customCommandCount)）")
    for category in ToolCategory.allCases {
        let count = snapshot.categoryCounts[category] ?? 0
        if count > 0 {
            let names = snapshot.tools.filter { $0.category == category }.prefix(6).map(\.name).joined(separator: "、")
            lines.append("  - \(category.title)（\(count)）：\(names)")
        }
    }
    lines.append("Homebrew：\(snapshot.brewInstalled ? (snapshot.brewVersion ?? "已安装") : "未安装") · \(snapshot.brewFormulaCount) 个公式 · \(snapshot.brewLibraryCount) 个库/依赖组件")
    lines.append("后台服务：\(snapshot.runningServices.count)/\(snapshot.services.count) 运行中" + (snapshot.services.isEmpty ? "" : " · " + snapshot.services.map { "\($0.displayName)=\($0.statusTitle)" }.joined(separator: "、")))
    if let nginx = snapshot.nginx, let configPath = nginx.configPath {
        let projectNames = nginx.projects.map(\.displayName).joined(separator: "、")
        lines.append("Nginx 项目：\(nginx.projects.count) 个" + (projectNames.isEmpty ? "" : " · \(projectNames)") + " · \(configPath)")
    }
    let nodeManager = snapshot.nodeManager
    if nodeManager.isInstalled {
        let versions = nodeManager.versions.map { "\($0.version)\($0.isActive ? "（当前）" : "")\($0.isDefault ? "（默认）" : "")" }.joined(separator: "、")
        lines.append("\(nodeManager.displayName)：\(nodeManager.versions.count) 个 Node 版本 · \(versions) · 默认 \(nodeManager.defaultVersion ?? "未设置")")
    } else {
        lines.append("Node 版本管理器（nvm / fnm）：未检测到")
    }
    lines.append("npm registry：\(snapshot.registry.currentName) \(snapshot.registry.currentURL)（nrm \(snapshot.registry.nrmInstalled ? "已安装" : "未安装")）")
    lines.append("环境体检：\(snapshot.warningCount) 条留意 / \(snapshot.infoCount) 条提示")
    for finding in snapshot.health {
        lines.append("  [\(finding.severity.title)] \(finding.title) — \(finding.detail)")
    }
    lines.append("尚未安装的常用工具：\(snapshot.missingTools.map(\.name).joined(separator: "、"))")
    if !snapshot.warnings.isEmpty {
        lines.append("扫描警告：\(snapshot.warnings.joined(separator: "；"))")
    }
    print(lines.joined(separator: "\n"))
}
