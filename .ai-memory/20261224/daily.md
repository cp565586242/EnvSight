# 2026-12-24 · EnvSight 开发记忆

## [11:42] 初始化: 项目骨架与核心架构
- 在 `/Users/chenpan/Documents/Project/Mac软件/EnvSight` 创建 SwiftPM 工程（`EnvSightCore` 库 + `EnvSight` App + `EnvSightScan` CLI + `EnvSightCoreTests` 测试可执行 target），macOS 13+，Swift 5 模式，零第三方依赖。
- 环境事实：仅 Command Line Tools，`xcodebuild` 不可用，`XCTest` / Swift Testing 模块不可用；测试改用自定义 Swift 断言运行器（失败退出码 1）。
- 决策：所有扫描/写入逻辑放入纯 Foundation 的 `EnvSightCore`，UI 只消费 `ScanSnapshot`，便于 CLI 复用与单元测试。

## [12:03] 核心层: 扫描器完成并通过真实本机扫描
- 实现 `Models` / `ProcessRunner` / `Parsing` / `ToolCatalog` / `HomebrewScanner` / `NodeScanner` / `RegistryManager` / `NodeManager` / `VersionProbe` / `EnvironmentScanner` / `EnvironmentActions` / `SnapshotStore` 与 CLI。
- 扫描结果（本机真实只读扫描，耗时约 2.5–3.1 秒）：macOS 26.0.1 arm64；PATH 20 项；Homebrew 5.0.7 / 46 formula / 15 依赖组件；后台服务 3 个运行中（nginx、redis、tomcat@8）；nvm 0.40.3，Node v22.23.1 / v26.15.1，默认 `26.15.1`；npm registry `https://registry.npmmirror.com/`（npmmirror），nrm 未安装；缺失常用工具 11 个；体检 4 条（2 留意 + 2 提示）。
- 修复：`PathAuditor` 排除目录；`SystemPathClassifier` 改目录边界匹配（损坏路径 `/Library/Apple/usr/binexportexportexport` 不再被误判为系统目录）；`ToolCatalog` 给 npm/corepack 补充 npm 包映射，消除重复项（51 工具：内置 19、其他 32、自定义命令 8）。
- 安全：`~/.npmrc` 只读写 registry 行，不输出其他行；写操作均先备份、原子写、回读校验；外部命令用 `Process` + 参数数组，不拼接 shell。
- 验证：`swift build --target EnvSightCore` 通过；`swift run envsight-scan --quiet` 与 `--json --quiet` 正常。

## [12:16] UI 层: 页面、组件与 App 入口完成，整体编译通过
- 编写 `Theme.swift`（自适应语义色/字体/布局）、`AppState.swift`、`Components.swift`、`SidebarView`、`OverviewView`、`ToolLibraryView`、`ToolDetailView`、`VersionsView`、`HealthCheckView`、`ServicesView`、`RootView`、`EnvSightApp.swift`；删除 `Placeholder.swift`。
- 编译修复：`AppState.execute` 各处返回改为 `.success(...)`；`Theme.swift` 补充 `import EnvSightCore`；`ToolDetailView` “生效路径”改为 VStack 两个 Text（避免 `Text + Text` 搭配 `.textSelection(.enabled)` 返回 some View 的类型错误）；去掉标题页重复的 `⌘R` 快捷键（统一由侧边栏注册）。
- 验证：`swift build` 成功（`Build complete!`）。

## [12:19] 测试: 核心测试 228 项全部通过
- 替换 `Tests/EnvSightCoreTests/main.swift` 占位实现为完整自定义测试运行器，覆盖 VersionComparator、ShellPathParser、SystemPathClassifier、PathAuditor、RegistryPresets、NPMRCManager（临时目录：替换/追加/去重/备份 0600/auth 行保留/非法 URL 拒绝/不存在的文件新建）、NVMAliasResolver（lts/*、链式、循环、路径穿越）、NVMDefaultManager（写入/备份/拒绝非法与未安装/失败不改原值）、NodeScanner.parsePackageJSON、BrewPathParser、HomebrewScanner JSON 解析、ServiceInfo 状态、EnvironmentActions（formula 校验 + 假 brew 脚本验证参数精确为 `services restart tomcat@8`）、VersionProbe、ActionLogger、SnapshotStore（往返/schema 校验/损坏文件）、ToolItem 派生属性。
- 修复：测试中新建 `.npmrc` 用例原路径父目录不存在导致 `writeFailed`，改为先在临时目录创建父目录，符合真实（家目录存在）场景。
- 验证：`swift run EnvSightCoreTests` → 通过 228 项，失败 0 项，退出码 0。

## [12:19] 打包: 图标、Info.plist 与构建/运行/安装脚本
- 创建 `Resources/Info.plist`（`com.envsight.EnvSight`，常规 Dock 应用，非 LSUIElement，最低 macOS 13.0，中文区域）。
- 创建 `Tools/make_icon.swift`，生成 1024 PNG（深色森林圆角方块 + 薄荷色命令条与放大镜，与 `BrandMark` 同一图形语言），经 sips 生成十张 iconset PNG、iconutil 产出 `Resources/AppIcon.icns`（约 1.1MB）；已查看 PNG 确认视觉。
- 创建 `build.sh`（SwiftPM release + 手工组装 `build/EnvSight.app` + ad-hoc codesign + 校验）、`run.sh`、`install.sh`（安装 `/Applications/EnvSight.app` 前校验 CFBundleIdentifier 防误删）；`chmod +x`。
- 验证：`./build.sh` 成功生成 `build/EnvSight.app`，`codesign --verify --strict` 通过。

## [12:21–12:26] 真机验证: 五个页面、深浅主题、确认浮层与工具详情
- 真实启动构建产物并 `screencapture` 截图检查：环境总览（深色/浅色）、工具库（Node.js 详情）、版本与源（Node 版本展开全局包）、npm registry 区域、环境体检、PATH 排查底部、后台服务、Nginx 详情、写操作确认浮层。
- 期间使用仅由环境变量触发的临时验证入口（`ENVSIGHT_INITIAL_SECTION`、`ENVSIGHT_INITIAL_TOOL`、`ENVSIGHT_SCROLL_TARGET`、`ENVSIGHT_DEMO_CONFIRM`、`ENVSIGHT_FORCE_APPEARANCE`）以便无辅助功能权限时截图；验证结束后已全部从生产代码中移除。
- 观察与决策：浅色主题下侧边栏保持固定深林色，主画布暖白、卡片白、文字对比清晰；深色下卡片边框与底色层次可辨；确认浮层信息完整、按钮主次清晰；PATH 排查表与统计卡在小窗口下无溢出。
- 未执行真实写操作：未切换本机 registry、未改 nvm 默认、未启停真实服务；确认浮层只展示未确认。

## [12:34] 交付收尾: 清理验证钩子、重建、文档与截图整理
- 移除所有开发期环境变量钩子（AppState / EnvSightApp / VersionsView / HealthCheckView），恢复生产代码洁净；重新 `swift run EnvSightCoreTests` → 228 项通过；`./build.sh` 重建 release 并签名。
- 重新以 `open build/EnvSight.app` 正常启动验证，`CGWindowListCopyWindowInfo` 确认窗口 `1320 × 860`（X=620, Y=274）；截取最终总览截图。
- 将验证截图按窗口精确裁剪（像素 1240,548 / 2640×1720）并压缩为 1900px 宽 JPEG 存入 `docs/screenshots/`（10 张，约 300–365KB/张，共约 3.3MB）。
- 编写 `README.md`（功能、截图、安装、使用、工作原理、安全回滚、结构、测试、已知限制、验证记录）与 `docs/DESIGN.md`（设计系统、布局、组件、交互、状态与可访问性）。

## [14:45] 安装中心: 在线安装、更新、卸载 nvm/npm/Homebrew 与测试验证
- 新增 `Sources/EnvSightCore/PackageManagement.swift`：`PackageValidator`（Node 版本、npm 包名/选择器/搜索词、brew formula/搜索词白名单校验）、`PackageCommandBuilder`（nvm 位置参数、npm `install -g name@sel`/`uninstall -g name`、brew `install|upgrade|uninstall`）、`PackageCommandRunner`（固定 zsh 脚本加载 nvm.sh、目标 Node bin 前置 PATH 的 npm、合并 brew 环境）、`PackageActionExecutor`（基于快照的目标 Node/npm/brew 校验、默认/当前 Node 与 npm 本体卸载保护、重复安装拒绝）、`PackageCatalogService`（nodejs.org 索引、npm latest/搜索源回退、brew info/search 解析）与 30+30 推荐目录。
- 数据模型：`ScanSnapshot.currentSchemaVersion` 升至 3，新增 `brewFormulae: [BrewFormulaRecord]`；旧缓存自动失效重扫。
- UI：新增 `PackageCenterModel.swift`、`PackageCenterView.swift`、`PackageCenterCatalogViews.swift`；`AppState` 新增 `.packages`（安装中心，⌘4）与 package 确认动作/执行/日志；`SearchField` 支持回车提交；`RootView` 与 `EnvSightApp` 接线。
- 安全修复：确认浮层失败路径补充 `alreadyLogged` 标记，避免执行层与 `confirmPendingAction` 重复写失败日志。
- 测试：`Tests/EnvSightCoreTests/main.swift` 增加安装中心校验/命令构造/操作描述/在线目录解析/源回退/推荐目录完整性/假 nvm.sh、npm、brew 脚本执行器与安全守卫；`swift run EnvSightCoreTests` → **488 项通过，失败 0 项，退出码 0**。
- 构建与截图：`./build.sh` release 构建成功，`codesign --verify --strict` 通过；真实启动 `build/EnvSight.app` 验证三标签页（在线加载 nodejs.org 886 个稳定版/23 主系列、npm 已安装全局包最新版本、Homebrew 已安装软件与 30 条推荐目录），保存 `docs/screenshots/packages-node.jpg`、`packages-npm.jpg`、`packages-brew.jpg`。截图用临时环境变量钩子 `ENVSIGHT_UI_SECTION` / `ENVSIGHT_UI_PACKAGE_TAB`，验证后已移除并重新构建。
- 文档：更新 `README.md`（功能介绍、⌘1–⌘6、截图、安全边界、结构、488 项测试、安装中心限制与验证记录）与 `docs/DESIGN.md`（六页面、安装中心交互、安全交互、已验证界面）。
- 未真实执行安装/更新/卸载（不改变用户环境）；在线目录为真实只读请求，写路径由假脚本单元测试覆盖。

## 待办 / 已知问题
- 未在 macOS 13/14 真机回归（开发环境为 macOS 26.0.1 arm64）。
- 仅支持 zsh/bash 登录 shell 读取 PATH；其他 shell 回退进程环境。
- registry 仅管理 `~/.npmrc` registry 行与 4 个内置预设；nrm 仅检测安装/版本，不读取其自定义源配置。
- 后台服务仅支持 Homebrew services 用户级服务；版本切换仅支持 nvm。
- 本地 ad-hoc 签名未 notarize；跨机器首次打开可能需在隐私与安全性中允许。
- `docs/screenshots` 来自本机真实环境，含用户名路径，公开前需脱敏。
