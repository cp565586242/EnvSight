# EnvSight · Mac 隐藏环境管理

> 发现并管理 macOS 上那些“看不见”的命令、运行时与后台软件：nvm / fnm、Node 多版本、npm registry 切换（等效 nrm）、nginx、MySQL/Redis、Claude Code / Codex CLI / DeepSeek Harness / CodeBuddy Code 等大模型命令，以及散落在自定义 PATH 里的隐藏命令。内置在线安装中心，可在应用内安装、更新、卸载 nvm / fnm Node 版本、npm 全局包与 Homebrew 软件。

EnvSight 是一个原生 macOS 桌面应用（SwiftUI + AppKit，无第三方依赖），扫描本机环境并给出可解释的诊断；所有写操作都必须经过中文确认，配置修改会先备份并可回滚，安装类操作全程写入操作日志。

![EnvSight 环境总览](docs/screenshots/overview-light.jpg)

## 功能特性

- **一键扫描隐藏环境**：读取登录 shell 的真实 PATH（`zsh -lic` / `bash -lic`），结合 Homebrew、nvm / fnm、Node 全局包、`~/.npmrc` 与 LaunchAgents，发现常规 `which` 看不到的软件与命令。
- **环境总览**：一屏看清发现数量、分类分布、后台服务、Node 生效/默认版本、npm registry、需要留意的问题与固定工具。
- **工具库**：内置约 60 条常用工具目录（运行时、版本管理、包管理、大模型命令、Web 服务、数据库与缓存、开发工具），并动态收纳 Homebrew 依赖组件、npm 全局包与自定义 PATH 命令；支持分类、搜索、收藏、多安装实例、版本与 PATH 生效状态、可更新提示。
- **版本与源**：
  - nvm / fnm 多 Node 版本列表（自动识别当前生效的管理器）、当前 PATH / 默认版本标记、每个版本下的全局 npm 包（可跳转工具详情，如 Claude Code、Codex CLI、dsh、CodeBuddy Code）。
  - 将任意已安装版本设为管理器默认版本：nvm 写 `~/.nvm/alias/default`，fnm 写 `~/.local/share/fnm/aliases/default`（支持从登录 shell 或进程环境读取 `FNM_DIR`），均先备份、回读校验、失败恢复；fnm 备份放在 `<fnmDir>/.envsight/default.envsight.bak`，不会被 fnm 当作真实别名或在卸载版本时清理。注意：修改 fnm 默认版本后，仍停留在 default 别名的已打开 fnm 终端可能立即跟随，已用 `fnm use` 固定版本的终端不受影响。
  - npm registry 管理：当前源展示 + 4 个预设源（npm 官方、npmmirror、腾讯云、华为云）一键切换；只替换 `~/.npmrc` 中的 `registry=` 行，不读取、不展示、不改动认证 Token 等其他配置。
- **环境体检**：PATH 重复与失效路径、登录 shell 回退、nvm / fnm 默认版本异常、npm 镜像/自定义源、环境变量覆盖、服务异常、缺失常用工具，以及完整 PATH 排查表（序号、类型、状态、可执行命令数、复制路径）。
- **后台服务**：展示 Homebrew services 管理的 nginx / redis / tomcat / mysql 等服务状态（PID、用户、命令、plist、日志），支持启动、停止、重启；每次操作先弹出中文确认说明，不调用 `sudo`。
- **Nginx 项目**：检测到本机有 Nginx 时，在工具详情页解析 `nginx.conf`（及 `include` 的子配置）中的每个 `server` 项目：展示端口、server_name、访问地址与 location（静态目录 root / alias、反向代理 proxy_pass），可展开查看原始配置；支持新增、编辑、删除项目，并可一键在默认浏览器打开对应地址（按实际 listen 协议、端口与绑定地址生成；仅监听 Unix socket 或 QUIC 时禁用打开）。写操作沿用中文确认浮层：先备份原文件为 `.envsight.bak`，主配置写入前用同目录临时副本执行 `nginx -t` 校验，通过后写入并自动重载正在运行的 Nginx；修改 include 子配置时写入后立即校验并在失败时自动恢复、复检。
- **安装中心**：
  - **Node 版本**：读取 nodejs.org 在线版本列表（所有稳定版本，按“主流版本 / LTS 长期支持 / 全部系列”筛选，每个主版本只显示最新稳定补丁）；管理当前管理器（nvm 或 fnm）已安装版本（设为默认、卸载非默认且非当前生效版本）；在线安装指定版本。同时展示对应管理器（nvm / fnm）自身版本与 Homebrew 可更新状态。
  - **npm 全局包**：选择目标 Node 版本（默认自动跟随当前 PATH 生效版本）查看该版本的全局包；对照 npm registry 最新版本执行更新、卸载（禁止卸载 `npm` 本体）；内置 30 条推荐目录（含 nrm、pnpm、yarn、主流构建工具与 Claude Code / Codex / DeepSeek / CodeBuddy / Gemini 等大模型命令），支持在线搜索并安装。
  - **Homebrew 软件**：列出已安装 formula（区分手动安装/依赖组件、可更新项优先），支持更新与卸载；内置 30 条常用 core formula 推荐目录（nvm、node、nginx、mysql、redis、postgresql@17 等），支持 `brew search --formula` 在线搜索并安装。
  - 所有安装、更新、卸载均在中文确认浮层中说明命令、目标位置与影响范围，确认后以参数数组直接调用 `nvm.sh`、`fnm` 可执行文件、目标 Node 的 `npm` 或 `brew`，不调用 `sudo`；结果写入操作日志并在成功后自动重新扫描。
- **安全边界**：
  - 所有外部命令使用 `Process` + 参数数组，不经过 shell 字符串拼接；安装中心只通过固定入口调用 `nvm.sh`、`fnm`、目标 Node 的 `npm` 与 `brew`。
  - 不经过确认不会安装、更新或卸载任何软件；卸载当前生效/默认 Node 版本、卸载 `npm` 本体、重复安装等操作在界面与执行器双重拦截。
  - 配置修改（nvm / fnm 默认版本、registry）前备份原文件，写后回读校验，失败自动恢复；备份文件不会被清理。
  - 操作日志写入 `~/Library/Logs/EnvSight/actions.log`（超过 2MB 轮转），绝不记录 `~/.npmrc` 内容或凭证；安装/更新/卸载输出同样记录到该日志。
- **原生体验**：隐藏标题栏 + 全尺寸内容、深色森林侧边栏、暖白/近黑自适应主题（跟随系统）、`⌘1–⌘6` 切换页面、`⌘R` 重新扫描、中文界面与空/加载/错误状态。

## 界面截图

截图来自开发机真实扫描结果（含本机路径，公开分发前请自行脱敏或替换）。点击图片可查看大图。

| 工具库（节点、运行时与安装实例） | 版本与源（nvm / fnm 全局包） |
| --- | --- |
| ![工具库](docs/screenshots/tools.jpg) | ![版本与源](docs/screenshots/versions.jpg) |

| npm registry 切换 | 环境体检 |
| --- | --- |
| ![registry](docs/screenshots/registry.jpg) | ![环境体检](docs/screenshots/health.jpg) |

| PATH 排查与扫描信息 | 后台服务 |
| --- | --- |
| ![PATH 排查](docs/screenshots/health-path.jpg) | ![后台服务](docs/screenshots/services.jpg) |

| 工具详情（Nginx 与 Homebrew 服务） | 写操作中文确认 |
| --- | --- |
| ![Nginx 详情](docs/screenshots/tool-nginx.jpg) | ![确认浮层](docs/screenshots/confirm.jpg) |

| 安装中心 · Node 版本 | 安装中心 · npm 全局包 |
| --- | --- |
| ![安装中心 Node 版本](docs/screenshots/packages-node.jpg) | ![安装中心 npm 全局包](docs/screenshots/packages-npm.jpg) |

| 安装中心 · Homebrew 软件 |
| --- |
| ![安装中心 Homebrew 软件](docs/screenshots/packages-brew.jpg) |

| 深色主题总览 |
| --- |
| ![深色总览](docs/screenshots/overview-dark.jpg) |

## 安装与运行

### 环境要求

- macOS 13.0 或更高版本（开发与验证环境：macOS 26.0.1 arm64）
- Xcode Command Line Tools（提供 Swift 工具链与 `codesign`、`sips`、`iconutil` 等；**不需要完整 Xcode**）
- Swift 5.9+（`Package.swift` 使用 swift-tools-version 5.9）
- 无第三方依赖，不需要网络下载包

### 本地构建并启动

```bash
./build.sh      # 构建 release 并组装 build/EnvSight.app（ad-hoc 签名）
./run.sh        # 构建 + 结束旧实例 + 启动 build/EnvSight.app
./install.sh    # 构建并安装到 /Applications/EnvSight.app（会校验 Bundle ID 防误覆盖）
```

首次用 `open` 打开本地构建的应用若被 Gatekeeper 拦截，可在“系统设置 > 隐私与安全性”允许打开，或直接执行 `./run.sh` 使用本地构建产物。应用当前为 ad-hoc 本地签名，未做 Apple 公证（notarization），因此不建议把构建产物直接分发给其他机器。

### 只读命令行扫描（CLI）

仓库同时提供一个只读扫描 CLI，方便在终端或脚本中排查环境：

```bash
swift run envsight-scan                      # 输出中文摘要
swift run envsight-scan --quiet              # 只输出摘要（进度不写 stderr）
swift run envsight-scan --json --quiet       # 输出完整扫描快照 JSON
```

说明：CLI 只做读取与输出，不提供任何写操作；所有变更类功能仅在 GUI 中通过确认浮层执行。

## 使用方法

- **导航**：侧边栏点击页面，或按 `⌘1` 环境总览、`⌘2` 工具库、`⌘3` 版本与源、`⌘4` 安装中心、`⌘5` 环境体检、`⌘6` 后台服务。`⌘R` 重新扫描。
- **工具库**：左侧搜索支持名称、命令、路径、来源与版本多词匹配；点击工具查看详情。详情页可复制命令、在 Finder 中显示、打开主页、切换收藏星标；右上角星标也会出现在总览的“固定工具”。
- **安装实例**：一个工具可能同时来自 nvm / fnm、Homebrew、npm 全局或自定义目录；详情页按 PATH 生效顺序列出所有实例、版本、来源和路径。
- **安装中心**：页头“刷新在线目录”拉取最新的 Node 版本、npm 最新版本与 Homebrew formula 版本；三个标签页分别管理 Node 版本、npm 全局包与 Homebrew 软件。点击“安装 / 更新 / 卸载”后阅读中文确认说明并确认，执行期间按钮显示 loading，成功后自动重新扫描。
- **设为默认 Node 版本**：可在“版本与源”或“安装中心 · Node 版本”中点击“设为默认”，阅读确认说明后确认；之后新开的终端会使用新默认版本。nvm 只影响之后新开的终端；fnm 中仍停留在 default 别名的已打开终端可能立即跟随，已用 `fnm use` 固定版本的终端不受影响。
- **切换 npm registry**：点击非当前源卡片上的“切换”，确认后仅替换 `~/.npmrc` 的 `registry=` 行；新执行的 npm 命令立即生效。
- **启动 / 停止 / 重启服务**：在“后台服务”或工具详情中操作，确认后执行 `brew services <start|stop|restart> <formula>`；不会调用 `sudo`。
- **管理 Nginx 项目**：在工具库打开 Nginx 详情页，可在“Nginx 项目”卡片区域查看配置中的所有 server 项目；点击“新增项目”填写端口、server_name 与 location（静态目录或反向代理）生成标准 `server { ... }` 块；“编辑”直接修改该 server 块的完整文本；“删除”需二次确认；“在浏览器打开”会打开对应本地地址（如 `http://localhost:81/`），“查看配置”可展开原始文本。保存前先弹出中文确认，确认后依次备份、`nginx -t` 校验、写入并重载。
- **复制安装命令**：缺失工具列表只展示安装建议，点击“复制安装命令”复制到剪贴板，由你在终端中自行确认执行；也可在安装中心搜索并安装对应 npm 包或 Homebrew 软件。

## 工作原理

EnvSight 的扫描分为几层，互为补充：

1. **登录 shell PATH**：通过 `/bin/zsh -lic`（或 bash）执行常量命令，用标记提取真实 PATH；解析失败时回退进程环境并给出体检提示。随后按 `:` 拆分、去重计数、检查存在性与是否系统目录。
2. **Homebrew**：调用 `brew --version`、`brew info --json=v2 --installed`、`brew services info --all --json`（旧版本回退 `brew services list --json`），解析 Cellar 真实路径得到 formula 与版本，并扫描 `bin/sbin` 符号链接归属。
3. **nvm / fnm 与 Node**：扫描 `~/.nvm/versions/node/v*`、`~/.nvm/alias/*` 与 fnm 数据目录（默认 `~/.local/share/fnm`，优先使用登录 shell 中导出的 `FNM_DIR`，其次进程环境，并探测常见目录）下的 `node-versions/v*/installation`、`aliases/default` 及 `lib/node_modules/*/package.json` 全局包；解析默认别名（nvm 支持 `26.15.1`、`lts/*` 等链式别名，fnm 解析 `aliases/default` 符号链接），读取每个版本全局包与 bin 命令；结合 PATH 判断当前生效版本，并据此选择当前管理器后端。
4. **npm registry**：只读取 `~/.npmrc` 中 `registry=` 行（跳过注释与其他行），匹配内置预设或标记自定义源；只检测 nrm 是否安装及版本，不使用 nrm 自有配置文件。
5. **工具目录与隐藏命令**：内置约 60 条工具定义（含命令别名、Homebrew formula、npm 包名、候选路径），与 PATH 命令、brew 公式、nvm / fnm / Node 包、其他自定义目录可执行命令交叉匹配；未收录的 Homebrew 公式、npm 包与自定义 PATH 命令会动态归入“其他命令”或对应分类。
6. **健康检查**：汇总上述结果，生成按严重程度排序的发现项（重复/缺失 PATH、登录 shell 回退、nvm / fnm 默认值问题、npm 镜像或环境变量覆盖、服务异常、缺失常用工具、扫描警告）。
7. **安装中心在线目录**：Node 版本读取 `https://nodejs.org/dist/index.json`（过滤预发布，按版本降序，每个主版本取最新稳定补丁）；npm 最新版本与搜索按“当前 registry → npm 官方源 → npmmirror”顺序回退；Homebrew 最新版本通过一次 `brew info --json=v2 --formula` 批量获取，搜索通过 `brew search --formula`。确认后的写操作通过 `nvm`（固定 zsh 脚本 + 位置参数）或 `fnm`（直接执行可执行文件 + 参数数组）、目标 Node 的 `npm`（PATH 前置该 Node 的 bin）与 `brew` 执行，全部使用参数数组，不调用 `sudo`。
8. **Nginx 项目**：仅在发现 `nginx` 可执行文件时解析配置；通过 `nginx -V` 的 `--conf-path=` 定位主配置（回退 `/opt/homebrew/etc/nginx/nginx.conf` 等常见路径），用自带的轻量词法/语法解析器读取 `http` 中的 `server` 块（跳过注释、正确处理引号字符串、`${var}` 与普通词中的反斜杠转义），并沿 `include`（相对主配置所在目录，支持通配符与嵌套递归）解析子配置文件，缺失或不可读的 include 会记入警告；记录每个 server 块的 UTF-16 字符偏移范围用于精确替换/删除（同一行有多个块或其它指令时不会误删同行内容），新增项目时插入到 `http` 块结束花括号之前。

核心扫描代码全部位于 `Sources/EnvSightCore`，不依赖 SwiftUI，可被 App 与 CLI 复用，也便于单元测试。

## 安全设计与回滚

| 项目 | 策略 |
| --- | --- |
| 命令执行 | 全部使用 `Process` + 参数数组直接执行绝对路径可执行文件，不拼接 shell 命令，不调用 `sudo` |
| 服务名校验 | `^[A-Za-z0-9][A-Za-z0-9@._+-]*$` 且禁止 `..`，拒绝 `;`、空格、管道、重定向等元字符 |
| `~/.npmrc` | 仅替换/追加 `registry=` 行；认证 Token、邮箱等其他行原样保留且从不读取展示；写前备份为 `~/.npmrc.envsight.bak`，权限 `0600`，原子写，回读校验，失败自动恢复 |
| nvm / fnm 默认版本 | 只接受 `^\d+\.\d+\.\d+(-预发布)?$` 形式且确认对应版本目录已存在（nvm `versions/node/vX.Y.Z`，fnm `node-versions/vX.Y.Z/installation`）；写 `~/.nvm/alias/default` 前备份为同目录 `default.envsight.bak`，写 `<fnmDir>/aliases/default` 前备份到 `<fnmDir>/.envsight/default.envsight.bak`（不放在 `aliases/` 下，避免被 fnm 当作别名或随卸载清理）；回读解析校验，失败恢复；拒绝覆盖目录等非符号链接/普通文件 |
| 后台服务 | 仅执行 `brew services start|stop|restart <formula>`（当前用户 LaunchAgent），每次操作前中文确认，不触碰系统级服务 |
| Nginx 配置 | 只修改 `server` 块对应的字符偏移范围（新增在 `http` 结束花括号前做字符级插入，支持单行/压缩写法），其余配置、注释与格式保持不变；`server` 块文本按相对缩进展示与回写，原样连续保存不会叠加缩进；字段与整块文本均有本地语法校验（拒绝 `;`、`{}`、`#`、引号等注入字符）；通过 `realpath` 解析完整路径上的符号链接（含父目录链接与相对 `..` 目标），写入真实目标文件并保留符号链接本身；主配置先写同目录 UUID 独占临时文件并用 `nginx -t -c` 校验完整配置，失败不落盘且只清理本次临时文件；通过后备份真实目标为 `<文件>.envsight.bak`、原子写入并回读校验；include 子配置写入后立即执行 `nginx -t`，失败则写回原内容、回读确认并再次执行 `nginx -t`，恢复失败会明确报告文件可能仍处于修改状态及备份路径；若 Nginx 正在运行则执行 `nginx -s reload`，失败时保留配置并提示在“后台服务”重启；扫描后配置若被外部修改，块内容比对不一致会拒绝写入并提示重新扫描 |
| 安装/更新/卸载 | 在中文确认浮层中确认后执行；Node 版本通过当前管理器的 `nvm install|uninstall <version>` 或 `fnm install|uninstall <version>`，npm 包通过目标 Node 的 `npm install -g name@selector` / `npm uninstall -g name`，Homebrew 通过 `brew install|upgrade|uninstall <formula>`；卸载默认或当前生效 Node、卸载 `npm` 本体、重复安装等会被拒绝；`fnm uninstall` 会同时删除 `aliases/` 下指向该版本的自定义别名，确认浮层会明确提示；不调用 `sudo`，不修改 shell 配置 |
| 包名与参数校验 | Node 版本限定 `vX.Y.Z[-预发布]`；npm 包名（支持 `@scope/name`）、版本选择器、搜索词与 Homebrew formula/搜索词使用白名单正则，拒绝 `..`、空白、以 `-` 开头的选项注入与 shell 元字符；nvm / fnm 版本号作为位置参数传入，npm/brew 参数按数组传入 |
| 操作日志 | `~/Library/Logs/EnvSight/actions.log`，单行 detail 截断 800 字符，超 2MB 轮转 `.1`；记录 nvm / fnm 默认值、registry 切换、服务与安装中心命令的完整输出；严禁写入 npmrc 内容或凭证 |
| 扫描缓存 | `~/Library/Application Support/EnvSight/snapshot.json`，带 `schemaVersion`（当前为 5），版本不匹配或文件损坏时忽略并重新扫描 |
| 只读探测 | 只读文件（`~/.npmrc`、alias、package.json、plist）、`brew info`、版本探测等；版本探测最多 12 次、每次超时 1.5 秒 |

所有备份文件（`*.envsight.bak`）默认保留，EnvSight 不会自动删除。需要手动回滚时：

```bash
# 回滚 npm registry
cp ~/.npmrc.envsight.bak ~/.npmrc
# 回滚 nvm 默认版本
cp ~/.nvm/alias/default.envsight.bak ~/.nvm/alias/default
# 回滚 fnm 默认版本（默认数据目录；自定义 FNM_DIR 请替换路径）
cp -P ~/.local/share/fnm/.envsight/default.envsight.bak ~/.local/share/fnm/aliases/default
# 回滚 Nginx 配置（按实际配置路径替换）
cp /opt/homebrew/etc/nginx/nginx.conf.envsight.bak /opt/homebrew/etc/nginx/nginx.conf
nginx -t && nginx -s reload
```

## 项目结构

```text
EnvSight/
├── Package.swift                    # SwiftPM 清单（EnvSight / EnvSightCore / EnvSightScan / EnvSightCoreTests）
├── Sources/
│   ├── EnvSightCore/                # 纯 Foundation 核心：模型、扫描、解析、安全写入、快照存储
│   │   ├── Models.swift             # ToolItem / ServiceInfo / NVMInfo / FNMInfo / NodeManagerInfo / NPMRegistryState / ScanSnapshot 等
│   │   ├── ProcessRunner.swift      # 并发读取 stdout/stderr 的 Process 封装、超时与可执行文件定位
│   │   ├── Parsing.swift            # 版本比较、Shell PATH 解析、系统目录分类、PATH 审计
│   │   ├── ToolCatalog.swift        # 内置常用工具目录
│   │   ├── HomebrewScanner.swift    # brew 定位与 info/services JSON 解析、命令链接扫描
│   │   ├── NodeScanner.swift        # nvm / fnm 版本、别名与全局 npm 包扫描
│   │   ├── RegistryManager.swift    # 4 个 registry 预设、~/.npmrc registry 行安全更新
│   │   ├── NodeManager.swift        # nvm / fnm 别名解析、默认版本安全写入
│   │   ├── EnvironmentScanner.swift # 主扫描流程、动态发现、健康检查
│   │   ├── EnvironmentActions.swift # brew services 操作、formula 校验、操作日志
│   │   ├── PackageManagement.swift  # 安装中心核心：校验、命令构造、nvm/fnm/npm/brew 执行器、在线目录与推荐目录
│   │   ├── NginxConfig.swift        # Nginx 配置词法/语法解析、server 项目模型与 include 扫描
│   │   ├── NginxConfigManager.swift # Nginx 项目草稿校验、server 块生成与增删改安全写入（nginx -t 校验/备份/重载）
│   │   ├── VersionProbe.swift       # 版本探测
│   │   └── SnapshotStore.swift      # 快照缓存读写与 schema 校验
│   ├── EnvSight/                    # SwiftUI 桌面应用
│   │   ├── App/EnvSightApp.swift    # @main 入口、AppDelegate、窗口配置
│   │   ├── App/AppState.swift       # 状态、筛选、导航、确认动作与执行
│   │   ├── App/PackageCenterModel.swift # 安装中心数据模型：在线目录、搜索、筛选与目标 Node
│   │   ├── Design/Theme.swift       # 自适应语义色、字体、布局 token
│   │   └── Views/                   # Sidebar / Overview / ToolLibrary / ToolDetail / Versions / PackageCenterView / PackageCenterCatalogViews / HealthCheck / Services / NginxProjectsView / Root / Components
│   ├── EnvSightScan/main.swift      # 只读 CLI 扫描入口
│   └── ...
├── Tests/EnvSightCoreTests/main.swift  # 自定义测试运行器（无需 XCTest）
├── Resources/
│   ├── Info.plist
│   └── AppIcon.icns
├── Tools/make_icon.swift            # 生成应用图标 PNG（再经 sips/iconutil 打包为 icns）
├── docs/
│   ├── DESIGN.md                    # 设计系统与交互设计说明
│   └── screenshots/                 # 真实界面截图（JPEG）
├── build.sh / run.sh / install.sh   # 构建、运行、安装脚本
└── .ai-memory/20261224/daily.md     # 开发过程记忆
```

## 开发与测试

```bash
swift build                         # 调试构建全部 target
swift build --target EnvSightCore   # 只构建核心库
swift run EnvSightCoreTests         # 运行核心测试（774 项断言）
swift run envsight-scan --quiet     # 只读扫描摘要
./build.sh                          # release 构建 + .app 组装 + ad-hoc 签名
```

- 当前机器只安装了 Command Line Tools，没有完整 Xcode，因此 `XCTest` / Swift Testing 模块不可用；项目使用 `EnvSightCoreTests` 可执行 target 作为自定义测试运行器（纯 Swift 断言 + 退出码，失败时退出码为 1）。
- 测试覆盖：版本比较与排序、Shell PATH 解析、系统路径边界判定（防止把 `/Library/Apple/usr/binexportexportexport` 误判为系统目录）、PATH 审计、registry 预设/解析/替换/临时目录安全写入（含备份、权限、保留 auth 行、拒绝非法 URL）、nvm / fnm 别名解析与默认值写入（含路径穿越、未安装版本拒绝、失败不修改原值、fnm 默认链接备份与回读）、`package.json` 解析、Homebrew info/services JSON 解析、服务状态语义、`formula` 校验、假 brew 脚本参数精确性、版本探测、操作日志、快照往返与 schema 校验、工具模型派生属性；安装中心部分额外覆盖 Node/npm/Homebrew 输入校验与注入拒绝、命令构造、npm 与 brew 在线目录解析/源回退/推荐目录完整性、假 nvm.sh/fnm/npm/brew 脚本的执行参数与环境、nvm/fnm 管理器选择、Node 默认/当前版本卸载保护、`npm` 本体卸载保护、目标 Node 与重复安装守卫等；Nginx 部分额外覆盖配置词法/语法解析（注释、引号内分号花括号、`${var}`、普通词反斜杠转义、IPv6 listen、SSL、location root/alias/proxy_pass）、listen 建模与浏览器地址（双协议、绑定地址、Unix socket、QUIC）、include 通配符与嵌套基准目录、缺失/不可读 include 警告、草稿与配置块校验（非法端口、注入字符、重复 location）、渲染、基于偏移的增删改（含同行多 server 块与同行 include 保留、单行 http 块增删改）、相对缩进 rawText 与原样连续保存字节不变、符号链接目标编辑（含父目录链接 + 相对 `..` 目标）与失败恢复、子配置写入后校验失败回滚与恢复失败提示、独占临时文件不覆盖既有文件，以及基于真实 `nginx -t` 的临时目录端到端验证。
- 重新生成应用图标：

```bash
swift Tools/make_icon.swift /tmp/envsight_icon_1024.png
# 使用 sips 生成 16/32/128/256/512 及 @2x 十张 PNG 到 AppIcon.iconset，
# 再执行 iconutil -c icns AppIcon.iconset -o Resources/AppIcon.icns
```

## 已知限制与未验证项

- **PATH 读取**：仅支持 `zsh` 与 `bash` 的登录/交互 shell 初始化；其他 shell（如 fish）会回退到进程环境 PATH，并在体检中提示，可能遗漏交互配置里的路径。
- **Registry 与 nrm**：只管理 `~/.npmrc` 的 `registry=` 行与 4 个内置预设；不读取/修改 nrm 自有配置与自定义源。已安装 nrm 仅作为状态展示，切换效果等价于 `nrm use` 写入的 registry，但 nrm 自定义源不会出现在预设卡片中。
- **版本管理范围**：nvm 与 fnm 的默认版本切换、在线 Node 版本安装/卸载在安装中心提供；两者同时存在时，按 PATH 当前生效版本选择后端，未生效时优先 nvm，其次 fnm。volta、pyenv、rbenv、mise、asdf 等只做命令/目录识别，不提供切换或版本管理。fnm 支持标准数据目录布局、登录 shell/环境变量中的 `FNM_DIR` 与 `aliases/default` 链接，不修改 shell 配置（需已有 `fnm env` 初始化）；`fnm uninstall` 会清理指向被卸载版本的自定义别名。
- **安装中心范围**：Node 版本列表来自 nodejs.org 的稳定版索引并只显示每个主版本的最新稳定补丁；npm 安装/更新使用目标 Node 的 `npm`，会继承该环境下的 `~/.npmrc` 配置，包的 `postinstall` 等生命周期脚本以当前用户权限运行；Homebrew 只支持 core formula（不支持 cask、第三方 tap），已安装列表来自最近一次扫描，操作成功后会重新扫描；`brew uninstall` 可能因其他软件依赖而被 Homebrew 拒绝，`brew upgrade` 也可能同时升级相关依赖。在线 npm 搜索与版本检查按当前 registry → 官方源 → npmmirror 回退，私有源/离线环境可能失败，但不影响已安装列表的操作。
- **后台服务范围**：只识别并操作 Homebrew services 管理的用户级服务；系统 launchd 服务、其他进程管理器（pm2、Docker 等）不在管理范围。服务操作依赖 `brew`，且不调用 `sudo`。
- **Nginx 项目范围**：只列出生效的 `server { ... }` 块，被整块注释掉的 server 块不会出现在列表中；`include` 的相对路径按主配置所在目录解析（与 Nginx 行为一致，通配符支持 `*` / `?`），缺失或不可读的 include 会显示在警告中；符号链接配置（如 `sites-enabled/*.conf`，含父目录链接）会修改其真实目标文件并保留链接；仅监听 Unix socket 或 QUIC 的项目不提供浏览器打开与复制地址；编辑已有项目采用完整 server 块文本编辑，新增项目提供端口/server_name/location 表单；若 Nginx 配置位于需要 root 权限的系统目录（如 `/etc/nginx`），无权限写临时文件/备份时会明确报错而不修改配置；自动重载使用 `nginx -s reload -c <主配置>`，需要主配置与编译时的 pid 路径匹配，失败时配置已保存并提示到“后台服务”重启。
- **版本探测**：仅对部分工具执行 `--version` 类探测（最多 12 个、超时 1.5 秒），个别工具可能显示“版本未知”或版本不完整；详情以安装实例列表和真实路径为准。
- **缺失工具提示**：来自内置目录，是建议性清单，不代表必须安装；缺失工具列表只提供复制命令，EnvSight 不会自动修改 shell 配置。
- **签名与分发**：应用为本地 ad-hoc 签名、未公证；在其他机器上首次打开可能被 Gatekeeper 拦截，需在“隐私与安全性”中允许，或直接本地运行 `./run.sh`。
- **外观与系统版本**：需要 macOS 13+；深色/浅色主题已分别截图验证（开发机系统为深色模式 + 分别强制浅色/深色外观验证），未在 macOS 13/14 真机上回归。
- **真实写操作验证边界**：为避免改动当前用户环境，自动化验证阶段没有真实切换本机 npm registry、nvm / fnm 默认版本、启停 nginx/redis/tomcat 服务，也没有真实安装/更新/卸载任何 Node 版本、npm 包或 Homebrew 软件；安装中心执行器通过临时目录中的假 `nvm.sh`、假 `fnm`、假 `npm`、假 `brew` 脚本验证参数、环境与安全守卫，在线目录通过真实只读接口（nodejs.org、npm registry、`brew info`）在界面中验证，但未实际执行安装类写操作。
- **截图隐私**：`docs/screenshots` 为开发机真实扫描界面，包含本机用户名路径与已安装工具信息；公开仓库或分发前请替换为脱敏截图。

## 验证记录

- 2026-12-24：`swift build` 通过；`swift run EnvSightCoreTests` 通过 **488 项，失败 0 项**（退出码 0，其中原 228 项回归 + 安装中心 260 项）。
- 2026-12-29：新增 Nginx 项目解析与管理能力后，`swift run EnvSightCoreTests` 通过 **595 项，失败 0 项**；随后按两轮 review 意见补齐字符偏移编辑、符号链接目标（含父目录链接）、子配置回滚复检、listen/QUIC 建模、嵌套 include 基准目录、独占临时文件、词法转义、相对缩进原样回写与单行 http 块插入回归，测试增至 **668 项，失败 0 项**（新增 73 项回归）；另在临时目录用真实 `nginx -t` 对开发机 `nginx.conf` 副本执行新增/修改/删除、原样连续保存、单行 http 新增与链接目录子配置端到端验证，原 4 个项目内容保持不变。
- 2026-12-29：新增 fnm 支持后，`swift run EnvSightCoreTests` 通过 **774 项，失败 0 项**；按 CP-codex 首轮 review 修正 fnm 备份路径（移至 `.envsight/default.envsight.bak`，不再被 fnm 当作别名或随卸载清理）、补登录 shell `FNM_DIR` 捕获、拒绝覆盖目录型别名/备份、更新默认版本影响范围与卸载自定义别名提示；真实只读扫描验证本机 fnm 1 个 Node 版本（v26.15.1，当前 + 默认）、8 个全局包与 fnm 来源工具识别正常，快照 schema 为 5。
- `./build.sh` release 构建成功并生成 `build/EnvSight.app`；`codesign --verify --strict` 通过。
- 真机只读扫描：51 个工具与命令（内置目录 19、其他 32、自定义 PATH 隐藏命令 8）、Homebrew 5.0.7 / 46 个已安装软件 / 15 个依赖组件、3 个运行中的后台服务（Apache Tomcat、Nginx、Redis）、2 个 Node 版本（v22.23.1、v26.15.1）、11 个缺失常用工具、4 条体检发现（2 条留意 + 2 条提示）。
- 真实界面验证：环境总览（深/浅色）、工具库与 Node.js 详情、Nginx 详情、版本与源、npm registry 预设、环境体检、PATH 排查、后台服务、中文确认浮层；安装中心三个标签页（Node 版本在线列表 886 个稳定版 / 23 个主系列、npm 已安装全局包与最新版本检查、Homebrew 已安装软件与 30 条推荐目录）已真实加载在线只读数据并截图；详见 `docs/screenshots/`。
- 快速回归：`swift run envsight-scan --quiet` 输出摘要；`swift run envsight-scan --json --quiet` 输出合法扫描 JSON。
- 安全扫描：源码中无 shell 字符串拼接执行外部命令；源码中无开发期环境变量验证钩子；快照缓存中不包含 `authToken` 等凭证字段。
