import Foundation

enum NVMSpecial {
    case node
    case nvm
    case npm
    case corepack
}

struct CatalogEntry {
    let id: String
    let name: String
    let command: String
    let commands: [String]
    let category: ToolCategory
    let summary: String
    let homepage: String?
    let installCommand: String?
    let brewExact: [String]
    let brewPrefixes: [String]
    let npmPackages: [String]
    let nvmSpecial: NVMSpecial?
    let pathCandidates: [String]
    let versionArgs: [String]?
    let featuredMissing: Bool

    init(
        id: String,
        name: String,
        command: String,
        commands: [String]? = nil,
        category: ToolCategory,
        summary: String,
        homepage: String? = nil,
        installCommand: String? = nil,
        brewExact: [String] = [],
        brewPrefixes: [String] = [],
        npmPackages: [String] = [],
        nvmSpecial: NVMSpecial? = nil,
        pathCandidates: [String] = [],
        versionArgs: [String]? = nil,
        featuredMissing: Bool = false
    ) {
        self.id = id
        self.name = name
        self.command = command
        var all = commands ?? [command]
        if !all.contains(command) { all.insert(command, at: 0) }
        self.commands = all
        self.category = category
        self.summary = summary
        self.homepage = homepage
        self.installCommand = installCommand
        self.brewExact = brewExact
        self.brewPrefixes = brewPrefixes
        self.npmPackages = npmPackages
        self.nvmSpecial = nvmSpecial
        self.pathCandidates = pathCandidates
        self.versionArgs = versionArgs
        self.featuredMissing = featuredMissing
    }
}

enum ToolCatalog {
    static let entries: [CatalogEntry] = buildEntries()

    static let byID: [String: CatalogEntry] = {
        Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
    }()

    static let byCommand: [String: String] = {
        var map: [String: String] = [:]
        for entry in entries {
            for command in entry.commands {
                map[command] = entry.id
            }
        }
        return map
    }()

    static let byNPMPackage: [String: String] = {
        var map: [String: String] = [:]
        for entry in entries {
            for package in entry.npmPackages {
                map[package] = entry.id
            }
        }
        return map
    }()

    static let allCommands: Set<String> = Set(byCommand.keys)

    static func brewCatalogID(forFormula formula: String) -> String? {
        for entry in entries where entry.brewExact.contains(formula) {
            return entry.id
        }
        // 前缀最长优先，避免短前缀误匹配
        let prefixCandidates = entries.flatMap { entry in
            entry.brewPrefixes.map { (prefix: $0, id: entry.id) }
        }.sorted { $0.prefix.count > $1.prefix.count }
        for candidate in prefixCandidates where formula.hasPrefix(candidate.prefix) {
            return candidate.id
        }
        return nil
    }

    static func catalogCommandSet(forToolID toolID: String) -> [String] {
        byID[toolID]?.commands ?? []
    }

    static func count(of category: ToolCategory) -> Int {
        entries.filter { $0.category == category }.count
    }

    private static func buildEntries() -> [CatalogEntry] {
        var list: [CatalogEntry] = []

        // MARK: 运行时
        list.append(CatalogEntry(
            id: "node", name: "Node.js", command: "node", category: .runtime,
            summary: "JavaScript 运行时。通过 nvm 或 fnm 可以同时安装多个版本，并在版本页切换默认版本。",
            homepage: "https://nodejs.org", installCommand: "nvm install --lts",
            brewExact: ["node"], brewPrefixes: ["node@"], nvmSpecial: .node
        ))
        list.append(CatalogEntry(
            id: "bun", name: "Bun", command: "bun", category: .runtime,
            summary: "集 JavaScript 运行时、包管理器与测试运行器于一体的工具链。",
            homepage: "https://bun.sh", installCommand: "brew install bun",
            brewExact: ["bun"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "deno", name: "Deno", command: "deno", category: .runtime,
            summary: "默认安全、内置 TypeScript 支持的 JavaScript 运行时。",
            homepage: "https://deno.com", installCommand: "brew install deno",
            brewExact: ["deno"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "python", name: "Python", command: "python3", commands: ["python3", "python"], category: .runtime,
            summary: "Python 解释器。macOS 自带的 /usr/bin/python3 不计入第三方环境。",
            homepage: "https://www.python.org", installCommand: "brew install python",
            brewExact: ["python"], brewPrefixes: ["python@"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "go", name: "Go", command: "go", category: .runtime,
            summary: "Go 语言工具链，包含编译器与模块管理命令。",
            homepage: "https://go.dev", installCommand: "brew install go",
            brewExact: ["go"], versionArgs: ["version"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "rust", name: "Rust", command: "rustc", commands: ["rustc", "cargo"], category: .runtime,
            summary: "Rust 编译器与 Cargo 包管理器。",
            homepage: "https://www.rust-lang.org", installCommand: "brew install rust",
            brewExact: ["rust"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "java", name: "OpenJDK", command: "java", commands: ["java", "javac"], category: .runtime,
            summary: "Java 运行时与编译器。macOS 的 /usr/bin/java 只是占位命令，不计入已安装。",
            homepage: "https://openjdk.org", installCommand: "brew install openjdk",
            brewExact: ["openjdk"], brewPrefixes: ["openjdk@"], versionArgs: ["-version"]
        ))
        list.append(CatalogEntry(
            id: "php", name: "PHP", command: "php", category: .runtime,
            summary: "PHP 脚本语言解释器。",
            homepage: "https://www.php.net", installCommand: "brew install php",
            brewExact: ["php"], brewPrefixes: ["php@"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "ruby", name: "Ruby", command: "ruby", category: .runtime,
            summary: "Ruby 解释器。macOS 自带的 /usr/bin/ruby 不计入第三方环境。",
            homepage: "https://www.ruby-lang.org", installCommand: "brew install ruby",
            brewExact: ["ruby"], versionArgs: ["--version"]
        ))

        // MARK: 版本与源管理
        list.append(CatalogEntry(
            id: "nvm", name: "nvm", command: "nvm", category: .versionManager,
            summary: "Node 版本管理器。它以 shell 函数加载，不是普通可执行文件，所以常规 which 检查看不到它。",
            homepage: "https://github.com/nvm-sh/nvm", installCommand: "brew install nvm",
            brewExact: ["nvm"], nvmSpecial: .nvm
        ))
        list.append(CatalogEntry(
            id: "nrm", name: "nrm", command: "nrm", category: .versionManager,
            summary: "npm 源管理器。EnvSight 内置 registry 切换与备份，不依赖 nrm 也能管理镜像源。",
            homepage: "https://github.com/Pana/nrm", installCommand: "npm install -g nrm",
            npmPackages: ["nrm"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "fnm", name: "fnm", command: "fnm", category: .versionManager,
            summary: "用 Rust 编写的快速 Node 版本管理器，可作为 nvm 的替代品；EnvSight 支持检测、切换默认版本与安装/卸载 Node。",
            homepage: "https://github.com/Schniz/fnm", installCommand: "brew install fnm",
            brewExact: ["fnm"], versionArgs: ["--version"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "volta", name: "Volta", command: "volta", category: .versionManager,
            summary: "管理 Node、npm 与全局 CLI 工具版本的工具链管理器。",
            homepage: "https://volta.sh", installCommand: "brew install volta",
            brewExact: ["volta"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "pyenv", name: "pyenv", command: "pyenv", category: .versionManager,
            summary: "Python 多版本管理器。",
            homepage: "https://github.com/pyenv/pyenv", installCommand: "brew install pyenv",
            brewExact: ["pyenv"], versionArgs: ["--version"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "rbenv", name: "rbenv", command: "rbenv", category: .versionManager,
            summary: "Ruby 多版本管理器。",
            homepage: "https://github.com/rbenv/rbenv", installCommand: "brew install rbenv",
            brewExact: ["rbenv"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "jenv", name: "jenv", command: "jenv", category: .versionManager,
            summary: "Java 多版本管理器。",
            homepage: "https://www.jenv.be", installCommand: "brew install jenv",
            brewExact: ["jenv"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "mise", name: "mise", command: "mise", category: .versionManager,
            summary: "统一管理多语言运行时与项目环境变量的工具。",
            homepage: "https://mise.jdx.dev", installCommand: "brew install mise",
            brewExact: ["mise"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "asdf", name: "asdf", command: "asdf", category: .versionManager,
            summary: "可扩展的多语言版本管理器。",
            homepage: "https://asdf-vm.com", installCommand: "brew install asdf",
            brewExact: ["asdf"], versionArgs: ["--version"]
        ))

        // MARK: 包管理
        list.append(CatalogEntry(
            id: "npm", name: "npm", command: "npm", commands: ["npm", "npx"], category: .packageManager,
            summary: "Node.js 包管理器。nvm / fnm 下每个 Node 版本都有独立的 npm 与全局包目录。",
            homepage: "https://www.npmjs.com", installCommand: "随 Node.js 安装",
            npmPackages: ["npm"], nvmSpecial: .npm
        ))
        list.append(CatalogEntry(
            id: "corepack", name: "Corepack", command: "corepack", category: .packageManager,
            summary: "Node.js 官方的包管理器版本管理工具，随 Node 分发。",
            homepage: "https://nodejs.org/api/corepack.html", installCommand: "随 Node.js 安装",
            npmPackages: ["corepack"], nvmSpecial: .corepack
        ))
        list.append(CatalogEntry(
            id: "pnpm", name: "pnpm", command: "pnpm", commands: ["pnpm", "pnpx", "pn"], category: .packageManager,
            summary: "高效、节省磁盘空间的 Node.js 包管理器，通常随 Node 版本全局安装。",
            homepage: "https://pnpm.io", installCommand: "npm install -g pnpm",
            npmPackages: ["pnpm"]
        ))
        list.append(CatalogEntry(
            id: "yarn", name: "Yarn", command: "yarn", commands: ["yarn", "yarnpkg"], category: .packageManager,
            summary: "Node.js 包管理器，可通过 npm 全局或 Homebrew 安装。",
            homepage: "https://yarnpkg.com", installCommand: "npm install -g yarn",
            brewExact: ["yarn"], npmPackages: ["yarn"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "homebrew", name: "Homebrew", command: "brew", category: .packageManager,
            summary: "macOS 包管理器，也是 EnvSight 识别 Homebrew 软件与后台服务的来源。",
            homepage: "https://brew.sh",
            installCommand: "/bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"",
            pathCandidates: ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"],
            versionArgs: ["--version"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "uv", name: "uv", command: "uv", commands: ["uv", "uvx"], category: .packageManager,
            summary: "用 Rust 编写的极速 Python 包与项目管理器。",
            homepage: "https://docs.astral.sh/uv", installCommand: "brew install uv",
            brewExact: ["uv"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "pipx", name: "pipx", command: "pipx", category: .packageManager,
            summary: "在隔离虚拟环境中安装和运行 Python 命令行工具。",
            homepage: "https://pipx.pypa.io", installCommand: "brew install pipx",
            brewExact: ["pipx"], versionArgs: ["--version"]
        ))

        // MARK: Web 服务
        list.append(CatalogEntry(
            id: "nginx", name: "Nginx", command: "nginx", category: .service,
            summary: "高性能 HTTP 服务器与反向代理，可由 Homebrew services 管理为后台服务。",
            homepage: "https://nginx.org", installCommand: "brew install nginx",
            brewExact: ["nginx"], brewPrefixes: ["nginx@"]
        ))
        list.append(CatalogEntry(
            id: "caddy", name: "Caddy", command: "caddy", category: .service,
            summary: "默认自动配置 HTTPS 的现代 Web 服务器与反向代理。",
            homepage: "https://caddyserver.com", installCommand: "brew install caddy",
            brewExact: ["caddy"], versionArgs: ["version"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "apache", name: "Apache httpd", command: "httpd", commands: ["httpd", "apachectl"], category: .service,
            summary: "Apache HTTP Server，常以 Homebrew 后台服务方式运行。",
            homepage: "https://httpd.apache.org", installCommand: "brew install httpd",
            brewExact: ["httpd"], versionArgs: ["-v"]
        ))
        list.append(CatalogEntry(
            id: "tomcat", name: "Apache Tomcat", command: "catalina", category: .service,
            summary: "Java Servlet 与 JSP 容器，Homebrew 以 tomcat@版本 的形式提供。",
            homepage: "https://tomcat.apache.org", installCommand: "brew install tomcat@8",
            brewExact: ["tomcat"], brewPrefixes: ["tomcat@"]
        ))

        // MARK: 数据库与缓存
        list.append(CatalogEntry(
            id: "mysql", name: "MySQL", command: "mysql", commands: ["mysql", "mysqld", "mysqladmin"], category: .database,
            summary: "关系型数据库。通过 Homebrew 安装后，可由 EnvSight 管理其后台服务。",
            homepage: "https://dev.mysql.com", installCommand: "brew install mysql",
            brewExact: ["mysql"], brewPrefixes: ["mysql@"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "mariadb", name: "MariaDB", command: "mariadb", commands: ["mariadb", "mariadbd"], category: .database,
            summary: "MySQL 的开源分支，兼容多数 MySQL 用法。",
            homepage: "https://mariadb.org", installCommand: "brew install mariadb",
            brewExact: ["mariadb"], brewPrefixes: ["mariadb@"]
        ))
        list.append(CatalogEntry(
            id: "postgresql", name: "PostgreSQL", command: "psql", commands: ["psql", "postgres", "pg_ctl"], category: .database,
            summary: "功能完整的关系型数据库，Homebrew 通常以带版本号的 formula 提供。",
            homepage: "https://www.postgresql.org", installCommand: "brew install postgresql@17",
            brewExact: ["postgresql"], brewPrefixes: ["postgresql@"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "mongodb", name: "MongoDB", command: "mongod", commands: ["mongod", "mongosh"], category: .database,
            summary: "文档型 NoSQL 数据库，需要先添加 mongodb/brew tap 再安装。",
            homepage: "https://www.mongodb.com", installCommand: "brew tap mongodb/brew && brew install mongodb-community",
            brewExact: ["mongodb-community"], brewPrefixes: ["mongodb-community@"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "redis", name: "Redis", command: "redis-server", commands: ["redis-server", "redis-cli"], category: .database,
            summary: "内存键值数据库，常用于缓存、队列与会话存储。",
            homepage: "https://redis.io", installCommand: "brew install redis",
            brewExact: ["redis"], brewPrefixes: ["redis@"]
        ))

        // MARK: 大模型命令
        list.append(CatalogEntry(
            id: "claude", name: "Claude Code", command: "claude", category: .ai,
            summary: "Anthropic 的终端编码代理。通过 npm 全局安装时，每个 Node 版本可能各自持有一份。",
            homepage: "https://www.claude.com/product/claude-code", installCommand: "npm install -g @anthropic-ai/claude-code",
            npmPackages: ["@anthropic-ai/claude-code"]
        ))
        list.append(CatalogEntry(
            id: "codex", name: "Codex CLI", command: "codex", category: .ai,
            summary: "OpenAI 的本地终端编码代理。",
            homepage: "https://github.com/openai/codex", installCommand: "npm install -g @openai/codex",
            npmPackages: ["@openai/codex"]
        ))
        list.append(CatalogEntry(
            id: "dsh", name: "DeepSeek Harness", command: "dsh", category: .ai,
            summary: "DeepSeek Harness 命令行入口，用于 profile、插件与配置管理。",
            installCommand: "npm install -g @deepseek-ai/dsh",
            npmPackages: ["@deepseek-ai/dsh"]
        ))
        list.append(CatalogEntry(
            id: "codebuddy", name: "CodeBuddy Code", command: "codebuddy",
            commands: ["codebuddy", "cbc", "codebuddy-code", "codebuddy-acp-server", "codebuddy-lowmem", "cbc-prewarm"],
            category: .ai,
            summary: "腾讯云 CodeBuddy 终端编码助手，安装包会注册多个命令别名。",
            installCommand: "npm install -g @tencent-ai/codebuddy-code",
            npmPackages: ["@tencent-ai/codebuddy-code"]
        ))
        list.append(CatalogEntry(
            id: "gemini", name: "Gemini CLI", command: "gemini", category: .ai,
            summary: "Google Gemini 的命令行助手。",
            homepage: "https://github.com/google-gemini/gemini-cli", installCommand: "npm install -g @google/gemini-cli",
            npmPackages: ["@google/gemini-cli"]
        ))
        list.append(CatalogEntry(
            id: "ollama", name: "Ollama", command: "ollama", category: .ai,
            summary: "在本地下载、运行和管理开源大模型的工具，可注册为 Homebrew 后台服务。",
            homepage: "https://ollama.com", installCommand: "brew install ollama",
            brewExact: ["ollama"], versionArgs: ["--version"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "llm", name: "LLM", command: "llm", category: .ai,
            summary: "Simon Willison 的命令行 LLM 工具，可调用多个模型并保存对话记录。",
            homepage: "https://llm.datasette.io", installCommand: "pipx install llm"
        ))
        list.append(CatalogEntry(
            id: "aider", name: "Aider", command: "aider", category: .ai,
            summary: "在终端中与大模型结对编程的工具。",
            homepage: "https://aider.chat", installCommand: "pipx install aider-chat"
        ))
        list.append(CatalogEntry(
            id: "opencode", name: "OpenCode", command: "opencode", category: .ai,
            summary: "开源的终端编码代理。",
            homepage: "https://opencode.ai", installCommand: "npm install -g opencode-ai",
            npmPackages: ["opencode-ai"]
        ))

        // MARK: 开发工具
        list.append(CatalogEntry(
            id: "git", name: "Git", command: "git", category: .devTool,
            summary: "分布式版本控制工具。只有非系统路径的 Git（例如 Homebrew 安装）会计入隐藏环境。",
            homepage: "https://git-scm.com", installCommand: "brew install git",
            brewExact: ["git"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "gh", name: "GitHub CLI", command: "gh", category: .devTool,
            summary: "GitHub 官方命令行工具，可管理仓库、Issue 与 Pull Request。",
            homepage: "https://cli.github.com", installCommand: "brew install gh",
            brewExact: ["gh"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "ripgrep", name: "ripgrep", command: "rg", category: .devTool,
            summary: "高速递归文本搜索工具，自动尊重 .gitignore。",
            homepage: "https://github.com/BurntSushi/ripgrep", installCommand: "brew install ripgrep",
            brewExact: ["ripgrep"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "fd", name: "fd", command: "fd", category: .devTool,
            summary: "简单快速的 find 替代品。",
            homepage: "https://github.com/sharkdp/fd", installCommand: "brew install fd",
            brewExact: ["fd"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "jq", name: "jq", command: "jq", category: .devTool,
            summary: "命令行 JSON 处理器。",
            homepage: "https://jqlang.org", installCommand: "brew install jq",
            brewExact: ["jq"], versionArgs: ["--version"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "ffmpeg", name: "FFmpeg", command: "ffmpeg", category: .devTool,
            summary: "音视频解码、转码与流处理工具集。",
            homepage: "https://ffmpeg.org", installCommand: "brew install ffmpeg",
            brewExact: ["ffmpeg"], versionArgs: ["-version"]
        ))
        list.append(CatalogEntry(
            id: "tmux", name: "tmux", command: "tmux", category: .devTool,
            summary: "终端复用器，可在会话间保持程序运行。",
            homepage: "https://github.com/tmux/tmux", installCommand: "brew install tmux",
            brewExact: ["tmux"], versionArgs: ["-V"]
        ))
        list.append(CatalogEntry(
            id: "fzf", name: "fzf", command: "fzf", category: .devTool,
            summary: "交互式命令行模糊查找工具。",
            homepage: "https://github.com/junegunn/fzf", installCommand: "brew install fzf",
            brewExact: ["fzf"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "bat", name: "bat", command: "bat", category: .devTool,
            summary: "带语法高亮与 Git 集成的 cat 替代品。",
            homepage: "https://github.com/sharkdp/bat", installCommand: "brew install bat",
            brewExact: ["bat"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "htop", name: "htop", command: "htop", category: .devTool,
            summary: "交互式系统进程查看器。",
            homepage: "https://htop.dev", installCommand: "brew install htop",
            brewExact: ["htop"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "tree", name: "tree", command: "tree", category: .devTool,
            summary: "以树状结构列出目录内容。",
            installCommand: "brew install tree",
            brewExact: ["tree"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "wget", name: "Wget", command: "wget", category: .devTool,
            summary: "命令行网络下载工具。",
            homepage: "https://www.gnu.org/software/wget", installCommand: "brew install wget",
            brewExact: ["wget"], versionArgs: ["--version"]
        ))
        list.append(CatalogEntry(
            id: "mkcert", name: "mkcert", command: "mkcert", category: .devTool,
            summary: "生成本地受信任 TLS 证书的小工具。",
            homepage: "https://github.com/FiloSottile/mkcert", installCommand: "brew install mkcert",
            brewExact: ["mkcert"]
        ))
        list.append(CatalogEntry(
            id: "docker", name: "Docker CLI", command: "docker", category: .devTool,
            summary: "容器命令行工具；还需要 Docker Desktop、OrbStack 或 Colima 提供守护进程。",
            homepage: "https://www.docker.com", installCommand: "brew install docker",
            brewExact: ["docker"], featuredMissing: true
        ))
        list.append(CatalogEntry(
            id: "kubectl", name: "kubectl", command: "kubectl", category: .devTool,
            summary: "Kubernetes 命令行工具。",
            homepage: "https://kubernetes.io/docs/reference/kubectl", installCommand: "brew install kubernetes-cli",
            brewExact: ["kubernetes-cli"], versionArgs: ["version", "--client"]
        ))
        list.append(CatalogEntry(
            id: "helm", name: "Helm", command: "helm", category: .devTool,
            summary: "Kubernetes 包管理器。",
            homepage: "https://helm.sh", installCommand: "brew install helm",
            brewExact: ["helm"], versionArgs: ["version"]
        ))
        list.append(CatalogEntry(
            id: "terraform", name: "Terraform", command: "terraform", category: .devTool,
            summary: "基础设施即代码工具。",
            homepage: "https://developer.hashicorp.com/terraform", installCommand: "brew install terraform",
            brewExact: ["terraform"], versionArgs: ["version"]
        ))
        list.append(CatalogEntry(
            id: "nestjs", name: "NestJS CLI", command: "nest", category: .devTool,
            summary: "NestJS 项目脚手架与命令行工具。",
            homepage: "https://nestjs.com", installCommand: "npm install -g @nestjs/cli",
            npmPackages: ["@nestjs/cli"]
        ))

        return list
    }
}
