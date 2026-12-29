import Foundation

// MARK: - 在线目录模型

public struct NodeRelease: Codable, Hashable, Identifiable, Sendable {
    public var version: String
    public var date: String?
    public var lts: String?
    public var npmVersion: String?

    public var id: String { version }
    public var isLTS: Bool { lts != nil }

    public init(version: String, date: String? = nil, lts: String? = nil, npmVersion: String? = nil) {
        self.version = version
        self.date = date
        self.lts = lts
        self.npmVersion = npmVersion
    }
}

public struct NpmPackageInfo: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var version: String
    public var summary: String?
    public var homepage: String?
    public var weeklyDownloads: Int?

    public var id: String { name }

    public init(name: String, version: String, summary: String? = nil, homepage: String? = nil, weeklyDownloads: Int? = nil) {
        self.name = name
        self.version = version
        self.summary = summary
        self.homepage = homepage
        self.weeklyDownloads = weeklyDownloads
    }
}

public struct BrewFormulaInfo: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var version: String
    public var summary: String?
    public var homepage: String?

    public var id: String { name }

    public init(name: String, version: String, summary: String? = nil, homepage: String? = nil) {
        self.name = name
        self.version = version
        self.summary = summary
        self.homepage = homepage
    }
}

public struct NpmRecommendedPackage: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var category: String
    public var summary: String

    public var id: String { name }

    public init(name: String, category: String, summary: String) {
        self.name = name
        self.category = category
        self.summary = summary
    }
}

public struct BrewRecommendedFormula: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var category: String
    public var summary: String

    public var id: String { name }

    public init(name: String, category: String, summary: String) {
        self.name = name
        self.category = category
        self.summary = summary
    }
}

// MARK: - 推荐目录

public enum NpmRecommendedCatalog {
    /// 在线目录只提供包名、分类与中文简介；最新版本号实时从 npm registry 获取。
    public static let all: [NpmRecommendedPackage] = [
        NpmRecommendedPackage(name: "nrm", category: "源管理", summary: "npm registry 源管理器，一行命令切换 npm、淘宝、腾讯等镜像源。"),
        NpmRecommendedPackage(name: "pnpm", category: "包管理", summary: "节省磁盘空间、安装速度更快的 Node 包管理器。"),
        NpmRecommendedPackage(name: "yarn", category: "包管理", summary: "经典的 Node 包管理器，支持 Plug'n'Play 与 workspaces。"),
        NpmRecommendedPackage(name: "typescript", category: "语言工具", summary: "TypeScript 编译器 tsc，为 JavaScript 增加静态类型检查。"),
        NpmRecommendedPackage(name: "tsx", category: "语言工具", summary: "无需配置即可直接运行 TypeScript 与 ESM 脚本。"),
        NpmRecommendedPackage(name: "ts-node", category: "语言工具", summary: "在 Node.js 中直接执行 TypeScript 代码。"),
        NpmRecommendedPackage(name: "nodemon", category: "开发工具", summary: "监听文件变化并自动重启 Node.js 应用。"),
        NpmRecommendedPackage(name: "pm2", category: "部署与托管", summary: "Node.js 进程守护与进程管理工具，支持日志、集群与自启配置。"),
        NpmRecommendedPackage(name: "serve", category: "开发工具", summary: "快速把本地目录作为静态网站服务器启动。"),
        NpmRecommendedPackage(name: "http-server", category: "开发工具", summary: "零配置的本地 HTTP 静态文件服务器。"),
        NpmRecommendedPackage(name: "vercel", category: "部署与托管", summary: "Vercel 命令行工具，用于部署与管理局端项目。"),
        NpmRecommendedPackage(name: "netlify-cli", category: "部署与托管", summary: "Netlify 命令行工具，用于本地开发与站点部署。"),
        NpmRecommendedPackage(name: "wrangler", category: "部署与托管", summary: "Cloudflare Workers、Pages 与 KV 的命令行工具。"),
        NpmRecommendedPackage(name: "eslint", category: "代码质量", summary: "JavaScript / TypeScript 代码检查与修复工具。"),
        NpmRecommendedPackage(name: "prettier", category: "代码质量", summary: "统一代码格式的自动格式化工具。"),
        NpmRecommendedPackage(name: "@biomejs/biome", category: "代码质量", summary: "集成格式化与静态检查的高性能 Rust 工具链。"),
        NpmRecommendedPackage(name: "@nestjs/cli", category: "构建与框架", summary: "NestJS 命令行工具，用于生成项目、模块与服务。"),
        NpmRecommendedPackage(name: "@angular/cli", category: "构建与框架", summary: "Angular 官方命令行工具，创建与构建 Angular 应用。"),
        NpmRecommendedPackage(name: "@vue/cli", category: "构建与框架", summary: "Vue.js 项目脚手架与开发命令行工具。"),
        NpmRecommendedPackage(name: "create-vite", category: "构建与框架", summary: "快速创建 Vite 项目的脚手架命令。"),
        NpmRecommendedPackage(name: "create-next-app", category: "构建与框架", summary: "创建 Next.js 应用的官方脚手架。"),
        NpmRecommendedPackage(name: "turbo", category: "构建与框架", summary: "Turborepo 高性能构建系统，用于管理 monorepo。"),
        NpmRecommendedPackage(name: "sass", category: "开发工具", summary: "Sass / SCSS 样式表预处理器命令行工具。"),
        NpmRecommendedPackage(name: "@antfu/ni", category: "开发工具", summary: "自动识别项目包管理器并运行对应命令的统一 CLI。"),
        NpmRecommendedPackage(name: "@anthropic-ai/claude-code", category: "大模型", summary: "Anthropic Claude Code，在终端中协作编写与修改代码的 AI 编程助手。"),
        NpmRecommendedPackage(name: "@openai/codex", category: "大模型", summary: "OpenAI Codex CLI，在终端中运行的 AI 编程代理。"),
        NpmRecommendedPackage(name: "@deepseek-ai/dsh", category: "大模型", summary: "DeepSeek Harness 命令行工具，在终端中使用 DeepSeek 模型辅助开发。"),
        NpmRecommendedPackage(name: "@tencent-ai/codebuddy-code", category: "大模型", summary: "腾讯 CodeBuddy Code，AI 编程助手命令行工具。"),
        NpmRecommendedPackage(name: "@google/gemini-cli", category: "大模型", summary: "Google Gemini CLI，在终端中调用 Gemini 模型处理代码与任务。"),
        NpmRecommendedPackage(name: "opencode-ai", category: "大模型", summary: "OpenCode 开源 AI 编程代理，支持多种模型提供商。")
    ]
}

public enum BrewRecommendedCatalog {
    /// 仅包含 Homebrew core 中存在、且已验证可用于 `brew info --json=v2 --formula` 的 formula。
    public static let all: [BrewRecommendedFormula] = [
        BrewRecommendedFormula(name: "nvm", category: "版本管理", summary: "Node.js 版本管理器（shell 函数形式），用于安装和切换多个 Node 版本。"),
        BrewRecommendedFormula(name: "node", category: "运行时", summary: "Node.js JavaScript 运行时（Homebrew 单版本安装，多版本建议使用 nvm / fnm）。"),
        BrewRecommendedFormula(name: "jq", category: "开发工具", summary: "轻量级 JSON 命令行处理器，支持过滤、查询与格式化。"),
        BrewRecommendedFormula(name: "nginx", category: "Web 服务", summary: "高性能 HTTP 反向代理与静态网站服务器。"),
        BrewRecommendedFormula(name: "redis", category: "数据库", summary: "内存键值数据库，常用于缓存、会话与消息队列。"),
        BrewRecommendedFormula(name: "mysql", category: "数据库", summary: "MySQL 关系型数据库服务器与客户端。"),
        BrewRecommendedFormula(name: "postgresql@17", category: "数据库", summary: "PostgreSQL 17 关系型数据库。"),
        BrewRecommendedFormula(name: "caddy", category: "Web 服务", summary: "自动 HTTPS 的现代 Web 服务器与反向代理。"),
        BrewRecommendedFormula(name: "tomcat@9", category: "Web 服务", summary: "Apache Tomcat 9 Servlet 容器，用于运行 Java Web 应用。"),
        BrewRecommendedFormula(name: "go", category: "运行时", summary: "Go 语言工具链，包含编译器、go 命令与标准库。"),
        BrewRecommendedFormula(name: "python@3.13", category: "运行时", summary: "Python 3.13 解释器与标准库。"),
        BrewRecommendedFormula(name: "openjdk", category: "运行时", summary: "OpenJDK Java 运行时与开发工具包。"),
        BrewRecommendedFormula(name: "gh", category: "开发工具", summary: "GitHub 官方命令行工具，管理仓库、Issue 与 Pull Request。"),
        BrewRecommendedFormula(name: "ripgrep", category: "开发工具", summary: "高速递归文本搜索工具 rg，自动遵守 .gitignore。"),
        BrewRecommendedFormula(name: "fd", category: "开发工具", summary: "简单快速的 find 替代品，按文件名查找文件。"),
        BrewRecommendedFormula(name: "fzf", category: "开发工具", summary: "通用命令行模糊查找器，可与 shell 与编辑器集成。"),
        BrewRecommendedFormula(name: "bat", category: "开发工具", summary: "带语法高亮与 Git 集成的 cat 替代品。"),
        BrewRecommendedFormula(name: "htop", category: "开发工具", summary: "交互式系统进程与资源监视器。"),
        BrewRecommendedFormula(name: "tmux", category: "开发工具", summary: "终端复用器，用于在会话、窗口与面板中保持任务运行。"),
        BrewRecommendedFormula(name: "wget", category: "开发工具", summary: "命令行 HTTP/FTP 文件下载工具。"),
        BrewRecommendedFormula(name: "ffmpeg", category: "开发工具", summary: "音视频转换、录制与流媒体处理工具集。"),
        BrewRecommendedFormula(name: "mkcert", category: "开发工具", summary: "生成本地受信任的开发用 HTTPS 证书。"),
        BrewRecommendedFormula(name: "opentofu", category: "开发工具", summary: "开源基础设施即代码工具，Terraform 的可替代实现。"),
        BrewRecommendedFormula(name: "kubernetes-cli", category: "开发工具", summary: "Kubernetes 命令行工具 kubectl。"),
        BrewRecommendedFormula(name: "helm", category: "开发工具", summary: "Kubernetes 应用包管理与部署工具。"),
        BrewRecommendedFormula(name: "pnpm", category: "包管理", summary: "pnpm 包管理器（Homebrew 独立安装，不依赖 npm）。"),
        BrewRecommendedFormula(name: "yarn", category: "包管理", summary: "Yarn 包管理器（Homebrew 独立安装）。"),
        BrewRecommendedFormula(name: "nrm", category: "源管理", summary: "npm registry 源管理器（Homebrew 安装方式）。"),
        BrewRecommendedFormula(name: "sqlite", category: "数据库", summary: "SQLite 命令行客户端与开发库。"),
        BrewRecommendedFormula(name: "imagemagick", category: "开发工具", summary: "命令行图像处理与格式转换工具集（magick、convert）。")
    ]
}

// MARK: - 输入校验

public enum PackageValidator {
    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    /// 允许 v26.15.1 / 26.15.1 / v26.15.1-rc.1，统一输出 v 前缀。
    public static func normalizeNodeVersion(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text == raw, !text.isEmpty, text.count <= 48, !text.contains("..") else { return nil }
        let pattern = #"^v?[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z][0-9A-Za-z.-]*)?$"#
        guard matches(text, pattern) else { return nil }
        return text.hasPrefix("v") ? text : "v" + text
    }

    /// 校验 npm 包名（支持 @scope/name），拒绝路径分隔符滥用、空白与以 - 开头的参数注入。
    public static func isValidNpmPackageName(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text == raw, !text.isEmpty, text.count <= 214, !text.contains("..") else { return false }
        if text.hasPrefix("@") {
            return matches(text, #"^@[A-Za-z0-9][A-Za-z0-9._~-]*/[A-Za-z0-9][A-Za-z0-9._~-]*$"#)
        }
        return matches(text, #"^[A-Za-z0-9][A-Za-z0-9._~-]*$"#)
    }

    /// 用于 `name@selector` 的版本选择器，仅支持 latest / next / 语义化版本等安全字符。
    public static func isValidNpmVersionSelector(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text == raw, !text.isEmpty, text.count <= 64, !text.contains("..") else { return false }
        return matches(text, #"^[A-Za-z0-9][A-Za-z0-9._+-]*$"#)
    }

    public static func npmInstallSpec(name: String, versionSelector: String = "latest") -> String? {
        guard isValidNpmPackageName(name), isValidNpmVersionSelector(versionSelector) else { return nil }
        return "\(name)@\(versionSelector)"
    }

    public static func isValidNpmSearchQuery(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 80 else { return false }
        return matches(text, #"^[\p{L}\p{N}@][\p{L}\p{N}@._/+\- ]*$"#)
    }

    /// Homebrew formula 名称（含 postgresql@17 / tomcat@9 / imagemagick 等）。
    public static func isValidBrewFormula(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text == raw, !text.isEmpty, text.count <= 128, !text.contains("..") else { return false }
        return matches(text, #"^[A-Za-z0-9][A-Za-z0-9@._+-]*$"#)
    }

    /// brew search 的搜索词，避免以 - 开头被当作命令行选项。
    public static func isValidBrewSearchQuery(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text == raw, !text.isEmpty, text.count <= 64, !text.contains("..") else { return false }
        return matches(text, #"^[A-Za-z0-9][A-Za-z0-9@._+-]*$"#)
    }
}

// MARK: - 命令构造

public enum PackageEcosystem: String, Codable, Sendable {
    case nvm
    case npm
    case brew

    public var title: String {
        switch self {
        case .nvm: return "Node 版本（nvm / fnm）"
        case .npm: return "npm 全局包"
        case .brew: return "Homebrew 软件"
        }
    }
}

public enum PackageAction: String, Codable, Sendable {
    case install
    case update
    case uninstall

    public var title: String {
        switch self {
        case .install: return "安装"
        case .update: return "更新"
        case .uninstall: return "卸载"
        }
    }
}

public enum PackageCommandBuilder {
    /// nvm 通过位置参数接收版本号，不把版本拼进 shell 脚本。
    public static func nvmArguments(action: PackageAction, version: String) -> [String]? {
        guard action == .install || action == .uninstall,
              let normalized = PackageValidator.normalizeNodeVersion(version) else { return nil }
        return [action == .install ? "install" : "uninstall", normalized]
    }

    /// fnm 的 install / uninstall 与 nvm 使用相同的子命令名，版本号同样走位置参数。
    public static func fnmArguments(action: PackageAction, version: String) -> [String]? {
        guard action == .install || action == .uninstall,
              let normalized = PackageValidator.normalizeNodeVersion(version) else { return nil }
        return [action == .install ? "install" : "uninstall", normalized]
    }

    public static func npmArguments(action: PackageAction, name: String, versionSelector: String = "latest") -> [String]? {
        guard PackageValidator.isValidNpmPackageName(name) else { return nil }
        switch action {
        case .install, .update:
            guard let spec = PackageValidator.npmInstallSpec(name: name, versionSelector: versionSelector) else { return nil }
            return ["install", "-g", spec]
        case .uninstall:
            guard name != "npm" else { return nil }
            return ["uninstall", "-g", name]
        }
    }

    public static func brewArguments(action: PackageAction, formula: String) -> [String]? {
        guard PackageValidator.isValidBrewFormula(formula) else { return nil }
        switch action {
        case .install: return ["install", formula]
        case .update: return ["upgrade", formula]
        case .uninstall: return ["uninstall", formula]
        }
    }
}

// MARK: - 操作描述

public struct PackageOperation: Codable, Hashable, Sendable {
    public var action: PackageAction
    public var ecosystem: PackageEcosystem
    public var name: String
    public var versionSelector: String?
    public var installedVersion: String?
    public var targetVersion: String?
    public var targetNodeVersion: String?
    /// Node 版本操作使用的管理器；nil 时按快照当前生效的管理器执行。
    public var nodeManager: NodeManagerKind?

    public init(
        action: PackageAction,
        ecosystem: PackageEcosystem,
        name: String,
        versionSelector: String? = nil,
        installedVersion: String? = nil,
        targetVersion: String? = nil,
        targetNodeVersion: String? = nil,
        nodeManager: NodeManagerKind? = nil
    ) {
        self.action = action
        self.ecosystem = ecosystem
        self.name = name
        self.versionSelector = versionSelector
        self.installedVersion = installedVersion
        self.targetVersion = targetVersion
        self.targetNodeVersion = targetNodeVersion
        self.nodeManager = nodeManager
    }

    public var title: String {
        switch ecosystem {
        case .nvm:
            return "\(action.title) Node \(name)"
        case .npm:
            return "\(action.title) npm 包 \(name)"
        case .brew:
            return "\(action.title) Homebrew 软件 \(name)"
        }
    }

    public var confirmTitle: String { "确认\(action.title)" }

    public var isDestructive: Bool { action == .uninstall }

    public var symbol: String {
        switch action {
        case .install: return "arrow.down.circle"
        case .update: return "arrow.triangle.2.circlepath"
        case .uninstall: return "trash"
        }
    }

    public var commandPreview: String {
        switch ecosystem {
        case .nvm:
            let subcommand = action == .install ? "install" : "uninstall"
            let managerName = nodeManager?.displayName ?? "nvm"
            return "\(managerName) \(subcommand) \(name)"
        case .npm:
            if action == .uninstall { return "npm uninstall -g \(name)" }
            let selector = versionSelector ?? "latest"
            return "npm install -g \(name)@\(selector)"
        case .brew:
            let subcommand: String
            switch action {
            case .install: subcommand = "install"
            case .update: subcommand = "upgrade"
            case .uninstall: subcommand = "uninstall"
            }
            return "brew \(subcommand) \(name)"
        }
    }

    public var auditLabel: String {
        if ecosystem == .npm, let targetNodeVersion {
            return "\(commandPreview) [node \(targetNodeVersion)]"
        }
        return commandPreview
    }
}

// MARK: - 执行错误与结果

public enum PackageActionError: LocalizedError {
    case snapshotUnavailable
    case nvmUnavailable
    case fnmUnavailable
    case npmUnavailable
    case brewUnavailable
    case invalidOperation(String)
    case invalidPackageName(String)
    case protectedPackage(String)
    case nodeVersionActiveOrDefault(String)
    case targetNodeUnavailable(String)
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .snapshotUnavailable:
            return "尚未完成环境扫描，无法执行安装操作"
        case .nvmUnavailable:
            return "未找到可用的 nvm 或 nvm.sh，无法管理 Node 版本"
        case .fnmUnavailable:
            return "未找到可用的 fnm 或 fnm 可执行文件，无法管理 Node 版本"
        case .npmUnavailable:
            return "未找到可用的 npm 可执行文件，无法管理全局包"
        case .brewUnavailable:
            return "未检测到可用的 Homebrew，无法管理 Homebrew 软件"
        case .invalidOperation(let reason):
            return reason
        case .invalidPackageName(let name):
            return "包名不合法：\(name)"
        case .protectedPackage(let name):
            return "\(name) 是 Node 自带的包，卸载会破坏当前 Node 环境，EnvSight 已禁止此操作"
        case .nodeVersionActiveOrDefault(let version):
            return "Node \(version) 是当前生效或默认版本，不能卸载；请先切换默认版本并重新打开终端"
        case .targetNodeUnavailable(let version):
            return "目标 Node 版本 \(version) 不可用或缺少 npm，请重新扫描后重试"
        case .commandFailed(let message):
            return message
        }
    }
}

public struct PackageCommandResult: Sendable {
    public let success: Bool
    public let status: Int32
    public let output: String
    public let timedOut: Bool

    public init(success: Bool, status: Int32, output: String, timedOut: Bool) {
        self.success = success
        self.status = status
        self.output = output
        self.timedOut = timedOut
    }

    public var summary: String {
        if timedOut { return "命令执行超时，已终止进程" }
        let lines = output.split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if success {
            if let last = lines.last, last.count <= 120 { return last }
            return "退出码 0"
        }
        if lines.isEmpty { return "退出码 \(status)" }
        let preview = lines.prefix(2).joined(separator: " · ")
        return preview.count > 240 ? String(preview.prefix(237)) + "..." : preview
    }
}

// MARK: - 命令执行器

public enum PackageCommandRunner {
    private static let basePath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

    public static func runNVM(
        nvmDir: String,
        nvmScriptPath: String? = nil,
        arguments: [String],
        timeout: TimeInterval = 900
    ) -> PackageCommandResult {
        let fm = FileManager.default
        let candidates = [nvmScriptPath, nvmDir + "/nvm.sh"].compactMap { $0 }
        guard let scriptPath = candidates.first(where: { fm.fileExists(atPath: $0) }) else {
            return PackageCommandResult(success: false, status: -1, output: "找不到 nvm.sh：\(nvmDir)/nvm.sh", timedOut: false)
        }
        guard fm.isExecutableFile(atPath: "/bin/zsh") else {
            return PackageCommandResult(success: false, status: -1, output: "找不到 /bin/zsh", timedOut: false)
        }

        // 固定脚本只负责加载 nvm.sh，版本号等全部通过位置参数传入，不拼接用户输入。
        let script = """
        export NVM_DIR="$1"
        __envsight_nvm_script="$2"
        shift 2
        . "$__envsight_nvm_script"
        nvm "$@"
        """
        let existingPath = ProcessInfo.processInfo.environment["PATH"] ?? basePath
        let path = basePath + ":" + existingPath
        let environment: [String: String] = [
            "NVM_DIR": nvmDir,
            "PATH": path,
            "NO_COLOR": "1",
            "TERM": "dumb",
            "HOMEBREW_NO_AUTO_UPDATE": "1",
            "HOMEBREW_NO_ANALYTICS": "1"
        ]
        let result = ProcessRunner.run(
            executable: "/bin/zsh",
            arguments: ["-c", script, "envsight-nvm", nvmDir, scriptPath] + arguments,
            environment: environment,
            timeout: timeout
        )
        return PackageCommandResult(
            success: result.isSuccess,
            status: result.status,
            output: result.combinedOutput,
            timedOut: result.timedOut
        )
    }

    /// 直接调用 fnm 可执行文件，版本号等全部通过参数数组传入，不经过 shell 拼接。
    public static func runFNM(
        fnmExecutable: String,
        fnmDir: String,
        arguments: [String],
        timeout: TimeInterval = 900
    ) -> PackageCommandResult {
        guard FileManager.default.isExecutableFile(atPath: fnmExecutable) else {
            return PackageCommandResult(success: false, status: -1, output: "找不到 fnm：\(fnmExecutable)", timedOut: false)
        }
        let existingPath = ProcessInfo.processInfo.environment["PATH"] ?? basePath
        let path = basePath + ":" + existingPath
        let environment: [String: String] = [
            "FNM_DIR": fnmDir,
            "PATH": path,
            "NO_COLOR": "1",
            "TERM": "dumb"
        ]
        let result = ProcessRunner.run(
            executable: fnmExecutable,
            arguments: arguments,
            environment: environment,
            timeout: timeout
        )
        return PackageCommandResult(
            success: result.isSuccess,
            status: result.status,
            output: result.combinedOutput,
            timedOut: result.timedOut
        )
    }

    public static func runNPM(
        npmExecutable: String,
        nodeBinPath: String? = nil,
        arguments: [String],
        timeout: TimeInterval = 900
    ) -> PackageCommandResult {
        guard FileManager.default.isExecutableFile(atPath: npmExecutable) else {
            return PackageCommandResult(success: false, status: -1, output: "找不到 npm：\(npmExecutable)", timedOut: false)
        }
        let existingPath = ProcessInfo.processInfo.environment["PATH"] ?? basePath
        var pathParts: [String] = []
        if let nodeBinPath, !nodeBinPath.isEmpty { pathParts.append(nodeBinPath) }
        pathParts.append(contentsOf: [basePath, existingPath])
        let environment: [String: String] = [
            "PATH": pathParts.joined(separator: ":"),
            "NO_COLOR": "1",
            "TERM": "dumb",
            "npm_config_color": "false",
            "npm_config_update_notifier": "false",
            "npm_config_fund": "false",
            "npm_config_audit": "false"
        ]
        let result = ProcessRunner.run(
            executable: npmExecutable,
            arguments: arguments,
            environment: environment,
            timeout: timeout
        )
        return PackageCommandResult(
            success: result.isSuccess,
            status: result.status,
            output: result.combinedOutput,
            timedOut: result.timedOut
        )
    }

    static func brewProcessEnvironment(brewPath: String) -> [String: String] {
        var environment = HomebrewScanner.brewEnvironment
        let brewBin = URL(fileURLWithPath: brewPath).deletingLastPathComponent().path
        var parts = [brewBin]
        for part in basePath.split(separator: ":") where !parts.contains(String(part)) {
            parts.append(String(part))
        }
        environment["PATH"] = parts.joined(separator: ":")
        return environment
    }

    public static func runBrew(
        brewPath: String,
        arguments: [String],
        timeout: TimeInterval = 900
    ) -> PackageCommandResult {
        guard FileManager.default.isExecutableFile(atPath: brewPath) else {
            return PackageCommandResult(success: false, status: -1, output: "找不到 Homebrew：\(brewPath)", timedOut: false)
        }
        let result = ProcessRunner.run(
            executable: brewPath,
            arguments: arguments,
            environment: brewProcessEnvironment(brewPath: brewPath),
            timeout: timeout
        )
        return PackageCommandResult(
            success: result.isSuccess,
            status: result.status,
            output: result.combinedOutput,
            timedOut: result.timedOut
        )
    }
}

// MARK: - 操作执行

public enum PackageActionExecutor {
    public static func execute(
        _ operation: PackageOperation,
        snapshot: ScanSnapshot?,
        timeout: TimeInterval = 900
    ) throws -> PackageCommandResult {
        guard let snapshot else { throw PackageActionError.snapshotUnavailable }

        switch operation.ecosystem {
        case .nvm:
            return try executeNode(operation, snapshot: snapshot, timeout: timeout)
        case .npm:
            return try executeNPM(operation, snapshot: snapshot, timeout: timeout)
        case .brew:
            return try executeBrew(operation, snapshot: snapshot, timeout: timeout)
        }
    }

    private static func executeNode(_ operation: PackageOperation, snapshot: ScanSnapshot, timeout: TimeInterval) throws -> PackageCommandResult {
        if operation.action == .update {
            throw PackageActionError.invalidOperation("Node 版本不支持原地更新，请安装新版本后切换默认版本")
        }
        let managerKind = operation.nodeManager ?? snapshot.nodeManager.kind
        let arguments: [String]?
        switch managerKind {
        case .nvm:
            arguments = PackageCommandBuilder.nvmArguments(action: operation.action, version: operation.name)
        case .fnm:
            arguments = PackageCommandBuilder.fnmArguments(action: operation.action, version: operation.name)
        }
        guard let arguments, let version = PackageValidator.normalizeNodeVersion(operation.name) else {
            throw PackageActionError.invalidOperation("Node 版本号不合法：\(operation.name)")
        }

        switch managerKind {
        case .nvm:
            guard snapshot.nvm.isInstalled else { throw PackageActionError.nvmUnavailable }
            guard let script = nvmScriptPath(snapshot: snapshot) else { throw PackageActionError.nvmUnavailable }
            try validateNodeOperation(operation, version: version, versions: snapshot.nvm.versions)
            return PackageCommandRunner.runNVM(
                nvmDir: snapshot.nvm.nvmDir,
                nvmScriptPath: script,
                arguments: arguments,
                timeout: timeout
            )

        case .fnm:
            guard let fnm = snapshot.fnm, fnm.isInstalled, let executable = fnm.fnmExecutablePath,
                  FileManager.default.isExecutableFile(atPath: executable) else {
                throw PackageActionError.fnmUnavailable
            }
            try validateNodeOperation(operation, version: version, versions: fnm.versions)
            return PackageCommandRunner.runFNM(
                fnmExecutable: executable,
                fnmDir: fnm.fnmDir,
                arguments: arguments,
                timeout: timeout
            )
        }
    }

    private static func validateNodeOperation(
        _ operation: PackageOperation,
        version: String,
        versions: [NodeVersion]
    ) throws {
        switch operation.action {
        case .install:
            if versions.contains(where: { $0.version == version }) {
                throw PackageActionError.invalidOperation("Node \(version) 已安装，无需重复安装")
            }
        case .uninstall:
            guard let installed = versions.first(where: { $0.version == version }) else {
                throw PackageActionError.invalidOperation("Node \(version) 尚未安装")
            }
            if installed.isActive || installed.isDefault {
                throw PackageActionError.nodeVersionActiveOrDefault(version)
            }
        case .update:
            throw PackageActionError.invalidOperation("Node 版本不支持原地更新，请安装新版本后切换默认版本")
        }
    }

    private static func executeNPM(_ operation: PackageOperation, snapshot: ScanSnapshot, timeout: TimeInterval) throws -> PackageCommandResult {
        guard PackageValidator.isValidNpmPackageName(operation.name) else {
            throw PackageActionError.invalidPackageName(operation.name)
        }

        let manager = snapshot.nodeManager
        let targetNode: NodeVersion?
        if let explicit = operation.targetNodeVersion {
            let normalized = PackageValidator.normalizeNodeVersion(explicit) ?? explicit
            guard let node = manager.versions.first(where: { $0.version == normalized }) else {
                throw PackageActionError.targetNodeUnavailable(explicit)
            }
            targetNode = node
        } else if let active = manager.activeVersion {
            targetNode = manager.versions.first(where: { $0.version == active })
        } else {
            targetNode = nil
        }

        let npmExecutable: String
        let nodeBinPath: String?
        if let targetNode {
            let candidate = targetNode.binPath + "/npm"
            guard FileManager.default.isExecutableFile(atPath: candidate) else {
                throw PackageActionError.targetNodeUnavailable(targetNode.version)
            }
            npmExecutable = candidate
            nodeBinPath = targetNode.binPath
        } else {
            if operation.targetNodeVersion != nil {
                throw PackageActionError.targetNodeUnavailable(operation.targetNodeVersion ?? "")
            }
            guard let fallback = fallbackNpmPath(snapshot: snapshot) else {
                throw PackageActionError.npmUnavailable
            }
            npmExecutable = fallback
            nodeBinPath = URL(fileURLWithPath: fallback).deletingLastPathComponent().path
        }

        switch operation.action {
        case .install:
            if let targetNode, targetNode.globalPackages.contains(where: { $0.name == operation.name }) {
                throw PackageActionError.invalidOperation("\(operation.name) 已安装在 Node \(targetNode.version)，无需重复安装")
            }
        case .update:
            guard let targetNode else {
                throw PackageActionError.targetNodeUnavailable(operation.targetNodeVersion ?? "当前 PATH")
            }
            guard targetNode.globalPackages.contains(where: { $0.name == operation.name }) else {
                throw PackageActionError.invalidOperation("Node \(targetNode.version) 中未安装 \(operation.name)，请重新扫描后再试")
            }
        case .uninstall:
            if operation.name == "npm" {
                throw PackageActionError.protectedPackage("npm")
            }
            guard let targetNode else {
                throw PackageActionError.targetNodeUnavailable(operation.targetNodeVersion ?? "当前 PATH")
            }
            guard targetNode.globalPackages.contains(where: { $0.name == operation.name }) else {
                throw PackageActionError.invalidOperation("Node \(targetNode.version) 中未安装 \(operation.name)，请重新扫描后再试")
            }
        }

        guard let arguments = PackageCommandBuilder.npmArguments(
            action: operation.action,
            name: operation.name,
            versionSelector: operation.versionSelector ?? "latest"
        ) else {
            throw PackageActionError.invalidPackageName(operation.name)
        }

        return PackageCommandRunner.runNPM(
            npmExecutable: npmExecutable,
            nodeBinPath: nodeBinPath,
            arguments: arguments,
            timeout: timeout
        )
    }

    private static func executeBrew(_ operation: PackageOperation, snapshot: ScanSnapshot, timeout: TimeInterval) throws -> PackageCommandResult {
        guard PackageValidator.isValidBrewFormula(operation.name) else {
            throw PackageActionError.invalidOperation("非法的 Homebrew formula 名称：\(operation.name)")
        }
        guard snapshot.brewInstalled, let brewPath = snapshot.brewExecutablePath else {
            throw PackageActionError.brewUnavailable
        }
        guard FileManager.default.isExecutableFile(atPath: brewPath) else {
            throw PackageActionError.brewUnavailable
        }

        switch operation.action {
        case .install:
            if snapshot.brewFormulae.contains(where: { $0.name == operation.name }) {
                throw PackageActionError.invalidOperation("\(operation.name) 已通过 Homebrew 安装")
            }
        case .update:
            guard snapshot.brewFormulae.contains(where: { $0.name == operation.name }) else {
                throw PackageActionError.invalidOperation("\(operation.name) 未通过 Homebrew 安装，无法更新")
            }
        case .uninstall:
            guard snapshot.brewFormulae.contains(where: { $0.name == operation.name }) else {
                throw PackageActionError.invalidOperation("\(operation.name) 未通过 Homebrew 安装，无法卸载")
            }
        }

        guard let arguments = PackageCommandBuilder.brewArguments(action: operation.action, formula: operation.name) else {
            throw PackageActionError.invalidOperation("非法的 Homebrew formula 名称：\(operation.name)")
        }
        return PackageCommandRunner.runBrew(brewPath: brewPath, arguments: arguments, timeout: timeout)
    }

    private static func nvmScriptPath(snapshot: ScanSnapshot) -> String? {
        let fm = FileManager.default
        let candidates = [snapshot.nvm.nvmScriptPath, snapshot.nvm.nvmDir + "/nvm.sh"].compactMap { $0 }
        return candidates.first(where: { fm.fileExists(atPath: $0) })
    }

    private static func fallbackNpmPath(snapshot: ScanSnapshot) -> String? {
        if let primary = snapshot.tool(id: "npm")?.primaryInstallation,
           FileManager.default.isExecutableFile(atPath: primary.path) {
            return primary.path
        }
        return ExecutableLocator.find("npm", inPath: snapshot.pathRaw)
    }
}

// MARK: - 在线目录服务

public enum PackageCatalogError: LocalizedError {
    case invalidQuery(String)
    case network(String)
    case http(Int)
    case decoding(String)
    case command(String)

    public var errorDescription: String? { message }

    public var message: String {
        switch self {
        case .invalidQuery(let reason):
            return reason
        case .network(let reason):
            return "网络请求失败：\(reason)"
        case .http(let status):
            return "服务器返回 HTTP \(status)"
        case .decoding(let reason):
            return "数据解析失败：\(reason)"
        case .command(let reason):
            return reason
        }
    }
}

private final class HTTPResultBox: @unchecked Sendable {
    private let lock = NSLock()
    private var result: Result<Data, PackageCatalogError>?

    func set(_ value: Result<Data, PackageCatalogError>) {
        lock.lock()
        result = value
        lock.unlock()
    }

    func get() -> Result<Data, PackageCatalogError>? {
        lock.lock()
        defer { lock.unlock() }
        return result
    }
}

public enum PackageCatalogService {
    public static let nodeIndexURL = "https://nodejs.org/dist/index.json"

    // MARK: 网络基础

    private static func makeSession(timeout: TimeInterval) -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = max(3, timeout)
        config.timeoutIntervalForResource = max(5, timeout + 2)
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "User-Agent": "EnvSight/1.0 (macOS)",
            "Accept": "application/json"
        ]
        return URLSession(configuration: config)
    }

    private static func httpGet(url: URL, session: URLSession, timeout: TimeInterval) -> Result<Data, PackageCatalogError> {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = max(3, timeout)
        let semaphore = DispatchSemaphore(value: 0)
        let box = HTTPResultBox()
        let task = session.dataTask(with: request) { data, response, error in
            defer { semaphore.signal() }
            if let error {
                box.set(.failure(.network(error.localizedDescription)))
                return
            }
            guard let http = response as? HTTPURLResponse else {
                box.set(.failure(.network("响应格式无效")))
                return
            }
            guard (200..<300).contains(http.statusCode) else {
                box.set(.failure(.http(http.statusCode)))
                return
            }
            box.set(.success(data ?? Data()))
        }
        task.resume()
        if semaphore.wait(timeout: .now() + max(3, timeout) + 1.0) == .timedOut {
            task.cancel()
            return .failure(.network("请求超时"))
        }
        return box.get() ?? .failure(.network("未收到响应"))
    }

    private static func cleanHTTPSBase(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty else { return nil }
        var base = trimmed
        while base.hasSuffix("/") { base.removeLast() }
        return base.isEmpty ? nil : base
    }

    private static func sanitizeBases(_ raw: [String]) -> [String] {
        var bases: [String] = []
        var keys = Set<String>()
        for item in raw {
            guard let base = cleanHTTPSBase(item) else { continue }
            let key = RegistryPresets.normalize(base)
            if keys.insert(key).inserted { bases.append(base) }
        }
        if bases.isEmpty {
            bases = ["https://registry.npmjs.org", "https://registry.npmmirror.com"]
        }
        return bases
    }

    /// 先当前 registry，再回退 npm 官方源与 npmmirror，全部去重后返回可用的 https base（无尾斜杠）。
    public static func registryBaseURLs(currentURL: String?, extras: [String] = []) -> [String] {
        var raw: [String] = []
        if let currentURL { raw.append(currentURL) }
        raw.append(contentsOf: extras)
        raw.append(RegistryPresets.officialURL)
        raw.append("https://registry.npmmirror.com/")
        return sanitizeBases(raw)
    }

    // MARK: Node 版本目录

    public static func parseNodeIndex(_ data: Data) -> [NodeRelease] {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        var seen = Set<String>()
        var releases: [NodeRelease] = []
        for row in rows {
            guard let rawVersion = row["version"] as? String,
                  let version = PackageValidator.normalizeNodeVersion(rawVersion),
                  !version.contains("-") else { continue }
            guard seen.insert(version).inserted else { continue }

            var lts: String?
            if let value = row["lts"] as? String {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { lts = trimmed }
            }
            let date = (row["date"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let npm = (row["npm"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            releases.append(NodeRelease(
                version: version,
                date: (date?.isEmpty ?? true) ? nil : date,
                lts: lts,
                npmVersion: (npm?.isEmpty ?? true) ? nil : npm
            ))
        }
        return releases.sorted { VersionComparator.compare($0.version, $1.version) > 0 }
    }

    public static func fetchNodeReleases(timeout: TimeInterval = 15) -> Result<[NodeRelease], PackageCatalogError> {
        guard let url = URL(string: nodeIndexURL) else {
            return .failure(.network("Node 版本列表地址无效"))
        }
        let session = makeSession(timeout: timeout)
        defer { session.finishTasksAndInvalidate() }
        switch httpGet(url: url, session: session, timeout: timeout) {
        case .failure(let error):
            return .failure(error)
        case .success(let data):
            let releases = parseNodeIndex(data)
            if releases.isEmpty {
                return .failure(.decoding("Node 版本列表为空或无法识别"))
            }
            return .success(releases)
        }
    }

    // MARK: npm 目录

    public static func parseNpmSearch(_ data: Data) -> [NpmPackageInfo] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let objects = object["objects"] as? [[String: Any]] else { return [] }
        var results: [NpmPackageInfo] = []
        var seen = Set<String>()
        for item in objects {
            guard let package = item["package"] as? [String: Any],
                  let name = package["name"] as? String,
                  PackageValidator.isValidNpmPackageName(name),
                  let version = (package["version"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !version.isEmpty else { continue }
            guard seen.insert(name).inserted else { continue }

            let links = package["links"] as? [String: Any]
            var homepage = (links?["homepage"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            if homepage?.isEmpty ?? true { homepage = links?["npm"] as? String }
            if homepage?.isEmpty ?? true { homepage = "https://www.npmjs.com/package/\(name)" }

            var weekly: Int?
            if let downloads = item["downloads"] as? [String: Any] {
                if let number = downloads["weekly"] as? NSNumber {
                    weekly = number.intValue
                } else if let value = downloads["weekly"] as? Int {
                    weekly = value
                }
            }
            results.append(NpmPackageInfo(
                name: name,
                version: version,
                summary: cleanedSummary(package["description"] as? String),
                homepage: homepage,
                weeklyDownloads: weekly
            ))
        }
        return results
    }

    public static func parseNpmLatest(_ data: Data, requestedName: String? = nil) -> NpmPackageInfo? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let name = requestedName ?? (object["name"] as? String)
        guard let name, PackageValidator.isValidNpmPackageName(name),
              let version = (object["version"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !version.isEmpty else { return nil }
        let homepage = (object["homepage"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return NpmPackageInfo(
            name: name,
            version: version,
            summary: cleanedSummary(object["description"] as? String),
            homepage: (homepage?.isEmpty ?? true) ? nil : homepage,
            weeklyDownloads: nil
        )
    }

    public static func fetchNpmLatest(
        names: [String],
        registries: [String],
        timeout: TimeInterval = 10
    ) -> Result<[String: NpmPackageInfo], PackageCatalogError> {
        var seen = Set<String>()
        let validNames = names.filter { PackageValidator.isValidNpmPackageName($0) && seen.insert($0).inserted }
        guard !validNames.isEmpty else { return .success([:]) }
        let bases = sanitizeBases(registries)
        let session = makeSession(timeout: timeout)
        defer { session.finishTasksAndInvalidate() }

        let lock = NSLock()
        var results: [String: NpmPackageInfo] = [:]
        var failures: [String: PackageCatalogError] = [:]

        DispatchQueue.concurrentPerform(iterations: validNames.count) { index in
            let name = validNames[index]
            var lastError: PackageCatalogError?
            for base in bases {
                guard let url = URL(string: "\(base)/\(name)/latest") else {
                    lastError = .network("无效的包地址：\(name)")
                    continue
                }
                switch httpGet(url: url, session: session, timeout: min(timeout, 8)) {
                case .success(let data):
                    if let info = parseNpmLatest(data, requestedName: name) {
                        lock.lock()
                        results[name] = info
                        lock.unlock()
                        return
                    } else {
                        lastError = .decoding("无法解析 \(name) 的最新版本")
                    }
                case .failure(let error):
                    lastError = error
                }
            }
            lock.lock()
            failures[name] = lastError ?? .network("无法获取 \(name) 的最新版本")
            lock.unlock()
        }

        if results.isEmpty {
            let firstFailure = failures.values.first ?? .network("无法从 npm registry 获取包信息")
            return .failure(firstFailure)
        }
        return .success(results)
    }

    public static func fetchNpmSearch(
        query: String,
        registries: [String],
        timeout: TimeInterval = 12
    ) -> Result<[NpmPackageInfo], PackageCatalogError> {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard PackageValidator.isValidNpmSearchQuery(trimmed) else {
            return .failure(.invalidQuery("搜索词需为 1–80 个字符，仅支持文字、数字与 @ . _ / + - 等符号"))
        }
        let bases = sanitizeBases(registries)
        let session = makeSession(timeout: timeout)
        defer { session.finishTasksAndInvalidate() }

        var lastError: PackageCatalogError?
        for base in bases {
            guard var components = URLComponents(string: "\(base)/-/v1/search") else { continue }
            components.queryItems = [
                URLQueryItem(name: "text", value: trimmed),
                URLQueryItem(name: "size", value: "25")
            ]
            guard let url = components.url else { continue }
            switch httpGet(url: url, session: session, timeout: timeout) {
            case .success(let data):
                return .success(parseNpmSearch(data))
            case .failure(let error):
                lastError = error
            }
        }
        return .failure(lastError ?? .network("无法连接 npm registry"))
    }

    // MARK: Homebrew 目录

    public static func parseBrewInfo(_ data: Data) -> [BrewFormulaInfo] {
        struct InfoResponse: Decodable {
            let formulae: [Formula]
        }
        struct Formula: Decodable {
            let name: String
            let desc: String?
            let homepage: String?
            let versions: Versions?

            struct Versions: Decodable {
                let stable: String?
            }
        }
        guard let response = try? JSONDecoder().decode(InfoResponse.self, from: data) else { return [] }
        var infos: [BrewFormulaInfo] = []
        var seen = Set<String>()
        for formula in response.formulae {
            guard PackageValidator.isValidBrewFormula(formula.name),
                  let version = formula.versions?.stable?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !version.isEmpty,
                  seen.insert(formula.name).inserted else { continue }
            infos.append(BrewFormulaInfo(
                name: formula.name,
                version: version,
                summary: cleanedSummary(formula.desc),
                homepage: formula.homepage
            ))
        }
        return infos
    }

    /// 批量调用 `brew info --json=v2 --formula` 获取最新版本与描述。
    public static func fetchBrewInfo(
        formulae: [String],
        brewPath: String,
        timeout: TimeInterval = 20
    ) -> Result<[String: BrewFormulaInfo], PackageCatalogError> {
        var seen = Set<String>()
        let valid = formulae.filter { PackageValidator.isValidBrewFormula($0) && seen.insert($0).inserted }
        guard !valid.isEmpty else { return .success([:]) }
        guard FileManager.default.isExecutableFile(atPath: brewPath) else {
            return .failure(.command("未检测到可用的 Homebrew"))
        }
        let result = ProcessRunner.run(
            executable: brewPath,
            arguments: ["info", "--json=v2", "--formula"] + valid,
            environment: PackageCommandRunner.brewProcessEnvironment(brewPath: brewPath),
            timeout: timeout
        )
        if result.timedOut {
            return .failure(.command("brew info 执行超时"))
        }
        guard result.isSuccess else {
            let reason = firstLine(result.stderrText) ?? "退出码 \(result.status)"
            return .failure(.command("brew info 执行失败：\(reason)"))
        }
        let infos = parseBrewInfo(result.stdout)
        guard !infos.isEmpty else {
            return .failure(.decoding("无法解析 brew info 输出"))
        }
        var map: [String: BrewFormulaInfo] = [:]
        for info in infos { map[info.name] = info }
        return .success(map)
    }

    public static func parseBrewSearchOutput(_ output: String) -> [String] {
        var seen = Set<String>()
        var results: [String] = []
        var inOtherSection = false
        for rawLine in output.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if line.hasPrefix("==>") {
                inOtherSection = !line.contains("Formulae")
                continue
            }
            if line.hasPrefix("=>") || inOtherSection { continue }
            guard !line.contains("/"), PackageValidator.isValidBrewFormula(line) else { continue }
            guard seen.insert(line).inserted else { continue }
            results.append(line)
            if results.count >= 30 { break }
        }
        return results
    }

    /// 调用 `brew search --formula <query>`；无匹配结果时返回空数组。
    public static func searchBrewFormulae(
        query: String,
        brewPath: String,
        timeout: TimeInterval = 20
    ) -> Result<[String], PackageCatalogError> {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard PackageValidator.isValidBrewSearchQuery(trimmed) else {
            return .failure(.invalidQuery("搜索词需为 1–64 位字母、数字或 @ . _ + -，且以字母或数字开头"))
        }
        guard FileManager.default.isExecutableFile(atPath: brewPath) else {
            return .failure(.command("未检测到可用的 Homebrew"))
        }
        let result = ProcessRunner.run(
            executable: brewPath,
            arguments: ["search", "--formula", trimmed],
            environment: PackageCommandRunner.brewProcessEnvironment(brewPath: brewPath),
            timeout: timeout
        )
        if result.timedOut {
            return .failure(.command("brew search 执行超时"))
        }
        if !result.isSuccess {
            let combined = result.combinedOutput
            if combined.contains("No formulae or casks found") {
                return .success([])
            }
            let reason = firstLine(result.stderrText) ?? "退出码 \(result.status)"
            return .failure(.command("brew search 执行失败：\(reason)"))
        }
        return .success(parseBrewSearchOutput(result.stdoutText))
    }

    // MARK: 小工具

    private static func cleanedSummary(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let collapsed = raw.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        let trimmed = collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.count > 180 ? String(trimmed.prefix(177)) + "..." : trimmed
    }

    private static func firstLine(_ text: String) -> String? {
        let line = text.split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first(where: { !$0.isEmpty })
        return line
    }
}
