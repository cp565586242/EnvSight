import Foundation
import EnvSightCore

// MARK: - 轻量测试框架（环境无 XCTest，使用自定义断言与退出码）

var passedCount = 0
var failedCount = 0
var currentSuite = ""

func suite(_ name: String) {
    currentSuite = name
    print("\n── \(name) ──")
}

func check(_ condition: Bool, _ name: String, _ detail: String = "") {
    if condition {
        passedCount += 1
        print("PASS  \(name)")
    } else {
        failedCount += 1
        let suffix = detail.isEmpty ? "" : " — \(detail)"
        print("FAIL  \(name)\(suffix)")
    }
}

func checkEqual<T: Equatable>(_ actual: T, _ expected: T, _ name: String) {
    check(actual == expected, name, "实际: \(actual) · 期望: \(expected)")
}

func expectThrows<E: Error>(_ name: String, _ type: E.Type, _ body: () throws -> Void) {
    do {
        try body()
        check(false, name, "没有抛出预期错误 \(type)")
    } catch let error as E {
        _ = error
        check(true, name)
    } catch {
        check(false, name, "抛出的是 \(error)，不是 \(type)")
    }
}

func makeTempDir(_ tag: String) -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("envsight-tests-\(tag)-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

func removeTempDir(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
}

func writeFile(_ url: URL, _ content: String) {
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? content.data(using: .utf8)?.write(to: url)
}

func writeExecutable(_ url: URL, _ content: String) {
    writeFile(url, content)
    try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
}

func readTrimmedLines(_ url: URL) -> [String] {
    ((try? String(contentsOf: url, encoding: .utf8)) ?? "")
        .split(whereSeparator: { $0 == "\n" || $0 == "\r" })
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }
}

func packageTestSnapshot() -> ScanSnapshot {
    var snapshot = makeSampleSnapshot()
    snapshot.pathRaw = "/nonexistent-envsight-bin"
    snapshot.tools = []
    snapshot.nvm = NVMInfo(isInstalled: false, nvmDir: "/nonexistent-envsight-nvm", versions: [])
    snapshot.brewInstalled = false
    snapshot.brewPrefix = nil
    snapshot.brewExecutablePath = nil
    snapshot.brewFormulae = []
    return snapshot
}

func expectPackageError(_ name: String, contains fragment: String = "", _ body: () throws -> Void) {
    do {
        try body()
        check(false, name, "没有抛出 PackageActionError")
    } catch let error as PackageActionError {
        let message = error.errorDescription ?? ""
        if fragment.isEmpty {
            check(true, name)
        } else {
            check(message.contains(fragment), name, "错误信息：\(message)")
        }
    } catch {
        check(false, name, "抛出其他错误：\(error)")
    }
}

func runPackageOperation(
    _ name: String,
    _ operation: PackageOperation,
    snapshot: ScanSnapshot?,
    timeout: TimeInterval = 20
) -> PackageCommandResult? {
    do {
        return try PackageActionExecutor.execute(operation, snapshot: snapshot, timeout: timeout)
    } catch {
        check(false, name, "执行抛错：\(error.localizedDescription)")
        return nil
    }
}

private func makeSampleSnapshot() -> ScanSnapshot {
    let installation = ToolInstallation(path: "/opt/homebrew/bin/node", realPath: "/opt/homebrew/Cellar/node/26.15.1/bin/node", version: "26.15.1", source: .homebrew, formula: "node", isSymlink: true, pathIndex: 3)
    let tool = ToolItem(id: "node", name: "Node.js", command: "node", aliases: ["npm"], category: .runtime, summary: "JavaScript 运行时", homepage: "https://nodejs.org", installCommand: "brew install node", brewFormula: "node", isCataloged: true, installations: [installation])
    let pathEntry = PathEntryInfo(index: 0, path: "/usr/bin", exists: true, isDirectory: true, isSystem: true, kind: "系统目录", commandCount: 0, duplicateCount: 1)
    let service = ServiceInfo(name: "nginx", displayName: "Nginx", statusRaw: "started", isRunning: true, isRegistered: true, pid: 1414, user: "tester", plistPath: "/tmp/homebrew.mxcl.nginx.plist", command: "/opt/homebrew/bin/nginx", logPath: "/tmp/access.log", errorLogPath: "/tmp/error.log")
    let nvm = NVMInfo(isInstalled: true, nvmDir: "/Users/tester/.nvm", defaultVersion: "v22.23.1", versions: [NodeVersion(version: "v22.23.1", path: "/Users/tester/.nvm/versions/node/v22.23.1", binPath: "/Users/tester/.nvm/versions/node/v22.23.1/bin", isDefault: true, isActive: false)])
    let fnm = FNMInfo(isInstalled: false, fnmDir: "/Users/tester/.local/share/fnm", versions: [])
    let registry = NPMRegistryState(currentURL: "https://registry.npmmirror.com/", currentName: "npmmirror（淘宝）", currentPresetID: "npmmirror", npmrcPath: "/Users/tester/.npmrc", npmrcExists: true, nrmInstalled: false)
    let nginxSample = NginxInfo(
        binaryPath: "/opt/homebrew/bin/nginx",
        configPath: "/opt/homebrew/etc/nginx/nginx.conf",
        configExists: true,
        isRunning: true,
        projects: [
            NginxProject(
                id: "nginx.conf#10-14",
                sourceFile: "/opt/homebrew/etc/nginx/nginx.conf",
                startLine: 10,
                endLine: 14,
                serverNames: ["localhost"],
                listenPorts: [8080],
                hasSSL: false,
                locations: [NginxLocation(path: "/", kind: .root, target: "/tmp/site", indexFile: "index.html")],
                rawText: "server {\n    listen 8080;\n}"
            )
        ]
    )
    return ScanSnapshot(
        scannedAt: Date(timeIntervalSince1970: 1_800_000_000),
        duration: 2.5,
        shellName: "/bin/zsh",
        pathFromLoginShell: true,
        pathRaw: "/usr/bin:/opt/homebrew/bin",
        pathEntries: [pathEntry],
        tools: [tool],
        services: [service],
        nvm: nvm,
        fnm: fnm,
        registry: registry,
        health: [HealthFinding(id: "h1", severity: .warning, kind: .duplicatePath, title: "PATH 重复", detail: "重复目录")],
        missingTools: [MissingTool(id: "m1", name: "jq", command: "jq", category: .devTool, summary: "JSON 工具", installCommand: "brew install jq")],
        warnings: ["示例警告"],
        brewInstalled: true,
        brewPrefix: "/opt/homebrew",
        brewExecutablePath: "/opt/homebrew/bin/brew",
        brewVersion: "5.0.7",
        brewFormulaCount: 1,
        brewLibraryCount: 0,
        customCommandCount: 0,
        brewFormulae: [
            BrewFormulaRecord(
                name: "nginx",
                desc: "HTTP server",
                homepage: "https://nginx.org",
                installedVersions: ["1.29.0"],
                installedOnRequest: true,
                outdated: true,
                latestVersion: "1.29.1"
            )
        ],
        nginx: nginxSample
    )
}

// MARK: - 1. 版本比较

suite("VersionComparator")
checkEqual(VersionComparator.compare("v22.23.1", "v26.15.1"), -1, "v22 < v26")
checkEqual(VersionComparator.compare("v26.15.1", "26.15.1"), 0, "v 前缀等价")
checkEqual(VersionComparator.compare("v26.15.1-rc.1", "v26.15.1"), -1, "预发布小于正式版")
checkEqual(VersionComparator.compare("v26.15.1-rc.2", "v26.15.1-rc.10"), -1, "rc.2 < rc.10")
checkEqual(VersionComparator.compare("v9.0.0", "v10.0.0"), -1, "9 < 10 数值比较")
check(VersionComparator.parse("abc") == nil, "非法版本解析为 nil")
checkEqual(VersionComparator.normalizeNodeVersion("22.23.1"), "v22.23.1", "normalize 基本形态")
checkEqual(VersionComparator.normalizeNodeVersion("v26.15.1-rc.1"), "v26.15.1-rc.1", "normalize 保留预发布")
check(VersionComparator.normalizeNodeVersion("not-a-version") == nil, "normalize 拒绝非法输入")
checkEqual(VersionComparator.sortDescending(["v22.23.1", "v26.15.1", "v20.0.0"]), ["v26.15.1", "v22.23.1", "v20.0.0"], "降序排序")

// MARK: - 2. Shell PATH 解析

suite("ShellPathParser")
let shellOutput = "welcome\n\(ShellPathParser.beginMarker)\n/usr/bin:/opt/homebrew/bin:\n\(ShellPathParser.endMarker)\nbye"
checkEqual(ShellPathParser.extractPath(from: shellOutput), "/usr/bin:/opt/homebrew/bin:", "提取 marker 之间的 PATH")
check(ShellPathParser.extractPath(from: "no markers here") == nil, "缺少 marker 返回 nil")
check(ShellPathParser.extractPath(from: "\(ShellPathParser.beginMarker)   \(ShellPathParser.endMarker)") == nil, "空白 PATH 返回 nil")
checkEqual(ShellPathParser.split("/a:/b::/c:"), ["/a", "/b", "/c"], "split 丢弃空段")
let fnmDirOutput = "boot\n\(ShellPathParser.fnmDirBeginMarker)\n/custom/fnm dir\n\(ShellPathParser.fnmDirEndMarker)\n"
checkEqual(ShellPathParser.extractFnmDir(from: fnmDirOutput), "/custom/fnm dir", "提取 FNM_DIR marker（允许含空格）")
check(ShellPathParser.extractFnmDir(from: "\(ShellPathParser.fnmDirBeginMarker)   \(ShellPathParser.fnmDirEndMarker)") == nil, "空白 FNM_DIR 返回 nil")
check(ShellPathParser.extractFnmDir(from: "no fnm markers") == nil, "缺少 FNM_DIR marker 返回 nil")
checkEqual(ShellPathParser.canonicalPath("/opt/homebrew/bin/"), "/opt/homebrew/bin", "去除末尾斜杠")
checkEqual(ShellPathParser.canonicalPath("/"), "/", "根目录保留")
checkEqual(ShellPathParser.abbreviateHome("/Users/chenpan/.nvm", home: "/Users/chenpan"), "~/.nvm", "缩写家目录")
checkEqual(ShellPathParser.abbreviateHome("/Users/chenpan", home: "/Users/chenpan"), "~", "家目录本身缩写为 ~")
checkEqual(ShellPathParser.abbreviateHome("/opt/homebrew", home: "/Users/chenpan"), "/opt/homebrew", "非家目录保持原样")

// MARK: - 3. 系统路径判定

suite("SystemPathClassifier")
check(SystemPathClassifier.isSystemDirectory("/usr/bin"), "/usr/bin 是系统目录")
check(SystemPathClassifier.isSystemDirectory("/bin"), "/bin 是系统目录")
check(SystemPathClassifier.isSystemDirectory("/Library/Apple/usr/bin"), "/Library/Apple/usr/bin 是系统目录")
check(SystemPathClassifier.isSystemDirectory("/System/Volumes/Preboot/Cryptexes/App/System/usr/bin"), "Cryptex 系统目录")
check(!SystemPathClassifier.isSystemDirectory("/Library/Apple/usr/binexportexportexport"), "损坏路径不被误判为系统目录")
check(!SystemPathClassifier.isSystemDirectory("/Library/Apple/usr/bin-extra"), "目录边界不匹配前缀相近路径")
check(!SystemPathClassifier.isSystemDirectory("/opt/homebrew/bin"), "Homebrew 不是系统目录")
checkEqual(SystemPathClassifier.kind(for: "/opt/homebrew/bin"), "Homebrew", "kind Homebrew")
checkEqual(SystemPathClassifier.kind(for: "/usr/bin"), "系统目录", "kind 系统目录")
checkEqual(SystemPathClassifier.kind(for: "/Users/chenpan/.nvm/versions/node/v26.15.1/bin"), "nvm · Node v26.15.1", "kind nvm Node 版本")
checkEqual(SystemPathClassifier.kind(for: "/tmp/envsight-custom-bin"), "自定义目录", "kind 自定义目录")
checkEqual(SystemPathClassifier.nodeVersion(fromNVMExecutablePath: "/Users/chenpan/.nvm/versions/node/v22.23.1/bin/node"), "v22.23.1", "从可执行文件路径提取 nvm 版本")
check(SystemPathClassifier.nodeVersion(fromNVMExecutablePath: "/opt/homebrew/bin/node") == nil, "非 nvm 路径返回 nil")
checkEqual(SystemPathClassifier.kind(for: "/Users/chenpan/.local/share/fnm/node-versions/v26.15.1/installation/bin"), "fnm · Node v26.15.1", "kind fnm Node 版本")
checkEqual(SystemPathClassifier.nodeVersion(fromFNMExecutablePath: "/Users/chenpan/.local/share/fnm/node-versions/v26.15.1/installation/bin/node"), "v26.15.1", "从 fnm 可执行文件路径提取版本")
checkEqual(SystemPathClassifier.nodeVersion(fromFNMExecutablePath: "/Users/chenpan/.local/share/fnm/node-versions/v26.15.1/installation"), "v26.15.1", "从 fnm installation 目录提取版本")
checkEqual(SystemPathClassifier.nodeVersion(fromFNMExecutablePath: "/tmp/fnm/node-versions/v22.23.1/installation"), "v22.23.1", "从自定义 fnm 目录提取版本")
check(SystemPathClassifier.nodeVersion(fromFNMExecutablePath: "/Users/chenpan/.local/bin/node") == nil, "非 fnm 路径返回 nil")
check(SystemPathClassifier.nodeVersion(fromFNMExecutablePath: "/tmp/fnm/node-versions/v26.15.1/other") == nil, "缺少 installation 目录不算 fnm 版本")
checkEqual(SystemPathClassifier.kind(for: "/Users/chenpan/.local/share/fnm"), "fnm", "kind fnm 根目录")
checkEqual(SystemPathClassifier.kind(for: "/Users/chenpan/.local/state/fnm_multishells/123_456/bin"), "fnm", "kind fnm multishell 目录")

// MARK: - 4. PATH 审计

suite("PathAuditor")
let auditDir = makeTempDir("audit")
defer { removeTempDir(auditDir) }
writeFile(auditDir.appendingPathComponent("tool-a"), "#!/bin/sh\necho a\n")
writeFile(auditDir.appendingPathComponent("notes.txt"), "plain")
writeFile(auditDir.appendingPathComponent(".hidden"), "hidden")
let dirAsCommand = auditDir.appendingPathComponent("subdir")
try? FileManager.default.createDirectory(at: dirAsCommand, withIntermediateDirectories: true)
try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dirAsCommand.path)
try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: auditDir.appendingPathComponent("tool-a").path)
try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: auditDir.appendingPathComponent("notes.txt").path)
checkEqual(PathAuditor.countExecutables(in: auditDir.path), 1, "countExecutables 只统计可执行普通文件")
let missingDir = "/tmp/envsight-definitely-missing-\(UUID().uuidString)"
let audited = PathAuditor.audit(rawPath: "/usr/bin:\(missingDir):/usr/bin:\(auditDir.path)")
checkEqual(audited.count, 4, "audit 条目数量")
checkEqual(audited[0].duplicateCount, 2, "重复目录 duplicateCount")
checkEqual(audited[2].duplicateCount, 2, "重复目录第二次出现")
checkEqual(audited[0].index, 0, "index 从 0 开始")
check(audited[0].isSystem && audited[0].commandCount == 0, "系统目录不统计命令")
check(!audited[1].exists && !audited[1].isSystem && !audited[1].isDirectory, "缺失目录状态")
check(audited[3].exists && audited[3].isDirectory && !audited[3].isDuplicate, "自定义目录存在且不重复")
checkEqual(audited[3].commandCount, 1, "自定义目录统计可执行文件")
check(audited[3].kind == "自定义目录", "自定义目录 kind")

// MARK: - 5. Registry 预设与校验

suite("RegistryPresets / NPMRCManager 纯函数")
checkEqual(RegistryPresets.all.count, 4, "4 个内置源")
checkEqual(RegistryPresets.match(url: "https://registry.npmjs.org")?.id, "npm", "官方源忽略末尾斜杠匹配")
checkEqual(RegistryPresets.match(url: "https://registry.npmmirror.com/")?.id, "npmmirror", "npmmirror 匹配")
check(RegistryPresets.match(url: "https://example.com/") == nil, "未知源返回 nil")
checkEqual(RegistryPresets.normalize("HTTPS://Registry.NPMJS.ORG///"), "https://registry.npmjs.org", "normalize 去斜杠小写")

checkEqual(NPMRCManager.parseRegistry(from: "registry=https://registry.npmmirror.com/\n//registry.npmjs.org/:_authToken=SECRET\n"), "https://registry.npmmirror.com/", "读取 registry 行")
checkEqual(NPMRCManager.parseRegistry(from: "registry = \"https://a.example/npm/\"\nemail=a@b.c"), "https://a.example/npm/", "支持空格与引号")
check(NPMRCManager.parseRegistry(from: "# registry=https://comment.example/\n//registry.npmjs.org/:_authToken=SECRET") == nil, "忽略注释与非 registry 行")
check(NPMRCManager.parseRegistry(from: "  ; registry=https://semi.example/") == nil, "忽略分号注释")

let originalNpmrc = "registry=https://registry.npmmirror.com/\n//registry.npmjs.org/:_authToken=supersecret-token\nemail=dev@example.com\n# keep me\n"
let replacedNpmrc = NPMRCManager.replaceRegistryLine(in: originalNpmrc, with: "https://registry.npmjs.org/")
check(replacedNpmrc.contains("registry=https://registry.npmjs.org/\n"), "替换 registry 行")
check(!replacedNpmrc.contains("npmmirror"), "旧 registry 被去除")
check(replacedNpmrc.contains("//registry.npmjs.org/:_authToken=supersecret-token"), "authToken 行原样保留")
check(replacedNpmrc.contains("email=dev@example.com") && replacedNpmrc.contains("# keep me"), "其他配置与注释原样保留")
checkEqual(NPMRCManager.parseRegistry(from: replacedNpmrc), "https://registry.npmjs.org/", "替换后可解析")

let duplicateNpmrc = "registry=https://a.example/\nfoo=1\nregistry=https://b.example/\nregistry=https://c.example/\n"
let deduped = NPMRCManager.replaceRegistryLine(in: duplicateNpmrc, with: "https://registry.npmjs.org/")
checkEqual(deduped, "registry=https://registry.npmjs.org/\nfoo=1\n", "去除重复 registry 行并保留其余行")

checkEqual(NPMRCManager.replaceRegistryLine(in: "foo=1", with: "https://registry.npmjs.org/"), "foo=1\nregistry=https://registry.npmjs.org/\n", "无 registry 行时追加并补换行")
checkEqual(NPMRCManager.replaceRegistryLine(in: "", with: "https://registry.npmjs.org/"), "registry=https://registry.npmjs.org/\n", "空文件写入 registry 行")
checkEqual(NPMRCManager.replaceRegistryLine(in: "foo=1\n", with: "https://registry.npmjs.org/"), "foo=1\nregistry=https://registry.npmjs.org/\n", "已有换行结尾时直接追加")

suite("NPMRCManager.updateRegistry（临时目录）")
let npmDir = makeTempDir("npmrc")
defer { removeTempDir(npmDir) }
let npmrcURL = npmDir.appendingPathComponent(".npmrc")
let npmrcOriginal = "registry=https://registry.npmmirror.com/\n//registry.npmjs.org/:_authToken=supersecret-token\nemail=dev@example.com\n"
writeFile(npmrcURL, npmrcOriginal)
try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: npmrcURL.path)

do {
    let result = try NPMRCManager.updateRegistry("https://registry.npmjs.org/", npmrcURL: npmrcURL)
    checkEqual(result.previousURL, "https://registry.npmmirror.com/", "记录旧 registry")
    checkEqual(result.newURL, "https://registry.npmjs.org/", "记录新 registry")
    let backupPath = result.backupPath ?? ""
    check(!backupPath.isEmpty && FileManager.default.fileExists(atPath: backupPath), "生成备份文件")
    checkEqual((try? String(contentsOfFile: backupPath, encoding: .utf8)) ?? "", npmrcOriginal, "备份内容等于原文件")
    let updated = (try? String(contentsOf: npmrcURL, encoding: .utf8)) ?? ""
    check(updated.contains("registry=https://registry.npmjs.org/\n"), "文件内 registry 已更新")
    check(updated.contains("//registry.npmjs.org/:_authToken=supersecret-token"), "authToken 未被改动")
    check(updated.contains("email=dev@example.com"), "email 未被改动")
    checkEqual(NPMRCManager.parseRegistry(from: updated), "https://registry.npmjs.org/", "回读 registry 指向新值")
    let attrs = try? FileManager.default.attributesOfItem(atPath: npmrcURL.path)
    let perms = (attrs?[.posixPermissions] as? NSNumber)?.intValue ?? 0
    check(perms == 0o600, "新 .npmrc 权限为 0600", "实际: \(String(perms, radix: 8))")
    let backupAttrs = try? FileManager.default.attributesOfItem(atPath: backupPath)
    let backupPerms = (backupAttrs?[.posixPermissions] as? NSNumber)?.intValue ?? 0
    check(backupPerms == 0o600, "备份文件权限为 0600", "实际: \(String(backupPerms, radix: 8))")
} catch {
    check(false, "updateRegistry 正常切换不应抛错", "\(error)")
}

let beforeInvalid = (try? String(contentsOf: npmrcURL, encoding: .utf8)) ?? ""
for bad in ["http://insecure.example/", "ftp://example.com/", "https://exa mple.com/", "https://example.com/\nmalicious=1", "", "   "] {
    expectThrows("拒绝非法 registry: \(bad.debugDescription)", RegistryError.self) {
        _ = try NPMRCManager.updateRegistry(bad, npmrcURL: npmrcURL)
    }
}
let afterInvalid = (try? String(contentsOf: npmrcURL, encoding: .utf8)) ?? ""
checkEqual(afterInvalid, beforeInvalid, "非法输入不修改文件")

// 无 registry 行的文件：追加后保留其余配置
let appendURL = npmDir.appendingPathComponent("append.npmrc")
writeFile(appendURL, "//registry.npmjs.org/:_authToken=another-secret\n")
do {
    let result = try NPMRCManager.updateRegistry("https://registry.npmmirror.com/", npmrcURL: appendURL)
    checkEqual(result.previousURL, RegistryPresets.officialURL, "未配置时 previousURL 为官方源")
    let content = (try? String(contentsOf: appendURL, encoding: .utf8)) ?? ""
    check(content.hasPrefix("//registry.npmjs.org/:_authToken=another-secret\nregistry=https://registry.npmmirror.com/\n"), "追加 registry 行并保留原有配置")
} catch {
    check(false, "追加 registry 不应抛错", "\(error)")
}

// 不存在的 .npmrc：创建且不产生备份
let createDir = npmDir.appendingPathComponent("fresh")
try? FileManager.default.createDirectory(at: createDir, withIntermediateDirectories: true)
let createURL = createDir.appendingPathComponent(".npmrc")
do {
    let result = try NPMRCManager.updateRegistry("https://mirrors.cloud.tencent.com/npm/", npmrcURL: createURL)
    check(result.backupPath == nil, "新建文件不产生备份")
    checkEqual((try? String(contentsOf: createURL, encoding: .utf8)) ?? "", "registry=https://mirrors.cloud.tencent.com/npm/\n", "新建文件内容")
} catch {
    check(false, "新建 .npmrc 不应抛错", "\(error)")
}

// MARK: - 6. nvm 别名解析与默认版本

suite("NVMAliasResolver")
let nvmDir = makeTempDir("nvm")
defer { removeTempDir(nvmDir) }
try? FileManager.default.createDirectory(at: nvmDir.appendingPathComponent("versions/node/v22.23.1"), withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: nvmDir.appendingPathComponent("versions/node/v26.15.1"), withIntermediateDirectories: true)
writeFile(nvmDir.appendingPathComponent("alias/default"), "26.15.1")
writeFile(nvmDir.appendingPathComponent("alias/lts/lithium"), "v22.23.1")
writeFile(nvmDir.appendingPathComponent("alias/lts/*"), "lts/lithium")
writeFile(nvmDir.appendingPathComponent("alias/numeric"), "v26.15.1")
writeFile(nvmDir.appendingPathComponent("alias/loop-a"), "loop-b")
writeFile(nvmDir.appendingPathComponent("alias/loop-b"), "loop-a")
writeFile(nvmDir.appendingPathComponent("alias/bad"), "../versions/node/v26.15.1")

checkEqual(NVMAliasResolver.resolve(raw: "26.15.1", nvmDir: nvmDir), "v26.15.1", "数字版本解析")
checkEqual(NVMAliasResolver.resolve(raw: "v22.23.1", nvmDir: nvmDir), "v22.23.1", "带 v 前缀解析")
checkEqual(NVMAliasResolver.resolve(raw: "default", nvmDir: nvmDir), "v26.15.1", "default 别名解析")
checkEqual(NVMAliasResolver.resolve(raw: "lts/*", nvmDir: nvmDir), "v22.23.1", "嵌套 lts/* → lts/lithium 解析")
checkEqual(NVMAliasResolver.resolve(raw: "numeric", nvmDir: nvmDir), "v26.15.1", "自定义别名解析")
check(NVMAliasResolver.resolve(raw: "loop-a", nvmDir: nvmDir) == nil, "别名循环返回 nil")
check(NVMAliasResolver.resolve(raw: "bad", nvmDir: nvmDir) == nil, "路径穿越别名返回 nil")
check(NVMAliasResolver.resolve(raw: "../secret", nvmDir: nvmDir) == nil, "原始输入路径穿越返回 nil")
check(NVMAliasResolver.resolve(raw: "", nvmDir: nvmDir) == nil, "空别名返回 nil")

suite("NVMDefaultManager（临时目录）")
do {
    let result = try NVMDefaultManager.setDefault(version: "22.23.1", nvmDir: nvmDir)
    checkEqual(result.previousRaw, "26.15.1", "记录旧默认值")
    checkEqual(result.newRaw, "22.23.1", "写入不带 v 的版本号")
    checkEqual((try? String(contentsOfFile: NVMDefaultManager.aliasFilePath(nvmDir: nvmDir), encoding: .utf8)) ?? "", "22.23.1", "alias/default 内容")
    checkEqual((try? String(contentsOfFile: result.backupPath ?? "", encoding: .utf8)) ?? "", "26.15.1", "备份原默认值")
    checkEqual(NVMAliasResolver.resolve(raw: "default", nvmDir: nvmDir), "v22.23.1", "写入后可解析为目标版本")
} catch {
    check(false, "setDefault 正常切换不应抛错", "\(error)")
}

do {
    let result = try NVMDefaultManager.setDefault(version: "v26.15.1", nvmDir: nvmDir)
    checkEqual(result.newRaw, "26.15.1", "接受 v 前缀输入并规范写入")
    checkEqual(result.previousRaw, "22.23.1", "第二次切换记录旧值")
} catch {
    check(false, "带 v 前缀 setDefault 不应抛错", "\(error)")
}

let defaultBeforeBad = (try? String(contentsOfFile: NVMDefaultManager.aliasFilePath(nvmDir: nvmDir), encoding: .utf8)) ?? ""
expectThrows("拒绝路径穿越版本号", NVMDefaultError.self) {
    _ = try NVMDefaultManager.setDefault(version: "../../etc/passwd", nvmDir: nvmDir)
}
expectThrows("拒绝带 shell 元字符的版本号", NVMDefaultError.self) {
    _ = try NVMDefaultManager.setDefault(version: "26.15.1; rm -rf /", nvmDir: nvmDir)
}
expectThrows("拒绝未安装的版本", NVMDefaultError.self) {
    _ = try NVMDefaultManager.setDefault(version: "26.99.0", nvmDir: nvmDir)
}
let defaultAfterBad = (try? String(contentsOfFile: NVMDefaultManager.aliasFilePath(nvmDir: nvmDir), encoding: .utf8)) ?? ""
checkEqual(defaultAfterBad, defaultBeforeBad, "失败时默认值保持不变")

let emptyNvmDir = makeTempDir("nvm-empty")
defer { removeTempDir(emptyNvmDir) }
try? FileManager.default.createDirectory(at: emptyNvmDir.appendingPathComponent("versions/node/v20.1.0"), withIntermediateDirectories: true)
do {
    let result = try NVMDefaultManager.setDefault(version: "20.1.0", nvmDir: emptyNvmDir)
    check(result.previousRaw == nil, "无默认值时 previousRaw 为 nil")
    check(result.backupPath == nil, "无默认值时不产生备份")
    checkEqual((try? String(contentsOfFile: NVMDefaultManager.aliasFilePath(nvmDir: emptyNvmDir), encoding: .utf8)) ?? "", "20.1.0", "首次写入默认版本")
} catch {
    check(false, "首次设置默认版本不应抛错", "\(error)")
}

// MARK: - 7. Node 全局包解析

suite("NodeScanner.parsePackageJSON")
let scopedJSON = """
{"name":"@anthropic-ai/claude-code","version":"2.1.357","description":"Claude  Code\\n  CLI tool","bin":{"claude":"cli.js","mcp":"mcp.js"}}
"""
if let parsed = NodeScanner.parsePackageJSON(scopedJSON.data(using: .utf8)!) {
    checkEqual(parsed.name, "@anthropic-ai/claude-code", "scope 包名完整保留")
    checkEqual(parsed.version, "2.1.357", "版本解析")
    checkEqual(parsed.binCommands, ["claude", "mcp"], "bin 字典命令排序")
    checkEqual(parsed.summary, "Claude Code CLI tool", "描述折叠空白")
} else {
    check(false, "scope 包 JSON 解析失败")
}

let stringBinJSON = """
{"name":"@deepseek-ai/dsh","version":"0.3.0-rc.4","bin":"bin/dsh.js"}
"""
if let parsed = NodeScanner.parsePackageJSON(stringBinJSON.data(using: .utf8)!) {
    checkEqual(parsed.binCommands, ["dsh"], "bin 为字符串时回退包名末段")
    check(parsed.summary == nil, "无描述时 summary 为 nil")
} else {
    check(false, "字符串 bin JSON 解析失败")
}

check(NodeScanner.parsePackageJSON("{\"name\":\"x\"}".data(using: .utf8)!) == nil, "缺少 version 返回 nil")
check(NodeScanner.parsePackageJSON("not json".data(using: .utf8)!) == nil, "非法 JSON 返回 nil")
check(NodeScanner.parsePackageJSON("{\"version\":\"1.0.0\"}".data(using: .utf8)!) == nil, "缺少 name 返回 nil")

let longDesc = String(repeating: "a", count: 300)
let longJSON = "{\"name\":\"longpkg\",\"version\":\"1.0.0\",\"description\":\"\(longDesc)\"}"
if let parsed = NodeScanner.parsePackageJSON(longJSON.data(using: .utf8)!) {
    checkEqual(parsed.summary?.count ?? -1, 180, "超长描述截断为 180 字符")
    check(parsed.summary?.hasSuffix("...") == true, "截断描述以 ... 结尾")
} else {
    check(false, "长描述 JSON 解析失败")
}

checkEqual(NodeGlobalPackage(name: "@scope/pkg", version: "1.0.0").shortName, "pkg", "NodeGlobalPackage.shortName 去 scope")
checkEqual(NodeGlobalPackage(name: "pnpm", version: "11.0.0").shortName, "pnpm", "NodeGlobalPackage.shortName 普通包")

// 目录读取：真实文件路径
let pkgDir = makeTempDir("pkg")
defer { removeTempDir(pkgDir) }
writeFile(pkgDir.appendingPathComponent("package.json"), "{\"name\":\"demo-cli\",\"version\":\"1.2.3\",\"bin\":{\"demo\":\"./index.js\"}}")
if let parsed = NodeScanner.readPackage(at: pkgDir) {
    checkEqual(parsed.version, "1.2.3", "readPackage 读取 package.json")
    checkEqual(parsed.binCommands, ["demo"], "readPackage 解析 bin")
} else {
    check(false, "readPackage 应能读取临时目录中的包")
}
check(NodeScanner.readPackage(at: pkgDir.appendingPathComponent("missing")) == nil, "readPackage 缺失目录返回 nil")

// MARK: - 7b. fnm 扫描、管理器选择与默认版本

suite("NodeManagerInfo 选择")
let activeFNMVersion = NodeVersion(version: "v26.15.1", path: "/tmp/fnm/node-versions/v26.15.1/installation", binPath: "/tmp/fnm/node-versions/v26.15.1/installation/bin", isActive: true)
let idleNVMInfo = NVMInfo(isInstalled: true, nvmDir: "/tmp/nvm", versions: [NodeVersion(version: "v22.23.1", path: "/tmp/nvm/versions/node/v22.23.1", binPath: "/tmp/nvm/versions/node/v22.23.1/bin")])
let idleFNMInfo = FNMInfo(isInstalled: true, fnmDir: "/tmp/fnm", versions: [NodeVersion(version: "v22.23.1", path: "/tmp/fnm/node-versions/v22.23.1/installation", binPath: "/tmp/fnm/node-versions/v22.23.1/installation/bin")])
checkEqual(NodeManagerInfo.resolve(nvm: NVMInfo(isInstalled: false, nvmDir: "/tmp/nvm"), fnm: FNMInfo(isInstalled: true, fnmDir: "/tmp/fnm", versions: [activeFNMVersion])).kind, .fnm, "仅安装 fnm 时选择 fnm")
checkEqual(NodeManagerInfo.resolve(nvm: idleNVMInfo, fnm: FNMInfo(isInstalled: false, fnmDir: "/tmp/fnm")).kind, .nvm, "仅安装 nvm 时选择 nvm")
checkEqual(NodeManagerInfo.resolve(nvm: idleNVMInfo, fnm: idleFNMInfo).kind, .nvm, "两者都安装且无生效版本时保持 nvm")
checkEqual(NodeManagerInfo.resolve(nvm: idleNVMInfo, fnm: FNMInfo(isInstalled: true, fnmDir: "/tmp/fnm", versions: [activeFNMVersion])).kind, .fnm, "两者都安装且 PATH 生效 fnm 版本时选择 fnm")
checkEqual(NodeManagerInfo.resolve(nvm: NVMInfo(isInstalled: false, nvmDir: "/tmp/nvm"), fnm: nil).kind, .nvm, "都未安装时回退 nvm 空视图")

suite("NodeScanner.scanFNM（临时目录）")
let fnmScanRoot = makeTempDir("fnm-scan")
defer { removeTempDir(fnmScanRoot) }
let fnmV22Install = fnmScanRoot.appendingPathComponent("node-versions/v22.23.1/installation", isDirectory: true)
let fnmV26Install = fnmScanRoot.appendingPathComponent("node-versions/v26.15.1/installation", isDirectory: true)
try? FileManager.default.createDirectory(at: fnmV22Install.appendingPathComponent("bin"), withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: fnmV26Install.appendingPathComponent("bin"), withIntermediateDirectories: true)
writeExecutable(fnmV22Install.appendingPathComponent("bin/node"), "#!/bin/sh\nexit 0\n")
writeExecutable(fnmV26Install.appendingPathComponent("bin/node"), "#!/bin/sh\nexit 0\n")
writeFile(fnmV22Install.appendingPathComponent("lib/node_modules/nrm/package.json"), "{\"name\":\"nrm\",\"version\":\"2.1.0\",\"bin\":{\"nrm\":\"./index.js\"}}")
writeFile(fnmV26Install.appendingPathComponent("lib/node_modules/@scope/demo/package.json"), "{\"name\":\"@scope/demo\",\"version\":\"1.0.0\",\"bin\":{\"demo\":\"./cli.js\"}}")
try? FileManager.default.createDirectory(at: fnmScanRoot.appendingPathComponent("aliases"), withIntermediateDirectories: true)
try? FileManager.default.createSymbolicLink(
    atPath: fnmScanRoot.appendingPathComponent("aliases/default").path,
    withDestinationPath: fnmV22Install.path
)
let fnmPathDir = makeTempDir("fnm-path")
defer { removeTempDir(fnmPathDir) }
try? FileManager.default.createSymbolicLink(
    atPath: fnmPathDir.appendingPathComponent("node").path,
    withDestinationPath: fnmV26Install.appendingPathComponent("bin/node").path
)
let fnmScanned = NodeScanner.scanFNM(fnmDir: fnmScanRoot, fnmExecutablePath: "/opt/homebrew/bin/fnm", pathEntries: [fnmPathDir.path])
check(fnmScanned.isInstalled, "scanFNM 识别已安装")
checkEqual(fnmScanned.fnmDir, fnmScanRoot.path, "scanFNM 记录 fnm 目录")
checkEqual(fnmScanned.fnmExecutablePath, "/opt/homebrew/bin/fnm", "scanFNM 记录 fnm 可执行文件")
checkEqual(fnmScanned.defaultAliasRaw, "v22.23.1", "scanFNM 解析 aliases/default 符号链接")
checkEqual(fnmScanned.defaultVersion, "v22.23.1", "scanFNM 默认版本")
checkEqual(fnmScanned.defaultAliasPath, fnmScanRoot.appendingPathComponent("aliases/default").path, "scanFNM 别名路径")
check(fnmScanned.aliasError == nil, "scanFNM 正常别名无错误")
checkEqual(fnmScanned.versions.map(\.version), ["v26.15.1", "v22.23.1"], "scanFNM 按版本降序")
if let v22 = fnmScanned.versions.first(where: { $0.version == "v22.23.1" }),
   let v26 = fnmScanned.versions.first(where: { $0.version == "v26.15.1" }) {
    check(v22.isDefault && !v22.isActive, "fnm 默认版本标记正确")
    check(v26.isActive && !v26.isDefault, "fnm 当前生效版本标记正确")
    checkEqual(v22.path, fnmV22Install.path, "fnm 版本 path 指向 installation")
    checkEqual(v22.binPath, fnmV22Install.appendingPathComponent("bin").path, "fnm 版本 binPath")
    checkEqual(v22.globalPackages.map(\.name), ["nrm"], "fnm 版本全局包扫描")
    checkEqual(v26.globalPackages.map(\.name), ["@scope/demo"], "fnm 版本作用域全局包扫描")
} else {
    check(false, "scanFNM 应返回 v22 与 v26 两个版本")
}
check(fnmScanned.activeVersion == "v26.15.1", "scanFNM activeVersion 派生")

let emptyFnmRoot = makeTempDir("fnm-empty-install")
defer { removeTempDir(emptyFnmRoot) }
let emptyFnmScanned = NodeScanner.scanFNM(fnmDir: emptyFnmRoot, fnmExecutablePath: "/opt/homebrew/bin/fnm", pathEntries: [])
check(emptyFnmScanned.isInstalled, "仅有 fnm 可执行文件时视为已安装")
check(emptyFnmScanned.versions.isEmpty, "空 fnm 目录无版本")
check(emptyFnmScanned.defaultAliasRaw == nil && emptyFnmScanned.aliasError == nil, "空 fnm 目录无默认别名错误")

let brokenFnmRoot = makeTempDir("fnm-broken-alias")
defer { removeTempDir(brokenFnmRoot) }
try? FileManager.default.createDirectory(at: brokenFnmRoot.appendingPathComponent("node-versions/v20.1.0/installation"), withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: brokenFnmRoot.appendingPathComponent("aliases"), withIntermediateDirectories: true)
try? FileManager.default.createSymbolicLink(
    atPath: brokenFnmRoot.appendingPathComponent("aliases/default").path,
    withDestinationPath: "../missing-target"
)
let brokenFnmScanned = NodeScanner.scanFNM(fnmDir: brokenFnmRoot, fnmExecutablePath: "/opt/homebrew/bin/fnm", pathEntries: [])
check(brokenFnmScanned.defaultVersion == nil, "无效 fnm 别名不产生默认版本")
check(brokenFnmScanned.aliasError?.contains("无法解析") == true, "无效 fnm 别名记录 aliasError")

suite("EnvironmentScanner FNM_DIR 解析")
let customShellFnmDir = EnvironmentScanner.resolvedFnmDir(
    home: URL(fileURLWithPath: "/Users/tester"),
    shellFnmDir: "/tmp/envsight-custom-fnm"
)
checkEqual(customShellFnmDir.path, "/tmp/envsight-custom-fnm", "登录 shell 导出的 FNM_DIR 优先于默认目录")
let blankShellFnmDir = EnvironmentScanner.resolvedFnmDir(
    home: URL(fileURLWithPath: "/Users/tester"),
    shellFnmDir: "   "
)
check(!blankShellFnmDir.path.isEmpty, "空白 shell FNM_DIR 不会产生空路径")

suite("FNMDefaultManager（临时目录）")
let fnmMgrRoot = makeTempDir("fnm-default")
defer { removeTempDir(fnmMgrRoot) }
let fnmMgrV22 = fnmMgrRoot.appendingPathComponent("node-versions/v22.23.1/installation", isDirectory: true)
let fnmMgrV26 = fnmMgrRoot.appendingPathComponent("node-versions/v26.15.1/installation", isDirectory: true)
try? FileManager.default.createDirectory(at: fnmMgrV22, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: fnmMgrV26, withIntermediateDirectories: true)
do {
    let result = try FNMDefaultManager.setDefault(version: "22.23.1", fnmDir: fnmMgrRoot)
    check(result.previousRaw == nil, "fnm 首次设置 previousRaw 为 nil")
    check(result.backupPath == nil, "fnm 首次设置不产生备份")
    checkEqual(result.newRaw, "v22.23.1", "fnm newRaw 归一化")
    checkEqual(result.defaultAliasPath, fnmMgrRoot.appendingPathComponent("aliases/default").path, "fnm 默认别名路径")
    let dest = (try? FileManager.default.destinationOfSymbolicLink(atPath: FNMDefaultManager.aliasFilePath(fnmDir: fnmMgrRoot))) ?? ""
    checkEqual(URL(fileURLWithPath: dest).standardizedFileURL.path, fnmMgrV22.standardizedFileURL.path, "fnm aliases/default 指向目标 installation")
} catch {
    check(false, "FNMDefaultManager 首次设置不应抛错", "\(error)")
}
do {
    let result = try FNMDefaultManager.setDefault(version: "v26.15.1", fnmDir: fnmMgrRoot)
    checkEqual(URL(fileURLWithPath: result.previousRaw ?? "").standardizedFileURL.path, fnmMgrV22.standardizedFileURL.path, "fnm 第二次切换记录旧链接")
    check(result.backupPath != nil && FileManager.default.fileExists(atPath: result.backupPath ?? ""), "fnm 切换生成备份符号链接")
    let expectedBackupPath = fnmMgrRoot.appendingPathComponent(".envsight/default.envsight.bak").path
    checkEqual(result.backupPath, expectedBackupPath, "fnm 备份路径位于 .envsight 而非 aliases")
    checkEqual(FNMDefaultManager.backupFilePath(fnmDir: fnmMgrRoot), expectedBackupPath, "fnm backupFilePath 返回 .envsight 路径")
    let backupDest = (try? FileManager.default.destinationOfSymbolicLink(atPath: result.backupPath ?? "")) ?? ""
    checkEqual(URL(fileURLWithPath: backupDest).standardizedFileURL.path, fnmMgrV22.standardizedFileURL.path, "fnm 备份保留原链接目标")
    let dest = (try? FileManager.default.destinationOfSymbolicLink(atPath: FNMDefaultManager.aliasFilePath(fnmDir: fnmMgrRoot))) ?? ""
    checkEqual(URL(fileURLWithPath: dest).standardizedFileURL.path, fnmMgrV26.standardizedFileURL.path, "fnm 默认版本切到 v26")

    // 模拟 fnm 卸载旧版本时清理 aliases/ 下指向旧版本的别名：备份位于 .envsight，应不受影响。
    let fnmAliasesDir = fnmMgrRoot.appendingPathComponent("aliases")
    let customAlias = fnmAliasesDir.appendingPathComponent("my-alias")
    try? FileManager.default.createSymbolicLink(atPath: customAlias.path, withDestinationPath: fnmMgrV22.path)
    if let aliasNames = try? FileManager.default.contentsOfDirectory(atPath: fnmAliasesDir.path) {
        for name in aliasNames where name != "default" {
            try? FileManager.default.removeItem(at: fnmAliasesDir.appendingPathComponent(name))
        }
    }
    check(!FileManager.default.fileExists(atPath: customAlias.path), "模拟 fnm 卸载会清理 aliases 下的自定义别名")
    check(FileManager.default.fileExists(atPath: expectedBackupPath), "fnm 备份不随 aliases 清理或卸载旧版本消失")
} catch {
    check(false, "FNMDefaultManager 第二次切换不应抛错", "\(error)")
}
let fnmDefaultBeforeBad = (try? FileManager.default.destinationOfSymbolicLink(atPath: FNMDefaultManager.aliasFilePath(fnmDir: fnmMgrRoot))) ?? ""
expectThrows("fnm 拒绝路径穿越版本号", FNMDefaultError.self) {
    _ = try FNMDefaultManager.setDefault(version: "../../etc/passwd", fnmDir: fnmMgrRoot)
}
expectThrows("fnm 拒绝带 shell 元字符的版本号", FNMDefaultError.self) {
    _ = try FNMDefaultManager.setDefault(version: "26.15.1; rm -rf /", fnmDir: fnmMgrRoot)
}
expectThrows("fnm 拒绝未安装的版本", FNMDefaultError.self) {
    _ = try FNMDefaultManager.setDefault(version: "26.99.0", fnmDir: fnmMgrRoot)
}
let fnmDefaultAfterBad = (try? FileManager.default.destinationOfSymbolicLink(atPath: FNMDefaultManager.aliasFilePath(fnmDir: fnmMgrRoot))) ?? ""
checkEqual(fnmDefaultAfterBad, fnmDefaultBeforeBad, "fnm 设置失败时默认链接保持不变")
let fnmDefaultScan = NodeScanner.scanFNM(fnmDir: fnmMgrRoot, fnmExecutablePath: "/opt/homebrew/bin/fnm", pathEntries: [])
checkEqual(fnmDefaultScan.defaultVersion, "v26.15.1", "FNMDefaultManager 写入后可被 scanFNM 解析")
check(fnmDefaultScan.versions.first(where: { $0.version == "v26.15.1" })?.isDefault == true, "FNMDefaultManager 写入后默认版本标记")

let fnmGuardRoot = makeTempDir("fnm-default-guard")
defer { removeTempDir(fnmGuardRoot) }
let fnmGuardV22 = fnmGuardRoot.appendingPathComponent("node-versions/v22.23.1/installation", isDirectory: true)
let fnmGuardV26 = fnmGuardRoot.appendingPathComponent("node-versions/v26.15.1/installation", isDirectory: true)
try? FileManager.default.createDirectory(at: fnmGuardV22, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: fnmGuardV26, withIntermediateDirectories: true)
let fnmGuardAliases = fnmGuardRoot.appendingPathComponent("aliases")
let fnmGuardDefaultDir = fnmGuardAliases.appendingPathComponent("default")
let fnmGuardAliaSentinel = fnmGuardDefaultDir.appendingPathComponent("keep.txt")
try? FileManager.default.createDirectory(at: fnmGuardDefaultDir, withIntermediateDirectories: true)
writeFile(fnmGuardAliaSentinel, "keep")
expectThrows("fnm 拒绝覆盖目录型 aliases/default", FNMDefaultError.self) {
    _ = try FNMDefaultManager.setDefault(version: "22.23.1", fnmDir: fnmGuardRoot)
}
check(FileManager.default.fileExists(atPath: fnmGuardAliaSentinel.path), "目录型 aliases/default 未被递归删除")

let fnmBackupGuardRoot = makeTempDir("fnm-backup-guard")
defer { removeTempDir(fnmBackupGuardRoot) }
let fnmBackupGuardV22 = fnmBackupGuardRoot.appendingPathComponent("node-versions/v22.23.1/installation", isDirectory: true)
let fnmBackupGuardV26 = fnmBackupGuardRoot.appendingPathComponent("node-versions/v26.15.1/installation", isDirectory: true)
try? FileManager.default.createDirectory(at: fnmBackupGuardV22, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: fnmBackupGuardV26, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: fnmBackupGuardRoot.appendingPathComponent("aliases"), withIntermediateDirectories: true)
try? FileManager.default.createSymbolicLink(
    atPath: fnmBackupGuardRoot.appendingPathComponent("aliases/default").path,
    withDestinationPath: fnmBackupGuardV22.path
)
let fnmBackupGuardDir = fnmBackupGuardRoot.appendingPathComponent(".envsight/default.envsight.bak", isDirectory: true)
let fnmBackupGuardSentinel = fnmBackupGuardDir.appendingPathComponent("keep.txt")
try? FileManager.default.createDirectory(at: fnmBackupGuardDir, withIntermediateDirectories: true)
writeFile(fnmBackupGuardSentinel, "keep")
expectThrows("fnm 拒绝覆盖目录型备份文件", FNMDefaultError.self) {
    _ = try FNMDefaultManager.setDefault(version: "26.15.1", fnmDir: fnmBackupGuardRoot)
}
let fnmBackupGuardAfter = (try? FileManager.default.destinationOfSymbolicLink(atPath: fnmBackupGuardRoot.appendingPathComponent("aliases/default").path)) ?? ""
checkEqual(URL(fileURLWithPath: fnmBackupGuardAfter).standardizedFileURL.path, fnmBackupGuardV22.standardizedFileURL.path, "备份文件为目录时默认链接保持不变")
check(FileManager.default.fileExists(atPath: fnmBackupGuardSentinel.path), "目录型备份文件未被递归删除")

// MARK: - 8. Homebrew 解析

suite("BrewPathParser / HomebrewScanner JSON 解析")
checkEqual(BrewPathParser.formulaAndVersion(fromRealPath: "/opt/homebrew/Cellar/nginx/1.29.0/bin/nginx")?.formula, "nginx", "Cellar formula 解析")
checkEqual(BrewPathParser.formulaAndVersion(fromRealPath: "/opt/homebrew/Cellar/nginx/1.29.0/bin/nginx")?.version, "1.29.0", "Cellar version 解析")
checkEqual(BrewPathParser.formulaAndVersion(fromRealPath: "/opt/homebrew/Cellar/tomcat@8/8.5.100/libexec/bin/catalina.sh")?.formula, "tomcat@8", "带 @ 的 formula 解析")
check(BrewPathParser.formulaAndVersion(fromRealPath: "/opt/homebrew/bin/node") == nil, "非 Cellar 路径返回 nil")
check(BrewPathParser.formulaAndVersion(fromRealPath: "/usr/local/Cellar/redis/7.2.4/bin/redis-server")?.formula == "redis", "Intel 前缀 Cellar 解析")

let brewInfoJSON = """
{"formulae":[
  {"name":"nginx","desc":"HTTP(S) server, reverse proxy","homepage":"https://nginx.org","versions":{"stable":"1.29.1"},"installed":[{"version":"1.29.0","installed_on_request":true}],"outdated":true},
  {"name":"openssl@3","desc":null,"versions":{"stable":"3.5.1"},"installed":[{"version":"3.5.0","installed_on_request":false,"installed_as_dependency":true}],"outdated":false},
  {"name":"never-installed","installed":[]}
]}
"""
let infoRecords = HomebrewScanner.parseInfoJSON(brewInfoJSON.data(using: .utf8)!)
checkEqual(infoRecords.count, 2, "parseInfoJSON 跳过未安装 formula")
if infoRecords.count == 2 {
    checkEqual(infoRecords[0].name, "nginx", "formula 名称")
    checkEqual(infoRecords[0].installedVersions, ["1.29.0"], "安装版本")
    checkEqual(infoRecords[0].primaryVersion, "1.29.0", "primaryVersion 取最后一项")
    check(infoRecords[0].installedOnRequest, "显式安装标记 installed_on_request")
    check(infoRecords[0].outdated && infoRecords[0].latestVersion == "1.29.1", "可更新与最新版本")
    checkEqual(infoRecords[0].desc, "HTTP(S) server, reverse proxy", "描述解析")
    check(!infoRecords[1].installedOnRequest, "依赖安装不算显式安装")
    check(!infoRecords[1].outdated && infoRecords[1].latestVersion == nil, "非 outdated 无 latestVersion")
    check(infoRecords[1].desc == nil, "null 描述安全处理")
}
check(HomebrewScanner.parseInfoJSON("{\"formulae\":\"bad\"}".data(using: .utf8)!).isEmpty, "非法 info JSON 返回空数组")

let servicesJSON = """
[
  {"name":"nginx","status":"started","running":true,"loaded":true,"pid":1414,"user":"chenpan","file":"/Users/chenpan/Library/LaunchAgents/homebrew.mxcl.nginx.plist","registered":true,"command":"/opt/homebrew/opt/nginx/bin/nginx -g daemon off;","log_path":"/opt/homebrew/var/log/nginx/access.log","error_log_path":"/opt/homebrew/var/log/nginx/error.log","exit_code":0},
  {"name":"redis","status":"none","running":false,"registered":false},
  {"name":"tomcat@8","status":"error","running":false,"registered":true,"exit_code":1}
]
"""
if let services = HomebrewScanner.parseServicesJSON(servicesJSON.data(using: .utf8)!) {
    checkEqual(services.count, 3, "parseServicesJSON 条目数")
    if services.count == 3 {
        let nginx = services[0]
        check(nginx.isRunning && nginx.isRegistered, "nginx 运行并登记")
        checkEqual(nginx.pid, 1414, "nginx PID")
        checkEqual(nginx.user, "chenpan", "nginx 用户")
        checkEqual(nginx.plistPath, "/Users/chenpan/Library/LaunchAgents/homebrew.mxcl.nginx.plist", "plist 路径")
        checkEqual(nginx.command, "/opt/homebrew/opt/nginx/bin/nginx -g daemon off;", "启动命令")
        checkEqual(nginx.logPath, "/opt/homebrew/var/log/nginx/access.log", "日志路径")
        checkEqual(nginx.errorLogPath, "/opt/homebrew/var/log/nginx/error.log", "错误日志路径")
        checkEqual(nginx.displayName, "nginx", "displayName 默认等于 name")
        checkEqual(nginx.statusTitle, "运行中", "运行中状态文案")
        check(!nginx.hasIssue, "运行中且退出码 0 无异常")

        let redis = services[1]
        check(!redis.isRunning && !redis.isRegistered, "redis 未运行未登记")
        checkEqual(redis.statusTitle, "未启动", "未启动状态文案")
        check(!redis.hasIssue, "未启动且未登记不算异常")

        let tomcat = services[2]
        check(!tomcat.isRunning && tomcat.isRegistered, "tomcat 已登记但未运行")
        checkEqual(tomcat.statusTitle, "异常", "error 状态文案")
        check(tomcat.hasIssue, "error 状态 hasIssue 为 true")
        checkEqual(tomcat.exitCode, 1, "退出码解析")
    }
} else {
    check(false, "services JSON 解析返回 nil")
}
check(HomebrewScanner.parseServicesJSON("not json".data(using: .utf8)!) == nil, "非法 services JSON 返回 nil")

suite("ServiceInfo 状态语义")
check(ServiceInfo(name: "a", statusRaw: "scheduled", isRunning: true).statusTitle == "已计划", "scheduled 状态文案")
check(ServiceInfo(name: "a", statusRaw: "stopped", isRunning: false, isRegistered: true).hasIssue, "已登记但停止视为需留意")
check(!ServiceInfo(name: "a", statusRaw: "stopped", isRunning: false, isRegistered: false).hasIssue, "未登记且停止不视为异常")
check(ServiceInfo(name: "a", statusRaw: "started", isRunning: false, exitCode: 2).hasIssue, "非零退出码且未运行视为异常")
check(!ServiceInfo(name: "a", statusRaw: "started", isRunning: true, exitCode: 2).hasIssue, "运行中不因历史退出码报异常")

// MARK: - 9. 服务操作校验与执行器（假 brew，不触碰真实服务）

suite("EnvironmentActions")
for valid in ["nginx", "redis", "tomcat@8", "mysql@8.4", "a_b-c.d+e"] {
    check(EnvironmentActions.isValidFormula(valid), "合法 formula: \(valid)")
}
for invalid in ["", "nginx; rm -rf /", "nginx && echo hi", "-evil", "a b", "foo/bar", "foo..bar", "nginx$(whoami)", String(repeating: "a", count: 129), ".hidden"] {
    check(!EnvironmentActions.isValidFormula(invalid), "非法 formula 被拒绝: \(invalid.prefix(30))")
}

expectThrows("非法 formula 不执行命令", ServiceActionError.self) {
    _ = try EnvironmentActions.runServiceAction(.restart, formula: "nginx; rm -rf /", brewPath: "/opt/homebrew/bin/brew")
}
expectThrows("brew 不可用时报错", ServiceActionError.self) {
    _ = try EnvironmentActions.runServiceAction(.start, formula: "nginx", brewPath: "/tmp/envsight-no-such-brew-\(UUID().uuidString)")
}

let fakeBrewDir = makeTempDir("fake-brew")
defer { removeTempDir(fakeBrewDir) }
let argsFile = fakeBrewDir.appendingPathComponent("args.txt")
let fakeBrew = fakeBrewDir.appendingPathComponent("brew")
let fakeScript = """
#!/bin/sh
printf '%s\\n' "$@" > "\(argsFile.path)"
echo "Successfully restarted tomcat@8"
"""
writeFile(fakeBrew, fakeScript)
try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fakeBrew.path)
do {
    let result = try EnvironmentActions.runServiceAction(.restart, formula: "tomcat@8", brewPath: fakeBrew.path)
    check(result.success, "假 brew 执行成功")
    checkEqual(result.status, 0, "退出码为 0")
    let lines = ((try? String(contentsOf: argsFile, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    checkEqual(lines, ["services", "restart", "tomcat@8"], "参数精确为 services restart tomcat@8（无 shell 拼接）")
    check(result.summary.contains("Successfully restarted"), "summary 取首行输出")
} catch {
    check(false, "假 brew 执行不应抛错", "\(error)")
}
checkEqual(ServiceAction.start.title, "启动服务", "ServiceAction 中文标题")
checkEqual(ServiceAction.start.brewSubcommand, "start", "ServiceAction 子命令")

// MARK: - 10. 版本探测

suite("VersionProbe.firstVersion")
checkEqual(VersionProbe.firstVersion(in: "uv 0.9.5 (abc123)"), "0.9.5", "提取 uv 版本")
checkEqual(VersionProbe.firstVersion(in: "nginx version: nginx/1.29.0"), "1.29.0", "提取 nginx 版本")
checkEqual(VersionProbe.firstVersion(in: "Python 3.12.7"), "3.12.7", "提取 Python 版本")
checkEqual(VersionProbe.firstVersion(in: "v22.23.1"), "22.23.1", "提取 v 前缀版本")
checkEqual(VersionProbe.firstVersion(in: "tool 1.2.3-rc.1 build"), "1.2.3-rc.1", "提取预发布版本")
check(VersionProbe.firstVersion(in: "version unknown") == nil, "无版本号返回 nil")
check(VersionProbe.firstVersion(in: "Copyright 2026") == nil, "整数年份不算版本号")
check(VersionProbe.probe(executable: "/usr/bin/true", arguments: [], timeout: 1.0) == nil, "无版本输出返回 nil")

// MARK: - 11. 操作日志

suite("ActionLogger")
let logDir = makeTempDir("logs")
defer { removeTempDir(logDir) }
let logURL = logDir.appendingPathComponent("actions.log")
ActionLogger.log(action: "set nvm default -> 26.15.1", success: true, detail: "previous=22.23.1", logURL: logURL)
ActionLogger.log(action: "brew services stop nginx", success: false, detail: "line1\nline2\rline3", logURL: logURL)
let logText = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
let logLines = logText.split(separator: "\n")
checkEqual(logLines.count, 2, "日志追加两行")
check(logText.contains("OK  set nvm default -> 26.15.1 :: previous=22.23.1"), "成功日志格式")
check(logText.contains("ERR brew services stop nginx :: line1 | line2 line3"), "失败日志格式与换行清洗")
check(!logText.contains("\r"), "日志不含回车")

let longDetail = String(repeating: "x", count: 1200)
ActionLogger.log(action: "long", success: true, detail: longDetail, logURL: logURL)
let longLogText = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
let longLines = longLogText.split(separator: "\n")
checkEqual(longLines.count, 3, "追加第三行")
check((longLines.last?.count ?? 0) < 1000, "单行 detail 截断到 800 字符以内")

// MARK: - 12. 快照缓存

suite("SnapshotStore")
let snapshotDir = makeTempDir("snapshot")
defer { removeTempDir(snapshotDir) }
let snapshotURL = snapshotDir.appendingPathComponent("nested/snapshot.json")
let sample = makeSampleSnapshot()
do {
    try SnapshotStore.save(sample, to: snapshotURL)
    if let loaded = SnapshotStore.load(from: snapshotURL) {
        checkEqual(loaded.schemaVersion, ScanSnapshot.currentSchemaVersion, "schemaVersion 保持")
        checkEqual(loaded.scannedAt.timeIntervalSince1970, sample.scannedAt.timeIntervalSince1970, "扫描时间往返一致")
        checkEqual(loaded.shellName, "/bin/zsh", "shellName 往返")
        checkEqual(loaded.tools.count, 1, "工具数量往返")
        checkEqual(loaded.tools.first?.name, "Node.js", "工具名称往返")
        checkEqual(loaded.tools.first?.installations.first?.version, "26.15.1", "安装版本往返")
        checkEqual(loaded.services.count, 1, "服务数量往返")
        checkEqual(loaded.services.first?.pid, 1414, "服务 PID 往返")
        checkEqual(loaded.services.first?.statusTitle, "运行中", "服务状态派生属性")
        checkEqual(loaded.nvm.defaultVersion, "v22.23.1", "nvm 字段往返")
        checkEqual(loaded.fnm?.fnmDir, "/Users/tester/.local/share/fnm", "fnm 字段往返")
        checkEqual(loaded.nodeManager.kind, .nvm, "快照 nodeManager 选择 nvm")
        checkEqual(loaded.registry.currentURL, "https://registry.npmmirror.com/", "registry 字段往返")
        checkEqual(loaded.health.count, 1, "health 往返")
        checkEqual(loaded.missingTools.count, 1, "missingTools 往返")
        checkEqual(loaded.warnings, ["示例警告"], "warnings 往返")
        checkEqual(loaded.brewVersion, "5.0.7", "brew 版本往返")
        checkEqual(loaded.customCommandCount, 0, "自定义命令数往返")
        checkEqual(loaded.brewFormulae.count, 1, "brewFormulae 往返")
        checkEqual(loaded.brewFormulae.first?.name, "nginx", "brewFormulae 名称往返")
        checkEqual(loaded.brewFormulae.first?.installedVersions, ["1.29.0"], "brewFormulae 版本往返")
        check(loaded.brewFormulae.first?.outdated == true && loaded.brewFormulae.first?.latestVersion == "1.29.1", "brewFormulae 可更新字段往返")
        checkEqual(ScanSnapshot.currentSchemaVersion, 5, "schemaVersion 已升级到 5")
        checkEqual(loaded.nginx?.projects.count, 1, "nginx 项目字段往返")
        checkEqual(loaded.nginx?.projects.first?.browserURLString, "http://localhost:8080/", "nginx 项目 URL 往返")
        checkEqual(loaded.catalogTools.count, 1, "catalogTools 派生")
        checkEqual(loaded.runningServices.count, 1, "runningServices 派生")
        checkEqual(loaded.warningCount, 1, "warningCount 派生")
        checkEqual(loaded.infoCount, 0, "infoCount 派生")
    } else {
        check(false, "SnapshotStore.load 应能读取已保存快照")
    }
} catch {
    check(false, "SnapshotStore.save 不应抛错", "\(error)")
}

// schemaVersion 不匹配：拒绝加载
let staleURL = snapshotDir.appendingPathComponent("stale.json")
let originalJSON = (try? String(contentsOf: snapshotURL, encoding: .utf8)) ?? ""
if let range = originalJSON.range(of: "\"schemaVersion\":\(ScanSnapshot.currentSchemaVersion)") {
    let stale = originalJSON.replacingCharacters(in: range, with: "\"schemaVersion\":999")
    writeFile(staleURL, stale)
    check(SnapshotStore.load(from: staleURL) == nil, "schemaVersion 不匹配时拒绝加载")
} else {
    check(false, "快照 JSON 中应包含 schemaVersion 字段", originalJSON.prefix(120).description)
}
check(SnapshotStore.load(from: snapshotDir.appendingPathComponent("missing.json")) == nil, "缓存文件不存在返回 nil")
writeFile(staleURL, "{broken json")
check(SnapshotStore.load(from: staleURL) == nil, "损坏缓存文件返回 nil")

// MARK: - 13. 工具模型派生

suite("ToolItem / ToolInstallation")
let installA = ToolInstallation(path: "/usr/local/bin/foo", version: "1.0.0", source: .homebrew, pathIndex: 2)
let installB = ToolInstallation(path: "/opt/homebrew/bin/foo", version: "2.0.0", source: .homebrew, pathIndex: 0, isOutdated: true, latestVersion: "2.1.0")
let installC = ToolInstallation(path: "/Users/x/.local/bin/foo", version: "1.0.0", source: .manual, pathIndex: nil)
let item = ToolItem(id: "foo", name: "Foo", command: "foo", aliases: ["foo-alt"], category: .devTool, summary: "演示工具", installCommand: "brew install foo", isCataloged: true, installations: [installA, installB, installC])
checkEqual(item.orderedInstallations.map(\.path), ["/opt/homebrew/bin/foo", "/usr/local/bin/foo", "/Users/x/.local/bin/foo"], "PATH 顺序优先，非 PATH 置后")
checkEqual(item.primaryInstallation?.version, "2.0.0", "主安装取 PATH 中第一个")
check(item.primaryInstallation?.isOnPath == true, "主安装 isOnPath")
check(item.installations.last?.isOnPath == false, "非 PATH 安装 isOnPath 为 false")
checkEqual(item.distinctVersions, ["2.0.0", "1.0.0"], "distinctVersions 去重保序")
checkEqual(item.versionDisplay, "2 个版本", "versionDisplay 多版本")
checkEqual(item.distinctSources, [.homebrew, .manual], "distinctSources 去重保序")
check(item.searchText.contains("foo-alt") && item.searchText.contains("2.0.0") && item.searchText.contains("devtool") || item.searchText.contains("开发工具"), "searchText 覆盖别名与版本")

// MARK: - 14. 安装中心：输入校验

suite("PackageValidator")
checkEqual(PackageValidator.normalizeNodeVersion("26.15.1"), "v26.15.1", "无 v 前缀补全 v")
checkEqual(PackageValidator.normalizeNodeVersion("v26.15.1"), "v26.15.1", "保留已有 v 前缀")
checkEqual(PackageValidator.normalizeNodeVersion("v26.15.1-rc.1"), "v26.15.1-rc.1", "允许预发布版本号")
for bad in ["", "26.15", "v26", "26", "v26.15.1; rm -rf /", "../26.15.1", "v26.15.1 ", " 26.15.1", "26.15.1.2", "v26.15.1-", "v26.15.1+meta", "v26..15.1"] {
    check(PackageValidator.normalizeNodeVersion(bad) == nil, "拒绝非法 Node 版本：\(bad)")
}
for good in ["nrm", "@angular/cli", "create-next-app", "foo_bar.baz", "@scope/pkg-name", "JSONStream", "@antfu/ni"] {
    check(PackageValidator.isValidNpmPackageName(good), "合法 npm 包名：\(good)")
}
for bad in ["", "-g", "--force", "foo bar", "foo/bar", "../x", "@scope", "@scope/", "@scope/name/extra", "foo;rm", "foo@1.0.0", "foo..bar", ".hidden", "@scope/.hidden", "foo`whoami`"] {
    check(!PackageValidator.isValidNpmPackageName(bad), "拒绝非法 npm 包名：\(bad)")
}
for good in ["latest", "next", "1.2.3", "1.2.3-rc.1", "v2", "beta"] {
    check(PackageValidator.isValidNpmVersionSelector(good), "合法 npm 版本选择器：\(good)")
}
for bad in ["", "-g", "latest; rm", "foo bar", "../latest", "latest@1", "a/b", "1..2"] {
    check(!PackageValidator.isValidNpmVersionSelector(bad), "拒绝非法 npm 版本选择器：\(bad)")
}
checkEqual(PackageValidator.npmInstallSpec(name: "nrm"), "nrm@latest", "npmInstallSpec 默认 latest")
checkEqual(PackageValidator.npmInstallSpec(name: "@angular/cli", versionSelector: "next"), "@angular/cli@next", "npmInstallSpec 支持 scope 与选择器")
check(PackageValidator.npmInstallSpec(name: "-g") == nil, "npmInstallSpec 拒绝非法包名")
check(PackageValidator.npmInstallSpec(name: "nrm", versionSelector: "latest; rm") == nil, "npmInstallSpec 拒绝非法选择器")
for good in ["eslint plugin", "@nestjs/cli", "中文搜索", "node-fetch"] {
    check(PackageValidator.isValidNpmSearchQuery(good), "合法 npm 搜索词：\(good)")
}
for bad in ["", "   ", "foo;rm", "`whoami`", "foo\nbar", String(repeating: "a", count: 81)] {
    check(!PackageValidator.isValidNpmSearchQuery(bad), "拒绝非法 npm 搜索词：\(bad.prefix(20))")
}
for good in ["nvm", "postgresql@17", "tomcat@9", "python@3.13", "node", "a_b-c.d+e"] {
    check(PackageValidator.isValidBrewFormula(good), "合法 Homebrew formula：\(good)")
}
for bad in ["", "--force", "node;rm", "a/b", "../x", "foo bar", "a..b", ".hidden", "@scope/x", "foo`id`"] {
    check(!PackageValidator.isValidBrewFormula(bad), "拒绝非法 Homebrew formula：\(bad)")
}
for good in ["node", "python@3.12", "c++", "k8s"] {
    check(PackageValidator.isValidBrewSearchQuery(good), "合法 brew 搜索词：\(good)")
}
for bad in ["", "-g", "foo bar", "foo;rm", "a/b", "..", "a..b", String(repeating: "a", count: 65)] {
    check(!PackageValidator.isValidBrewSearchQuery(bad), "拒绝非法 brew 搜索词：\(bad.prefix(20))")
}

suite("推荐目录完整性")
checkEqual(NpmRecommendedCatalog.all.count, 30, "npm 推荐目录 30 条")
checkEqual(Set(NpmRecommendedCatalog.all.map(\.name)).count, 30, "npm 推荐包名不重复")
check(NpmRecommendedCatalog.all.allSatisfy { PackageValidator.isValidNpmPackageName($0.name) && !$0.summary.isEmpty && !$0.category.isEmpty }, "npm 推荐包名合法且简介/分类非空")
let npmRecommendedNames = Set(NpmRecommendedCatalog.all.map(\.name))
check(["nrm", "pnpm", "yarn", "@anthropic-ai/claude-code", "@openai/codex", "@google/gemini-cli"].allSatisfy { npmRecommendedNames.contains($0) }, "npm 推荐包含 nrm、主流包管理器与大模型命令")
checkEqual(BrewRecommendedCatalog.all.count, 30, "Homebrew 推荐目录 30 条")
checkEqual(Set(BrewRecommendedCatalog.all.map(\.name)).count, 30, "Homebrew 推荐 formula 不重复")
check(BrewRecommendedCatalog.all.allSatisfy { PackageValidator.isValidBrewFormula($0.name) && !$0.summary.isEmpty && !$0.category.isEmpty }, "Homebrew 推荐 formula 合法且简介/分类非空")
let brewRecommendedNames = Set(BrewRecommendedCatalog.all.map(\.name))
check(["nvm", "node", "nginx", "mysql", "redis", "postgresql@17"].allSatisfy { brewRecommendedNames.contains($0) }, "Homebrew 推荐包含 nvm/nginx/mysql 等常用软件")

// MARK: - 15. 安装中心：命令构造与操作描述

suite("PackageCommandBuilder")
checkEqual(PackageCommandBuilder.nvmArguments(action: .install, version: "v26.15.1"), ["install", "v26.15.1"], "nvm install 参数")
checkEqual(PackageCommandBuilder.nvmArguments(action: .install, version: "26.15.1"), ["install", "v26.15.1"], "nvm install 自动补 v")
checkEqual(PackageCommandBuilder.nvmArguments(action: .uninstall, version: "v22.23.1"), ["uninstall", "v22.23.1"], "nvm uninstall 参数")
check(PackageCommandBuilder.nvmArguments(action: .update, version: "v26.15.1") == nil, "nvm 不支持 update 参数")
check(PackageCommandBuilder.nvmArguments(action: .install, version: "v26.15.1; rm -rf /") == nil, "nvm 拒绝注入版本号")
checkEqual(PackageCommandBuilder.fnmArguments(action: .install, version: "v26.15.1"), ["install", "v26.15.1"], "fnm install 参数")
checkEqual(PackageCommandBuilder.fnmArguments(action: .install, version: "26.15.1"), ["install", "v26.15.1"], "fnm install 自动补 v")
checkEqual(PackageCommandBuilder.fnmArguments(action: .uninstall, version: "v22.23.1"), ["uninstall", "v22.23.1"], "fnm uninstall 参数")
check(PackageCommandBuilder.fnmArguments(action: .update, version: "v26.15.1") == nil, "fnm 不支持 update 参数")
check(PackageCommandBuilder.fnmArguments(action: .install, version: "v26.15.1; rm -rf /") == nil, "fnm 拒绝注入版本号")
checkEqual(PackageCommandBuilder.npmArguments(action: .install, name: "nrm"), ["install", "-g", "nrm@latest"], "npm install 参数")
checkEqual(PackageCommandBuilder.npmArguments(action: .update, name: "@angular/cli", versionSelector: "latest"), ["install", "-g", "@angular/cli@latest"], "npm update 使用 install -g name@version")
checkEqual(PackageCommandBuilder.npmArguments(action: .uninstall, name: "@angular/cli"), ["uninstall", "-g", "@angular/cli"], "npm uninstall 参数")
check(PackageCommandBuilder.npmArguments(action: .uninstall, name: "npm") == nil, "禁止生成卸载 npm 的命令")
check(PackageCommandBuilder.npmArguments(action: .install, name: "--force") == nil, "npm 拒绝选项注入包名")
check(PackageCommandBuilder.npmArguments(action: .install, name: "nrm", versionSelector: "latest; rm") == nil, "npm 拒绝非法版本选择器")
checkEqual(PackageCommandBuilder.brewArguments(action: .install, formula: "jq"), ["install", "jq"], "brew install 参数")
checkEqual(PackageCommandBuilder.brewArguments(action: .update, formula: "postgresql@17"), ["upgrade", "postgresql@17"], "brew update 映射为 upgrade")
checkEqual(PackageCommandBuilder.brewArguments(action: .uninstall, formula: "tomcat@9"), ["uninstall", "tomcat@9"], "brew uninstall 参数")
check(PackageCommandBuilder.brewArguments(action: .install, formula: "jq; rm") == nil, "brew 拒绝非法 formula")

suite("PackageOperation 描述")
let installNpmOp = PackageOperation(action: .install, ecosystem: .npm, name: "nrm", versionSelector: "latest", targetVersion: "2.1.0", targetNodeVersion: "v26.15.1")
checkEqual(installNpmOp.title, "安装 npm 包 nrm", "安装 npm 操作标题")
checkEqual(installNpmOp.confirmTitle, "确认安装", "安装确认标题")
check(!installNpmOp.isDestructive, "安装非破坏性")
checkEqual(installNpmOp.symbol, "arrow.down.circle", "安装图标")
checkEqual(installNpmOp.commandPreview, "npm install -g nrm@latest", "npm 安装命令预览")
checkEqual(installNpmOp.auditLabel, "npm install -g nrm@latest [node v26.15.1]", "npm 审计标签带目标 Node")
let updateNpmOp = PackageOperation(action: .update, ecosystem: .npm, name: "nrm", versionSelector: "latest", installedVersion: "2.0.0", targetVersion: "2.1.0")
checkEqual(updateNpmOp.title, "更新 npm 包 nrm", "更新 npm 操作标题")
checkEqual(updateNpmOp.confirmTitle, "确认更新", "更新确认标题")
checkEqual(updateNpmOp.symbol, "arrow.triangle.2.circlepath", "更新图标")
checkEqual(updateNpmOp.commandPreview, "npm install -g nrm@latest", "npm 更新命令预览")
checkEqual(updateNpmOp.auditLabel, "npm install -g nrm@latest", "无目标 Node 的审计标签")
let uninstallBrewOp = PackageOperation(action: .uninstall, ecosystem: .brew, name: "jq", installedVersion: "1.8.2")
checkEqual(uninstallBrewOp.title, "卸载 Homebrew 软件 jq", "卸载 brew 操作标题")
checkEqual(uninstallBrewOp.confirmTitle, "确认卸载", "卸载确认标题")
check(uninstallBrewOp.isDestructive, "卸载为破坏性操作")
checkEqual(uninstallBrewOp.symbol, "trash", "卸载图标")
checkEqual(uninstallBrewOp.commandPreview, "brew uninstall jq", "brew 卸载命令预览")
let installNodeOp = PackageOperation(action: .install, ecosystem: .nvm, name: "v26.15.1", targetVersion: "v26.15.1")
checkEqual(installNodeOp.title, "安装 Node v26.15.1", "安装 Node 操作标题")
checkEqual(installNodeOp.commandPreview, "nvm install v26.15.1", "Node 安装命令预览")
let uninstallNodeOp = PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v20.20.2")
checkEqual(uninstallNodeOp.commandPreview, "nvm uninstall v20.20.2", "Node 卸载命令预览")
let fnmInstallNodeOp = PackageOperation(action: .install, ecosystem: .nvm, name: "v26.15.1", targetVersion: "v26.15.1", nodeManager: .fnm)
checkEqual(fnmInstallNodeOp.commandPreview, "fnm install v26.15.1", "fnm Node 安装命令预览")
checkEqual(fnmInstallNodeOp.auditLabel, "fnm install v26.15.1", "fnm Node 审计标签")
let fnmUninstallNodeOp = PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v20.20.2", nodeManager: .fnm)
checkEqual(fnmUninstallNodeOp.commandPreview, "fnm uninstall v20.20.2", "fnm Node 卸载命令预览")
if let fnmOpData = try? JSONEncoder().encode(fnmInstallNodeOp),
   let fnmOpDecoded = try? JSONDecoder().decode(PackageOperation.self, from: fnmOpData) {
    checkEqual(fnmOpDecoded.nodeManager, .fnm, "PackageOperation nodeManager Codable 往返")
    checkEqual(fnmOpDecoded, fnmInstallNodeOp, "fnm PackageOperation Codable 往返")
} else {
    check(false, "fnm PackageOperation Codable 往返")
}
checkEqual(PackageEcosystem.npm.title, "npm 全局包", "生态中文标题")
checkEqual(PackageAction.update.title, "更新", "动作中文标题")
if let opData = try? JSONEncoder().encode(installNpmOp),
   let opDecoded = try? JSONDecoder().decode(PackageOperation.self, from: opData) {
    checkEqual(opDecoded, installNpmOp, "PackageOperation Codable 往返")
} else {
    check(false, "PackageOperation Codable 往返")
}

// MARK: - 16. 安装中心：在线目录解析

suite("PackageCatalogService 解析与源回退")
let nodeIndexFixture = #"""
[
 {"version":"v24.24.0","date":"2026-12-07","lts":"Krypton","npm":"11.6.0"},
 {"version":"v27.0.0-alpha.0.5.0","date":"2026-12-23","lts":false,"npm":"12.2.3"},
 {"version":"v26.15.1","date":"2026-12-17","lts":"Lithium","npm":"11.21.3"},
 {"version":"v25.9.0","date":"2026-03-31","lts":false,"npm":"11.0.0"},
 {"version":"v26.15.1","date":"2026-12-18","lts":"Lithium","npm":"11.21.3"},
 {"version":"bogus","date":"2020-01-01","lts":false},
 {"version":"v27.0.0","date":"2026-12-23","lts":true,"npm":"12.2.3"}
]
"""#
let nodeReleases = PackageCatalogService.parseNodeIndex(Data(nodeIndexFixture.utf8))
checkEqual(nodeReleases.map(\.version), ["v27.0.0", "v26.15.1", "v25.9.0", "v24.24.0"], "Node 索引解析：过滤预发布、去重、按版本降序")
check(!nodeReleases.contains(where: { $0.version.contains("-") }), "预发布版本不进入稳定版列表")
let lithiumRelease = nodeReleases.first(where: { $0.version == "v26.15.1" })
checkEqual(lithiumRelease?.lts, "Lithium", "LTS 代号码解析")
check(lithiumRelease?.isLTS == true, "LTS 标记派生")
checkEqual(lithiumRelease?.date, "2026-12-17", "发布日期解析（重复项保留首条）")
checkEqual(lithiumRelease?.npmVersion, "11.21.3", "npm 版本解析")
check(nodeReleases.first(where: { $0.version == "v27.0.0" })?.lts == nil, "lts 为布尔 true 时不视作 LTS 代号")
check(nodeReleases.first(where: { $0.version == "v25.9.0" })?.isLTS == false, "lts 为 false 时非 LTS")
check(PackageCatalogService.parseNodeIndex(Data("{}".utf8)).isEmpty, "Node 索引非数组返回空")
check(PackageCatalogService.parseNodeIndex(Data("not json".utf8)).isEmpty, "Node 索引非法 JSON 返回空")

let npmSearchFixture = #"""
{"objects":[
 {"package":{"name":"nrm","version":"2.1.0","description":"npm  registry   manager","links":{"homepage":"https://github.com/Pana/nrm"}},"downloads":{"weekly":123456}},
 {"package":{"name":"@angular/cli","version":"20.0.0","description":null},"downloads":{"weekly":900000}},
 {"package":{"name":"bad name","version":"1.0.0"},"downloads":{"weekly":1}},
 {"package":{"name":"nrm","version":"2.1.1","description":"dup"},"downloads":{"weekly":1}},
 {"package":{"name":"missing-ver","description":"x"}},
 {"package":{"name":"no-links","version":"0.1.0","description":"  "}}
],"total":6}
"""#
let npmSearchResults = PackageCatalogService.parseNpmSearch(Data(npmSearchFixture.utf8))
checkEqual(npmSearchResults.map(\.name), ["nrm", "@angular/cli", "no-links"], "npm 搜索解析：过滤非法/重复/缺版本项")
checkEqual(npmSearchResults.first?.version, "2.1.0", "npm 搜索结果版本")
checkEqual(npmSearchResults.first?.summary, "npm registry manager", "npm 描述空白折叠")
checkEqual(npmSearchResults.first?.homepage, "https://github.com/Pana/nrm", "npm 搜索结果 homepage")
checkEqual(npmSearchResults.first?.weeklyDownloads, 123456, "npm 周下载量解析")
checkEqual(npmSearchResults.dropFirst().first?.homepage, "https://www.npmjs.com/package/@angular/cli", "缺少 links 时回退 npm 包页面")
check(npmSearchResults.dropFirst().first?.summary == nil, "null 描述转为 nil")
check(npmSearchResults.last?.summary == nil, "空白描述转为 nil")
check(npmSearchResults.last?.weeklyDownloads == nil, "缺失周下载量为 nil")
check(PackageCatalogService.parseNpmSearch(Data("[]".utf8)).isEmpty, "npm 搜索非对象 JSON 返回空")

let npmLatestFixture = #"{"name":"nrm","version":"2.1.0","description":"npm registry manager","homepage":"https://github.com/Pana/nrm"}"#
let latestInfo = PackageCatalogService.parseNpmLatest(Data(npmLatestFixture.utf8), requestedName: "nrm")
checkEqual(latestInfo?.name, "nrm", "npm latest 使用请求包名")
checkEqual(latestInfo?.version, "2.1.0", "npm latest 版本")
checkEqual(latestInfo?.summary, "npm registry manager", "npm latest 简介")
checkEqual(latestInfo?.homepage, "https://github.com/Pana/nrm", "npm latest 主页")
checkEqual(PackageCatalogService.parseNpmLatest(Data(npmLatestFixture.utf8))?.name, "nrm", "未提供 requestedName 时使用响应 name")
check(PackageCatalogService.parseNpmLatest(Data(#"{"name":"nrm"}"#.utf8), requestedName: "nrm") == nil, "缺少 version 返回 nil")
check(PackageCatalogService.parseNpmLatest(Data(#"{"version":"1.0.0"}"#.utf8)) == nil, "缺少包名返回 nil")
check(PackageCatalogService.parseNpmLatest(Data(npmLatestFixture.utf8), requestedName: "bad name") == nil, "请求包名非法返回 nil")
check(PackageCatalogService.parseNpmLatest(Data("not json".utf8), requestedName: "nrm") == nil, "npm latest 非法 JSON 返回 nil")

checkEqual(PackageCatalogService.registryBaseURLs(currentURL: "https://registry.npmmirror.com/"), ["https://registry.npmmirror.com", "https://registry.npmjs.org"], "当前 npmmirror 优先并去重回退官方源")
checkEqual(PackageCatalogService.registryBaseURLs(currentURL: "https://registry.npmjs.org/"), ["https://registry.npmjs.org", "https://registry.npmmirror.com"], "当前官方源时不重复")
checkEqual(PackageCatalogService.registryBaseURLs(currentURL: "https://npm.example.com/repo/"), ["https://npm.example.com/repo", "https://registry.npmjs.org", "https://registry.npmmirror.com"], "自定义 https 源 + 官方 + npmmirror")
checkEqual(PackageCatalogService.registryBaseURLs(currentURL: "http://insecure.example.com"), ["https://registry.npmjs.org", "https://registry.npmmirror.com"], "拒绝 http 源并回退")
checkEqual(PackageCatalogService.registryBaseURLs(currentURL: nil), ["https://registry.npmjs.org", "https://registry.npmmirror.com"], "当前源为空时回退默认两个源")
checkEqual(PackageCatalogService.registryBaseURLs(currentURL: nil, extras: ["http://bad", "https://custom.example/"]), ["https://custom.example", "https://registry.npmjs.org", "https://registry.npmmirror.com"], "extras 忽略非 https 并去重")

let brewInfoFixture = #"""
{"formulae":[
 {"name":"jq","desc":"Lightweight and flexible command-line JSON processor","homepage":"https://jqlang.org/","versions":{"stable":"1.8.2"}},
 {"name":"nvm","desc":null,"versions":{"stable":"0.42.0"}},
 {"name":"bad name","versions":{"stable":"1.0.0"}},
 {"name":"nostable","versions":{"stable":""}},
 {"name":"jq","versions":{"stable":"1.8.3"}}
]}
"""#
let brewInfos = PackageCatalogService.parseBrewInfo(Data(brewInfoFixture.utf8))
checkEqual(brewInfos.map(\.name), ["jq", "nvm"], "brew info 解析：过滤非法/空版本/重复")
checkEqual(brewInfos.first?.version, "1.8.2", "brew info 版本取首次出现")
checkEqual(brewInfos.first?.summary, "Lightweight and flexible command-line JSON processor", "brew info 描述")
checkEqual(brewInfos.first?.homepage, "https://jqlang.org/", "brew info homepage")
check(brewInfos.last?.summary == nil, "brew info null 描述为 nil")
check(PackageCatalogService.parseBrewInfo(Data("{}".utf8)).isEmpty, "brew info 非 formulae JSON 返回空")
check(PackageCatalogService.parseBrewInfo(Data("broken".utf8)).isEmpty, "brew info 非法 JSON 返回空")

let brewSearchOutput = """
==> Formulae
node
node@20
node-build
user/tap/node-custom
bad name
node
==> Casks
node-app
"""
let brewSearchNames = PackageCatalogService.parseBrewSearchOutput(brewSearchOutput)
checkEqual(brewSearchNames, ["node", "node@20", "node-build"], "brew search 输出过滤标题/tap/重复与 cask 段")
check(PackageCatalogService.parseBrewSearchOutput("").isEmpty, "空 brew search 输出返回空")
let manyFormulae = (0..<35).map { "formula-\($0)" }.joined(separator: "\n")
checkEqual(PackageCatalogService.parseBrewSearchOutput(manyFormulae).count, 30, "brew search 最多返回 30 条")

switch PackageCatalogService.fetchNpmSearch(query: "-g", registries: ["https://registry.npmjs.org"], timeout: 5) {
case .success:
    check(false, "非法 npm 搜索词应被拒绝")
case .failure(let error):
    check(error.message.contains("搜索词"), "非法 npm 搜索词返回中文错误", error.message)
}

// MARK: - 17. 安装中心：命令执行器（假脚本）

suite("PackageCommandRunner（假脚本）")
let pkgRunnerDir = makeTempDir("pkg-runner")
defer { removeTempDir(pkgRunnerDir) }

// 假 nvm.sh
let fakeNvmDir = pkgRunnerDir.appendingPathComponent("nvm", isDirectory: true)
let fakeNvmScript = fakeNvmDir.appendingPathComponent("nvm.sh")
let fakeNvmArgsFile = fakeNvmDir.appendingPathComponent("nvm-args.txt")
writeFile(fakeNvmScript, """
nvm() {
  printf '%s\\n' "$@" > "\(fakeNvmArgsFile.path)"
  printf 'NVM_DIR=%s\\n' "$NVM_DIR"
  printf 'NVM_ARGS=%s\\n' "$*"
}
""")
let nvmRunnerResult = PackageCommandRunner.runNVM(nvmDir: fakeNvmDir.path, arguments: ["install", "v26.15.1"], timeout: 20)
check(nvmRunnerResult.success, "runNVM 假 nvm.sh 执行成功", nvmRunnerResult.output)
checkEqual(readTrimmedLines(fakeNvmArgsFile), ["install", "v26.15.1"], "runNVM 以位置参数传递 install 与版本号")
check(nvmRunnerResult.output.contains("NVM_DIR=\(fakeNvmDir.path)"), "runNVM 导出 NVM_DIR", nvmRunnerResult.output)

let nvmInjectionMarker = pkgRunnerDir.appendingPathComponent("nvm-injected")
let nvmInjectedResult = PackageCommandRunner.runNVM(nvmDir: fakeNvmDir.path, arguments: ["install", "v26.15.1; touch \(nvmInjectionMarker.path)"], timeout: 20)
check(nvmInjectedResult.success, "runNVM 特殊字符参数不破坏脚本", nvmInjectedResult.output)
checkEqual(readTrimmedLines(fakeNvmArgsFile), ["install", "v26.15.1; touch \(nvmInjectionMarker.path)"], "注入字符串仅作为字面量参数传递")
check(!FileManager.default.fileExists(atPath: nvmInjectionMarker.path), "参数中的 shell 片段不会被执行")

let missingNvmResult = PackageCommandRunner.runNVM(nvmDir: pkgRunnerDir.appendingPathComponent("missing-nvm").path, arguments: ["install", "v26.15.1"], timeout: 10)
check(!missingNvmResult.success && missingNvmResult.status == -1, "缺少 nvm.sh 时 runNVM 返回失败")
check(missingNvmResult.output.contains("找不到 nvm.sh"), "缺少 nvm.sh 的提示可读")

// 假 fnm
let fakeFnmRoot = pkgRunnerDir.appendingPathComponent("fnm-runner", isDirectory: true)
let fakeFnmExecutable = fakeFnmRoot.appendingPathComponent("fnm")
let fakeFnmDataDir = fakeFnmRoot.appendingPathComponent("data")
writeExecutable(fakeFnmExecutable, #"""
#!/bin/sh
printf 'FNM_ARGS=%s\n' "$*"
printf 'FNM_DIR=%s\n' "$FNM_DIR"
printf 'PATH_HEAD=%s\n' "${PATH%%:*}"
"""#)
let fnmRunnerResult = PackageCommandRunner.runFNM(fnmExecutable: fakeFnmExecutable.path, fnmDir: fakeFnmDataDir.path, arguments: ["install", "v26.15.1"], timeout: 20)
check(fnmRunnerResult.success, "runFNM 假 fnm 执行成功", fnmRunnerResult.output)
check(fnmRunnerResult.output.contains("FNM_ARGS=install v26.15.1"), "runFNM 参数完整传入假 fnm", fnmRunnerResult.output)
check(fnmRunnerResult.output.contains("FNM_DIR=\(fakeFnmDataDir.path)"), "runFNM 导出 FNM_DIR", fnmRunnerResult.output)
check(fnmRunnerResult.output.contains("PATH_HEAD=/opt/homebrew/bin"), "runFNM 设置基础 PATH", fnmRunnerResult.output)
let fnmInjectionMarker = pkgRunnerDir.appendingPathComponent("fnm-injected")
let fnmInjectedResult = PackageCommandRunner.runFNM(fnmExecutable: fakeFnmExecutable.path, fnmDir: fakeFnmDataDir.path, arguments: ["install", "v26.15.1; touch \(fnmInjectionMarker.path)"], timeout: 20)
check(fnmInjectedResult.success, "runFNM 特殊字符参数不破坏命令", fnmInjectedResult.output)
check(fnmInjectedResult.output.contains("FNM_ARGS=install v26.15.1; touch \(fnmInjectionMarker.path)"), "runFNM 注入字符串仅作为字面量参数")
check(!FileManager.default.fileExists(atPath: fnmInjectionMarker.path), "runFNM 参数中的 shell 片段不会被执行")
let missingFnmResult = PackageCommandRunner.runFNM(fnmExecutable: fakeFnmRoot.appendingPathComponent("missing-fnm").path, fnmDir: fakeFnmDataDir.path, arguments: ["install", "v26.15.1"], timeout: 10)
check(!missingFnmResult.success && missingFnmResult.status == -1, "缺少 fnm 可执行文件时 runFNM 返回失败")
check(missingFnmResult.output.contains("找不到 fnm"), "缺少 fnm 的提示可读")

// 假 npm
let fakeNodeBin = pkgRunnerDir.appendingPathComponent("node-v26/bin", isDirectory: true)
let fakeNpm = fakeNodeBin.appendingPathComponent("npm")
writeExecutable(fakeNodeBin.appendingPathComponent("node"), "#!/bin/sh\nexit 0\n")
writeExecutable(fakeNpm, """
#!/bin/sh
printf 'ARGS=%s\\n' "$*"
printf 'PATH_HEAD=%s\\n' "${PATH%%:*}"
printf 'NO_COLOR=%s\\n' "$NO_COLOR"
printf 'UPDATE_NOTIFIER=%s\\n' "$npm_config_update_notifier"
printf 'FUND=%s\\n' "$npm_config_fund"
printf 'AUDIT=%s\\n' "$npm_config_audit"
""")
let npmRunnerResult = PackageCommandRunner.runNPM(npmExecutable: fakeNpm.path, nodeBinPath: fakeNodeBin.path, arguments: ["install", "-g", "nrm@latest"], timeout: 20)
check(npmRunnerResult.success, "runNPM 假 npm 执行成功", npmRunnerResult.output)
check(npmRunnerResult.output.contains("ARGS=install -g nrm@latest"), "runNPM 参数完整传入假 npm", npmRunnerResult.output)
check(npmRunnerResult.output.contains("PATH_HEAD=\(fakeNodeBin.path)"), "runNPM 将目标 Node bin 放在 PATH 首位", npmRunnerResult.output)
check(npmRunnerResult.output.contains("NO_COLOR=1") && npmRunnerResult.output.contains("UPDATE_NOTIFIER=false") && npmRunnerResult.output.contains("FUND=false") && npmRunnerResult.output.contains("AUDIT=false"), "runNPM 设置非交互与关闭更新提示环境变量", npmRunnerResult.output)

let fakeNpmFail = fakeNodeBin.appendingPathComponent("npm-fail")
writeExecutable(fakeNpmFail, """
#!/bin/sh
echo 'npm error code E404' >&2
echo 'npm error 404 Not Found' >&2
exit 7
""")
let npmFailResult = PackageCommandRunner.runNPM(npmExecutable: fakeNpmFail.path, nodeBinPath: fakeNodeBin.path, arguments: ["install", "-g", "missing-pkg"], timeout: 20)
check(!npmFailResult.success && npmFailResult.status == 7, "runNPM 失败时保留退出码")
check(npmFailResult.summary.contains("E404"), "失败 summary 提取错误输出首行", npmFailResult.summary)

let missingNpmResult = PackageCommandRunner.runNPM(npmExecutable: fakeNodeBin.appendingPathComponent("nope").path, arguments: ["install", "-g", "nrm"], timeout: 10)
check(!missingNpmResult.success && missingNpmResult.status == -1, "npm 可执行文件缺失时 runNPM 返回失败")

// 假 brew
let fakeBrewRoot = pkgRunnerDir.appendingPathComponent("brew", isDirectory: true)
let fakeRunnerBrew = fakeBrewRoot.appendingPathComponent("bin/brew")
writeExecutable(fakeRunnerBrew, """
#!/bin/sh
printf 'ARGS=%s\\n' "$*"
printf 'BREW_NO_UPDATE=%s\\n' "$HOMEBREW_NO_AUTO_UPDATE"
printf 'BREW_PATH_HEAD=%s\\n' "${PATH%%:*}"
""")
let brewRunnerResult = PackageCommandRunner.runBrew(brewPath: fakeRunnerBrew.path, arguments: ["install", "jq"], timeout: 20)
check(brewRunnerResult.success, "runBrew 假 brew 执行成功", brewRunnerResult.output)
check(brewRunnerResult.output.contains("ARGS=install jq"), "runBrew 参数完整传入假 brew")
check(brewRunnerResult.output.contains("BREW_NO_UPDATE=1"), "runBrew 关闭 Homebrew 自动更新")
check(brewRunnerResult.output.contains("BREW_PATH_HEAD=\(fakeBrewRoot.appendingPathComponent("bin").path)"), "runBrew 将 brew 所在 bin 放在 PATH 首位")

let fakeInfoArgsFile = pkgRunnerDir.appendingPathComponent("brew-info-args.txt")
let fakeInfoBrew = fakeBrewRoot.appendingPathComponent("bin/brew-info")
writeExecutable(fakeInfoBrew, """
#!/bin/sh
printf '%s\\n' "$@" > "\(fakeInfoArgsFile.path)"
cat <<'JSON'
{"formulae":[{"name":"jq","desc":"JSON processor","homepage":"https://jqlang.org/","versions":{"stable":"1.8.2"}},{"name":"nvm","desc":"Node version manager","versions":{"stable":"0.42.0"}}]}
JSON
""")
switch PackageCatalogService.fetchBrewInfo(formulae: ["jq", "nvm", "../bad"], brewPath: fakeInfoBrew.path, timeout: 20) {
case .success(let map):
    checkEqual(map["jq"]?.version, "1.8.2", "fetchBrewInfo 解析 jq 版本")
    checkEqual(map["nvm"]?.version, "0.42.0", "fetchBrewInfo 解析 nvm 版本")
    checkEqual(map["nvm"]?.summary, "Node version manager", "fetchBrewInfo 解析描述")
    checkEqual(map.count, 2, "fetchBrewInfo 过滤非法 formula")
case .failure(let error):
    check(false, "fetchBrewInfo 假 brew 应成功", error.message)
}
checkEqual(readTrimmedLines(fakeInfoArgsFile), ["info", "--json=v2", "--formula", "jq", "nvm"], "fetchBrewInfo 批量调用 brew info --json=v2 --formula")

let fakeSearchBrew = fakeBrewRoot.appendingPathComponent("bin/brew-search")
writeExecutable(fakeSearchBrew, """
#!/bin/sh
if [ "$1" = "search" ] && [ "$2" = "--formula" ]; then
  echo "==> Formulae"
  echo "nvm"
  echo "node@22"
  echo "user/tap/third-party"
  exit 0
fi
exit 1
""")
switch PackageCatalogService.searchBrewFormulae(query: "node", brewPath: fakeSearchBrew.path, timeout: 20) {
case .success(let names):
    checkEqual(names, ["nvm", "node@22"], "searchBrewFormulae 解析假 brew 输出")
case .failure(let error):
    check(false, "searchBrewFormulae 假 brew 应成功", error.message)
}
let fakeSearchEmptyBrew = fakeBrewRoot.appendingPathComponent("bin/brew-search-empty")
writeExecutable(fakeSearchEmptyBrew, """
#!/bin/sh
echo 'Error: No formulae or casks found for "zzz".' >&2
exit 1
""")
switch PackageCatalogService.searchBrewFormulae(query: "zzz", brewPath: fakeSearchEmptyBrew.path, timeout: 20) {
case .success(let names):
    check(names.isEmpty, "brew search 无匹配时返回空数组")
case .failure(let error):
    check(false, "brew search 无匹配不应报错", error.message)
}
switch PackageCatalogService.searchBrewFormulae(query: "--formula", brewPath: fakeSearchBrew.path, timeout: 20) {
case .success:
    check(false, "非法 brew 搜索词应被拒绝")
case .failure(let error):
    check(error.message.contains("搜索词"), "非法 brew 搜索词返回中文错误", error.message)
}

// MARK: - 18. 安装中心：执行器与安全守卫

suite("PackageActionExecutor 安全守卫与假脚本执行")
let execDir = makeTempDir("pkg-exec")
defer { removeTempDir(execDir) }

// 假 nvm
let execNvmDir = execDir.appendingPathComponent("nvm", isDirectory: true)
let execNvmScript = execNvmDir.appendingPathComponent("nvm.sh")
let execNvmArgsFile = execNvmDir.appendingPathComponent("args.txt")
writeFile(execNvmScript, """
nvm() {
  printf '%s\\n' "$@" > "\(execNvmArgsFile.path)"
  printf 'fake nvm %s\\n' "$*"
}
""")
let execV22 = NodeVersion(version: "v22.23.1", path: execNvmDir.path + "/versions/node/v22.23.1", binPath: execNvmDir.path + "/versions/node/v22.23.1/bin", isDefault: true, isActive: false)
let execV26 = NodeVersion(version: "v26.15.1", path: execNvmDir.path + "/versions/node/v26.15.1", binPath: execNvmDir.path + "/versions/node/v26.15.1/bin", isDefault: false, isActive: true)
let execV20 = NodeVersion(version: "v20.20.2", path: execNvmDir.path + "/versions/node/v20.20.2", binPath: execNvmDir.path + "/versions/node/v20.20.2/bin")
var nvmSnap = packageTestSnapshot()
nvmSnap.nvm = NVMInfo(isInstalled: true, nvmDir: execNvmDir.path, nvmScriptPath: execNvmScript.path, defaultVersion: "v22.23.1", versions: [execV22, execV26, execV20])

expectPackageError("无快照时拒绝执行", contains: "尚未完成环境扫描") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v24.24.0"), snapshot: nil, timeout: 20)
}
let installNodeResult = runPackageOperation("Node 安装执行成功", PackageOperation(action: .install, ecosystem: .nvm, name: "26.24.0"), snapshot: nvmSnap)
check(installNodeResult?.success == true, "Node 安装执行成功", installNodeResult?.output ?? "无结果")
checkEqual(readTrimmedLines(execNvmArgsFile), ["install", "v26.24.0"], "Node 安装通过 nvm install vX 执行")

let uninstallNodeResult = runPackageOperation("非默认非当前 Node 卸载执行成功", PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v20.20.2"), snapshot: nvmSnap)
check(uninstallNodeResult?.success == true, "非默认非当前 Node 卸载执行成功", uninstallNodeResult?.output ?? "无结果")
checkEqual(readTrimmedLines(execNvmArgsFile), ["uninstall", "v20.20.2"], "Node 卸载通过 nvm uninstall vX 执行")

expectPackageError("卸载默认 Node 被拒绝", contains: "不能卸载") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v22.23.1"), snapshot: nvmSnap, timeout: 20)
}
expectPackageError("卸载当前生效 Node 被拒绝", contains: "不能卸载") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v26.15.1"), snapshot: nvmSnap, timeout: 20)
}
expectPackageError("安装已存在的 Node 版本被拒绝", contains: "已安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v26.15.1"), snapshot: nvmSnap, timeout: 20)
}
expectPackageError("卸载未安装的 Node 版本被拒绝", contains: "尚未安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v19.0.0"), snapshot: nvmSnap, timeout: 20)
}
expectPackageError("原地更新 Node 被拒绝", contains: "不支持原地更新") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .update, ecosystem: .nvm, name: "v26.15.1"), snapshot: nvmSnap, timeout: 20)
}
expectPackageError("非法 Node 版本号被拒绝", contains: "不合法") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v26.15.1; touch /tmp/envsight-should-not-exist"), snapshot: nvmSnap, timeout: 20)
}
var brokenNvmSnap = nvmSnap
brokenNvmSnap.nvm.isInstalled = false
expectPackageError("未安装 nvm 时拒绝 Node 操作", contains: "nvm") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v24.24.0"), snapshot: brokenNvmSnap, timeout: 20)
}
var missingScriptSnap = nvmSnap
missingScriptSnap.nvm.nvmScriptPath = nil
missingScriptSnap.nvm.nvmDir = execDir.appendingPathComponent("no-such-nvm").path
expectPackageError("缺少 nvm.sh 时拒绝 Node 操作", contains: "nvm") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v24.24.0"), snapshot: missingScriptSnap, timeout: 20)
}

// 假 fnm
let execFnmDir = execDir.appendingPathComponent("fnm", isDirectory: true)
let execFnmArgsFile = execFnmDir.appendingPathComponent("fnm-args.txt")
try? FileManager.default.createDirectory(at: execFnmDir, withIntermediateDirectories: true)
let fakeExecFnm = execDir.appendingPathComponent("fake-fnm", isDirectory: true).appendingPathComponent("fnm")
writeExecutable(fakeExecFnm, #"""
#!/bin/sh
printf '%s\n' "$@" > "\#(execFnmArgsFile.path)"
printf 'FNM_DIR=%s\n' "$FNM_DIR"
printf 'fake fnm %s\n' "$*"
"""#)
let execFnmV22 = NodeVersion(version: "v22.23.1", path: execFnmDir.path + "/node-versions/v22.23.1/installation", binPath: execFnmDir.path + "/node-versions/v22.23.1/installation/bin", isDefault: true, isActive: false)
let execFnmV26 = NodeVersion(version: "v26.15.1", path: execFnmDir.path + "/node-versions/v26.15.1/installation", binPath: execFnmDir.path + "/node-versions/v26.15.1/installation/bin", isDefault: false, isActive: true)
let execFnmV20 = NodeVersion(version: "v20.20.2", path: execFnmDir.path + "/node-versions/v20.20.2/installation", binPath: execFnmDir.path + "/node-versions/v20.20.2/installation/bin")
var fnmSnap = packageTestSnapshot()
fnmSnap.fnm = FNMInfo(isInstalled: true, fnmDir: execFnmDir.path, fnmExecutablePath: fakeExecFnm.path, defaultVersion: "v22.23.1", versions: [execFnmV22, execFnmV26, execFnmV20])
checkEqual(fnmSnap.nodeManager.kind, .fnm, "仅 fnm 快照选择 fnm 管理器")

let fnmInstallNodeResult = runPackageOperation(
    "fnm Node 安装执行成功",
    PackageOperation(action: .install, ecosystem: .nvm, name: "26.24.0", nodeManager: .fnm),
    snapshot: fnmSnap
)
check(fnmInstallNodeResult?.success == true, "fnm Node 安装执行成功", fnmInstallNodeResult?.output ?? "无结果")
checkEqual(readTrimmedLines(execFnmArgsFile), ["install", "v26.24.0"], "Node 安装通过 fnm install vX 执行")
check((fnmInstallNodeResult?.output ?? "").contains("FNM_DIR=\(execFnmDir.path)"), "fnm 安装传递 FNM_DIR", fnmInstallNodeResult?.output ?? "")

let fnmAutoInstallResult = runPackageOperation(
    "fnm 快照自动选择 fnm 安装",
    PackageOperation(action: .install, ecosystem: .nvm, name: "v24.24.0"),
    snapshot: fnmSnap
)
check(fnmAutoInstallResult?.success == true, "未显式指定管理器时按快照选择 fnm", fnmAutoInstallResult?.output ?? "无结果")
checkEqual(readTrimmedLines(execFnmArgsFile), ["install", "v24.24.0"], "自动选择 fnm 的安装参数正确")

let fnmUninstallNodeResult = runPackageOperation(
    "fnm 非默认非当前 Node 卸载执行成功",
    PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v20.20.2", nodeManager: .fnm),
    snapshot: fnmSnap
)
check(fnmUninstallNodeResult?.success == true, "fnm Node 卸载执行成功", fnmUninstallNodeResult?.output ?? "无结果")
checkEqual(readTrimmedLines(execFnmArgsFile), ["uninstall", "v20.20.2"], "Node 卸载通过 fnm uninstall vX 执行")

expectPackageError("fnm 卸载默认 Node 被拒绝", contains: "不能卸载") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v22.23.1", nodeManager: .fnm), snapshot: fnmSnap, timeout: 20)
}
expectPackageError("fnm 卸载当前生效 Node 被拒绝", contains: "不能卸载") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v26.15.1", nodeManager: .fnm), snapshot: fnmSnap, timeout: 20)
}
expectPackageError("fnm 安装已存在的 Node 版本被拒绝", contains: "已安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v26.15.1", nodeManager: .fnm), snapshot: fnmSnap, timeout: 20)
}
expectPackageError("fnm 卸载未安装的 Node 版本被拒绝", contains: "尚未安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .nvm, name: "v19.0.0", nodeManager: .fnm), snapshot: fnmSnap, timeout: 20)
}
expectPackageError("fnm 原地更新 Node 被拒绝", contains: "不支持原地更新") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .update, ecosystem: .nvm, name: "v26.15.1", nodeManager: .fnm), snapshot: fnmSnap, timeout: 20)
}
let fnmArgsBeforeInjection = readTrimmedLines(execFnmArgsFile)
expectPackageError("fnm 非法 Node 版本号被拒绝", contains: "不合法") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v26.15.1; touch /tmp/envsight-should-not-exist", nodeManager: .fnm), snapshot: fnmSnap, timeout: 20)
}
checkEqual(readTrimmedLines(execFnmArgsFile), fnmArgsBeforeInjection, "fnm 非法版本号不会触发命令执行")
var brokenFnmSnap = fnmSnap
brokenFnmSnap.fnm?.isInstalled = false
expectPackageError("未安装 fnm 时拒绝 Node 操作", contains: "fnm") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v24.24.0", nodeManager: .fnm), snapshot: brokenFnmSnap, timeout: 20)
}
var missingFnmExecSnap = fnmSnap
missingFnmExecSnap.fnm?.fnmExecutablePath = execDir.appendingPathComponent("no-such-fnm").path
expectPackageError("缺少 fnm 可执行文件时拒绝 Node 操作", contains: "fnm") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .nvm, name: "v24.24.0", nodeManager: .fnm), snapshot: missingFnmExecSnap, timeout: 20)
}

// 假目标 Node 与 npm
let fakeTargetNodeRoot = execDir.appendingPathComponent("node-v26", isDirectory: true)
let fakeTargetBin = fakeTargetNodeRoot.appendingPathComponent("bin", isDirectory: true)
let fakeTargetNpm = fakeTargetBin.appendingPathComponent("npm")
writeExecutable(fakeTargetBin.appendingPathComponent("node"), "#!/bin/sh\nexit 0\n")
writeExecutable(fakeTargetNpm, #"""
#!/bin/sh
printf 'NPM_ARGS=%s\n' "$*"
printf 'PATH_HEAD=%s\n' "${PATH%%:*}"
"""#)
let nrmGlobal = NodeGlobalPackage(name: "nrm", version: "2.0.0", summary: "源管理", binCommands: ["nrm"], toolID: "nrm")
let npmGlobal = NodeGlobalPackage(name: "npm", version: "11.0.0", binCommands: ["npm"], toolID: "npm")
let targetNode = NodeVersion(version: "v26.15.1", path: fakeTargetNodeRoot.path, binPath: fakeTargetBin.path, isDefault: true, isActive: true, globalPackages: [nrmGlobal, npmGlobal])
var npmSnap = packageTestSnapshot()
npmSnap.nvm = NVMInfo(isInstalled: true, nvmDir: execNvmDir.path, nvmScriptPath: execNvmScript.path, defaultVersion: "v26.15.1", versions: [targetNode])

var fnmNpmSnap = packageTestSnapshot()
fnmNpmSnap.fnm = FNMInfo(isInstalled: true, fnmDir: execFnmDir.path, fnmExecutablePath: fakeExecFnm.path, defaultVersion: "v26.15.1", versions: [targetNode])
let fnmNpmInstallResult = runPackageOperation("fnm 环境下 npm 安装执行成功", PackageOperation(action: .install, ecosystem: .npm, name: "eslint", versionSelector: "latest", targetVersion: "9.0.0", targetNodeVersion: "v26.15.1"), snapshot: fnmNpmSnap)
check(fnmNpmInstallResult?.success == true, "fnm 环境下 npm 安装执行成功", fnmNpmInstallResult?.output ?? "无输出")
check((fnmNpmInstallResult?.output ?? "").contains("NPM_ARGS=install -g eslint@latest"), "fnm 环境下 npm 安装参数正确", fnmNpmInstallResult?.output ?? "")
check((fnmNpmInstallResult?.output ?? "").contains("PATH_HEAD=\(fakeTargetBin.path)"), "fnm 环境下 npm PATH 首位为目标 Node bin", fnmNpmInstallResult?.output ?? "")
let fnmNpmAutoUpdate = runPackageOperation("fnm 环境下 npm 更新自动跟随当前生效 Node", PackageOperation(action: .update, ecosystem: .npm, name: "nrm", versionSelector: "latest"), snapshot: fnmNpmSnap)
check(fnmNpmAutoUpdate?.success == true, "fnm 环境下自动目标 Node 可用", fnmNpmAutoUpdate?.output ?? "无输出")
let fnmNpmUninstallResult = runPackageOperation("fnm 环境下 npm 卸载执行成功", PackageOperation(action: .uninstall, ecosystem: .npm, name: "nrm", targetNodeVersion: "v26.15.1"), snapshot: fnmNpmSnap)
check(fnmNpmUninstallResult?.success == true, "fnm 环境下 npm 卸载执行成功", fnmNpmUninstallResult?.output ?? "无输出")
check((fnmNpmUninstallResult?.output ?? "").contains("NPM_ARGS=uninstall -g nrm"), "fnm 环境下 npm 卸载参数正确", fnmNpmUninstallResult?.output ?? "")

let installNpmResult = runPackageOperation("npm 安装执行成功", PackageOperation(action: .install, ecosystem: .npm, name: "eslint", versionSelector: "latest", targetVersion: "9.0.0", targetNodeVersion: "v26.15.1"), snapshot: npmSnap)
check(installNpmResult?.success == true, "npm 安装执行成功", installNpmResult?.output ?? "无输出")
check((installNpmResult?.output ?? "").contains("NPM_ARGS=install -g eslint@latest"), "npm 安装调用 install -g eslint@latest", installNpmResult?.output ?? "")
check((installNpmResult?.output ?? "").contains("PATH_HEAD=\(fakeTargetBin.path)"), "npm 安装 PATH 首位为目标 Node bin", installNpmResult?.output ?? "")

let updateNpmResult = runPackageOperation("npm 更新执行成功", PackageOperation(action: .update, ecosystem: .npm, name: "nrm", versionSelector: "latest", installedVersion: "2.0.0", targetVersion: "2.1.0", targetNodeVersion: "v26.15.1"), snapshot: npmSnap)
check(updateNpmResult?.success == true, "npm 更新执行成功", updateNpmResult?.output ?? "无输出")
check((updateNpmResult?.output ?? "").contains("NPM_ARGS=install -g nrm@latest"), "npm 更新调用 install -g nrm@latest", updateNpmResult?.output ?? "")

let autoTargetUpdate = runPackageOperation("npm 更新自动跟随当前生效 Node", PackageOperation(action: .update, ecosystem: .npm, name: "nrm", versionSelector: "latest"), snapshot: npmSnap)
check(autoTargetUpdate?.success == true, "未显式指定目标 Node 时跟随当前生效版本", autoTargetUpdate?.output ?? "无输出")

let uninstallNpmResult = runPackageOperation("npm 卸载执行成功", PackageOperation(action: .uninstall, ecosystem: .npm, name: "nrm", targetNodeVersion: "v26.15.1"), snapshot: npmSnap)
check(uninstallNpmResult?.success == true, "npm 卸载执行成功", uninstallNpmResult?.output ?? "无输出")
check((uninstallNpmResult?.output ?? "").contains("NPM_ARGS=uninstall -g nrm"), "npm 卸载调用 uninstall -g nrm", uninstallNpmResult?.output ?? "")

expectPackageError("卸载 npm 自带包被拒绝", contains: "Node 自带") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .npm, name: "npm", targetNodeVersion: "v26.15.1"), snapshot: npmSnap, timeout: 20)
}
expectPackageError("安装已存在 npm 包被拒绝", contains: "已安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .npm, name: "nrm", targetNodeVersion: "v26.15.1"), snapshot: npmSnap, timeout: 20)
}
expectPackageError("更新未安装 npm 包被拒绝", contains: "未安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .update, ecosystem: .npm, name: "eslint", targetNodeVersion: "v26.15.1"), snapshot: npmSnap, timeout: 20)
}
expectPackageError("卸载未安装 npm 包被拒绝", contains: "未安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .npm, name: "eslint", targetNodeVersion: "v26.15.1"), snapshot: npmSnap, timeout: 20)
}
expectPackageError("非法 npm 包名被拒绝", contains: "包名不合法") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .npm, name: "../evil", targetNodeVersion: "v26.15.1"), snapshot: npmSnap, timeout: 20)
}
expectPackageError("目标 Node 不存在时被拒绝", contains: "不可用") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .npm, name: "eslint", targetNodeVersion: "v18.20.0"), snapshot: npmSnap, timeout: 20)
}
var noNpmTargetSnap = npmSnap
noNpmTargetSnap.nvm.versions = [NodeVersion(version: "v24.0.0", path: execDir.path, binPath: execDir.appendingPathComponent("no-bin").path, isDefault: true)]
expectPackageError("目标 Node 缺少 npm 时被拒绝", contains: "不可用") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .npm, name: "eslint", targetNodeVersion: "v24.0.0"), snapshot: noNpmTargetSnap, timeout: 20)
}

// 无生效 Node 时回退 PATH / 快照中的 npm
let fallbackBin = execDir.appendingPathComponent("fallback-bin", isDirectory: true)
let fallbackNpm = fallbackBin.appendingPathComponent("npm")
writeExecutable(fallbackNpm, #"""
#!/bin/sh
printf 'FALLBACK_ARGS=%s\n' "$*"
"""#)
var fallbackSnap = packageTestSnapshot()
fallbackSnap.pathRaw = fallbackBin.path + ":/nonexistent-envsight-extra"
let fallbackResult = runPackageOperation("无生效 Node 时通过 PATH 回退 npm 安装", PackageOperation(action: .install, ecosystem: .npm, name: "serve"), snapshot: fallbackSnap)
check(fallbackResult?.success == true, "无生效 Node 时通过 PATH npm 安装成功", fallbackResult?.output ?? "无输出")
check((fallbackResult?.output ?? "").contains("FALLBACK_ARGS=install -g serve@latest"), "PATH 回退 npm 参数正确", fallbackResult?.output ?? "")

var toolFallbackSnap = packageTestSnapshot()
toolFallbackSnap.tools = [ToolItem(id: "npm", name: "npm", command: "npm", aliases: ["npm"], category: .packageManager, summary: "npm", isCataloged: true, installations: [ToolInstallation(path: fallbackNpm.path, version: "11.0.0", source: .npmGlobal, pathIndex: 0)])]
let toolFallbackResult = runPackageOperation("无生效 Node 时通过快照 npm 工具回退安装", PackageOperation(action: .install, ecosystem: .npm, name: "serve"), snapshot: toolFallbackSnap)
check(toolFallbackResult?.success == true, "通过快照 npm 工具回退安装成功", toolFallbackResult?.output ?? "无输出")

let noNpmSnap = packageTestSnapshot()
expectPackageError("找不到任何 npm 时拒绝安装", contains: "npm") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .npm, name: "serve"), snapshot: noNpmSnap, timeout: 20)
}

// 假 brew
let brewExecRoot = execDir.appendingPathComponent("brew-exec", isDirectory: true)
let fakeExecBrew = brewExecRoot.appendingPathComponent("bin/brew")
writeExecutable(fakeExecBrew, #"""
#!/bin/sh
printf 'BREW_ARGS=%s\n' "$*"
"""#)
var brewSnap = packageTestSnapshot()
brewSnap.brewInstalled = true
brewSnap.brewPrefix = brewExecRoot.path
brewSnap.brewExecutablePath = fakeExecBrew.path
brewSnap.brewFormulae = [
    BrewFormulaRecord(name: "jq", desc: "JSON processor", installedVersions: ["1.8.2"], installedOnRequest: true, outdated: true, latestVersion: "1.8.3"),
    BrewFormulaRecord(name: "oniguruma", installedVersions: ["6.9.9"], installedOnRequest: false)
]
let brewInstallResult = runPackageOperation("brew 安装执行成功", PackageOperation(action: .install, ecosystem: .brew, name: "redis"), snapshot: brewSnap)
check(brewInstallResult?.success == true, "Homebrew 安装执行成功", brewInstallResult?.output ?? "无输出")
check((brewInstallResult?.output ?? "").contains("BREW_ARGS=install redis"), "Homebrew 安装调用 brew install redis", brewInstallResult?.output ?? "")

let brewUpdateResult = runPackageOperation("brew 更新执行成功", PackageOperation(action: .update, ecosystem: .brew, name: "jq", installedVersion: "1.8.2", targetVersion: "1.8.3"), snapshot: brewSnap)
check(brewUpdateResult?.success == true, "Homebrew 更新执行成功", brewUpdateResult?.output ?? "无输出")
check((brewUpdateResult?.output ?? "").contains("BREW_ARGS=upgrade jq"), "Homebrew 更新调用 brew upgrade jq", brewUpdateResult?.output ?? "")

let brewUninstallResult = runPackageOperation("brew 卸载执行成功", PackageOperation(action: .uninstall, ecosystem: .brew, name: "jq", installedVersion: "1.8.2"), snapshot: brewSnap)
check(brewUninstallResult?.success == true, "Homebrew 卸载执行成功", brewUninstallResult?.output ?? "无输出")
check((brewUninstallResult?.output ?? "").contains("BREW_ARGS=uninstall jq"), "Homebrew 卸载调用 brew uninstall jq", brewUninstallResult?.output ?? "")

expectPackageError("安装已通过 Homebrew 安装的软件被拒绝", contains: "已通过 Homebrew 安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .brew, name: "jq"), snapshot: brewSnap, timeout: 20)
}
expectPackageError("更新未安装的 Homebrew 软件被拒绝", contains: "未通过 Homebrew 安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .update, ecosystem: .brew, name: "redis"), snapshot: brewSnap, timeout: 20)
}
expectPackageError("卸载未安装的 Homebrew 软件被拒绝", contains: "未通过 Homebrew 安装") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .uninstall, ecosystem: .brew, name: "redis"), snapshot: brewSnap, timeout: 20)
}
expectPackageError("非法 Homebrew formula 被拒绝", contains: "非法") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .brew, name: "jq; rm -rf /"), snapshot: brewSnap, timeout: 20)
}
let noBrewSnap = packageTestSnapshot()
expectPackageError("未安装 Homebrew 时拒绝 brew 操作", contains: "Homebrew") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .brew, name: "redis"), snapshot: noBrewSnap, timeout: 20)
}
var missingBrewSnap = brewSnap
missingBrewSnap.brewExecutablePath = brewExecRoot.appendingPathComponent("bin/missing-brew").path
expectPackageError("brew 可执行文件缺失时拒绝操作", contains: "Homebrew") {
    _ = try PackageActionExecutor.execute(PackageOperation(action: .install, ecosystem: .brew, name: "redis"), snapshot: missingBrewSnap, timeout: 20)
}

// MARK: - 14. Nginx 项目解析

suite("NginxConfigParser")
let nginxConf = """
# 默认站点
http {
    include mime.types;
    server {
        listen       80;
        listen       [::]:80;
        server_name  localhost;
        location / {
            root   html;
            index  index.html index.htm;
        }
        location = /50x.html {
            root   html;
        }
    }

    server {
        listen       81;
        server_name  localhost;
        location / {
            root   /tmp/bpdp-ui/;
            index  loginPage.html;
        }
        location /cmcc {
            # proxy_pass  http://old;
            proxy_pass  http://172.21.0.5:92/cmcc;
            add_header X-Test "a;b{c}";
        }
        location /report-ui {
            proxy_pass  http://localhost:81/;
        }
        location /alias {
            alias  /tmp/alias/;
        }
    }

    server {
        listen       443 ssl;
        server_name  example.com;
        ssl_certificate     cert.pem;
        ssl_certificate_key cert.key;
        location / { proxy_pass http://127.0.0.1:9000; }
    }

    include servers/*;
}
"""
let parsedProjects = NginxConfigParser.parseProjects(content: nginxConf, sourceFile: "/tmp/nginx.conf")
checkEqual(parsedProjects.count, 3, "解析出 3 个 server 项目（忽略注释）")
let firstProject = parsedProjects.first
checkEqual(firstProject?.serverNames, ["localhost"], "server_name 解析")
checkEqual(firstProject?.listenPorts, [80], "listen 80 与 [::]:80 去重")
checkEqual(firstProject?.displayName, "localhost:80", "displayName 组合主机与端口")
checkEqual(firstProject?.browserURLString, "http://localhost/", "80 端口 URL 省略端口")
checkEqual(firstProject?.locations.map(\.path), ["/", "= /50x.html"], "location 路径列表")
checkEqual(firstProject?.locations.first?.kind, .root, "location root 类型")
checkEqual(firstProject?.locations.first?.target, "html", "location root 目标")
checkEqual(firstProject?.locations.first?.indexFile, "index.html", "index 指令解析")
checkEqual(firstProject?.startLine, 4, "第一个项目起始行号")
checkEqual(firstProject?.endLine, 15, "第一个项目结束行号")
let secondProject = parsedProjects[1]
checkEqual(secondProject.listenPorts, [81], "第二个项目端口 81")
checkEqual(secondProject.displayName, "localhost:81", "第二个项目 displayName")
checkEqual(secondProject.browserURLString, "http://localhost:81/", "81 端口 URL")
checkEqual(secondProject.startLine, 17, "第二个项目起始行号")
checkEqual(secondProject.endLine, 35, "第二个项目结束行号")
checkEqual(secondProject.locations.first(where: { $0.path == "/cmcc" })?.kind, .proxy, "proxy_pass 类型")
checkEqual(secondProject.locations.first(where: { $0.path == "/cmcc" })?.target, "http://172.21.0.5:92/cmcc", "忽略注释中的旧 proxy_pass")
checkEqual(secondProject.locations.first(where: { $0.path == "/report-ui" })?.target, "http://localhost:81/", "proxy_pass URL 保留")
checkEqual(secondProject.locations.first(where: { $0.path == "/alias" })?.kind, .alias, "alias 类型")
check(secondProject.rawText.hasPrefix("server {"), "rawText 去掉公共缩进")
check(!secondProject.rawText.contains("    server {"), "rawText 首行无多余缩进")
let thirdProject = parsedProjects[2]
check(thirdProject.hasSSL, "ssl 识别")
checkEqual(thirdProject.displayName, "example.com:443", "HTTPS displayName")
checkEqual(thirdProject.browserURLString, "https://example.com/", "HTTPS URL 使用 server_name 且省略 443")
checkEqual(thirdProject.locations.first?.kind, .proxy, "单行 location 解析")
checkEqual(NginxConfigParser.parseListenPort("127.0.0.1:8080"), 8080, "listen IP:端口")
checkEqual(NginxConfigParser.parseListenPort("[::1]:9443"), 9443, "listen IPv6:端口")
checkEqual(NginxConfigParser.parseListenPort("localhost"), 80, "listen 主机名默认 80")
check(NginxConfigParser.parseListenPort("99999") == nil, "listen 非法端口返回 nil")
checkEqual(NginxConfigParser.parseProjects(content: "events {}\n", sourceFile: "/tmp/x.conf").count, 0, "无 http 块时返回空列表")

// listen 建模与浏览器地址边界
let dualListenConf = """
http {
    server {
        listen 80;
        listen 443 ssl;
        server_name localhost;
        location / { root /tmp/site; }
    }
    server {
        listen 192.168.1.50:8080;
        server_name _;
        location / { proxy_pass http://127.0.0.1:9000; }
    }
    server {
        listen unix:/tmp/app.sock;
        server_name app.local;
        location / { proxy_pass http://127.0.0.1:9001; }
    }
}
"""
let dualProjects = NginxConfigParser.parseProjects(content: dualListenConf, sourceFile: "/tmp/dual.conf")
checkEqual(dualProjects.count, 3, "listen 边界测试解析出 3 个项目")
checkEqual(dualProjects[0].browserURLString, "http://localhost/", "同时监听 80/443 ssl 时打开 http 地址而不是 https://host:80")
checkEqual(dualProjects[0].listens.count, 2, "记录两条 listen 指令")
checkEqual(dualProjects[0].listens.first(where: { $0.port == 443 })?.isSSL, true, "443 监听标记 ssl")
checkEqual(dualProjects[1].browserURLString, "http://192.168.1.50:8080/", "显式绑定地址时使用该地址打开")
check(dualProjects[2].browserURLString == nil, "仅 Unix socket 监听时无浏览器地址")
checkEqual(dualProjects[2].portText, "Unix socket", "仅 Unix socket 时端口文案")
checkEqual(NginxConfigParser.parseListen(["unix:/tmp/a.sock"])?.isUnix, true, "parseListen 识别 unix socket")
checkEqual(NginxConfigParser.parseListen(["443", "ssl", "http2"])?.isSSL, true, "parseListen 识别 ssl 参数")
checkEqual(NginxConfigParser.parseListen(["127.0.0.1:8080"])?.address, "127.0.0.1", "parseListen 记录绑定地址")

// QUIC 监听不能被当作普通 HTTP 地址
let quicConf = """
http {
    server {
        listen 8443 quic;
        listen 8443 ssl;
        server_name localhost;
        location / { root /tmp/quic; }
    }
    server {
        listen 8443 quic;
        server_name quiconly.local;
        location / { root /tmp/quic-only; }
    }
}
"""
let quicProjects = NginxConfigParser.parseProjects(content: quicConf, sourceFile: "/tmp/quic.conf")
checkEqual(quicProjects.count, 2, "QUIC 监听测试解析出 2 个项目")
checkEqual(quicProjects[0].browserURLString, "https://localhost:8443/", "QUIC+SSL 同端口时打开 TCP SSL 地址")
checkEqual(quicProjects[0].listens.first(where: { $0.isQUIC })?.isSSL, false, "quic 监听单独记录且不标为 ssl")
check(quicProjects[1].browserURLString == nil, "仅 QUIC 监听时无浏览器地址")
checkEqual(NginxConfigParser.parseListen(["8443", "quic"])?.isQUIC, true, "parseListen 识别 quic 参数")

// 普通词中的反斜杠转义
let escapedConf = """
http {
    server {
        listen 8123;
        server_name localhost;
        location /path/my\\ site {
            root /tmp/my\\ dir;
        }
        location /foo\\;bar {
            alias /tmp/a\\{b\\};
        }
        location /hash\\#x {
            root /tmp/\\#dir;
        }
    }
}
"""
let escapedProjects = NginxConfigParser.parseProjects(content: escapedConf, sourceFile: "/tmp/escaped.conf")
checkEqual(escapedProjects.count, 1, "含反斜杠转义的配置仍解析出 1 个完整项目")
checkEqual(escapedProjects.first?.locations.map(\.path), ["/path/my site", "/foo;bar", "/hash#x"], "普通词转义的空格/分号/花括号/井号")
checkEqual(escapedProjects.first?.locations.map(\.target), ["/tmp/my dir", "/tmp/a{b}", "/tmp/#dir"], "转义后的 root/alias 目标")

suite("NginxConfigScanner")
let nginxScanDir = makeTempDir("nginx-scan")
defer { removeTempDir(nginxScanDir) }
let mainConfURL = nginxScanDir.appendingPathComponent("nginx.conf")
let serversDir = nginxScanDir.appendingPathComponent("servers")
writeFile(mainConfURL, nginxConf)
writeFile(serversDir.appendingPathComponent("extra.conf"), """
server {
    listen 3000;
    server_name extra.local;
    location / {
        proxy_pass http://127.0.0.1:3001;
    }
}
""")
let scanResult = NginxConfigScanner.projectScan(mainConfigPath: mainConfURL.path)
checkEqual(scanResult.projects.count, 4, "主配置 + include servers/* 共 4 个项目")
checkEqual(scanResult.projects.last?.listenPorts, [3000], "include 文件中的项目端口")
checkEqual(scanResult.projects.last?.sourceFile, serversDir.appendingPathComponent("extra.conf").path, "include 项目 sourceFile")
check(scanResult.error == nil, "projectScan 无错误", scanResult.error ?? "")
checkEqual(NginxConfigScanner.expandInclude(pattern: "servers/*.conf", baseDir: nginxScanDir.path), [serversDir.appendingPathComponent("extra.conf").path], "include 通配符展开")
checkEqual(NginxConfigScanner.expandInclude(pattern: "missing/*", baseDir: nginxScanDir.path), [], "include 目录不存在返回空")
checkEqual(NginxConfigScanner.expandInclude(pattern: serversDir.appendingPathComponent("extra.conf").path, baseDir: "/tmp"), [serversDir.appendingPathComponent("extra.conf").path], "include 绝对路径")

let fakeScanBin = nginxScanDir.appendingPathComponent("bin/nginx")
writeExecutable(fakeScanBin, """
#!/bin/sh
if [ "$1" = "-V" ]; then
  echo "configure arguments: --conf-path=\(mainConfURL.path) --pid-path=/tmp/nginx.pid" >&2
  exit 0
fi
exit 0
""")
checkEqual(NginxConfigScanner.locateConfigPath(binaryPath: fakeScanBin.path), mainConfURL.path, "nginx -V 解析 --conf-path")
let scanInfo = NginxConfigScanner.scan(binaryPath: fakeScanBin.path, isRunning: true)
checkEqual(scanInfo?.projects.count, 4, "scan 返回 NginxInfo 与项目")
checkEqual(scanInfo?.configPath, mainConfURL.path, "scan configPath")
checkEqual(scanInfo?.isRunning, true, "scan isRunning")
check(NginxConfigScanner.scan(binaryPath: "/nonexistent/nginx", isRunning: false) == nil, "未安装 nginx 时返回 nil")

// 嵌套 include：相对路径一律以主配置所在目录为基准
let nestedRoot = makeTempDir("nginx-nested")
defer { removeTempDir(nestedRoot) }
writeFile(nestedRoot.appendingPathComponent("nginx.conf"), """
worker_processes 1;
events { worker_connections 64; }
http {
    include sub/extra.conf;
}
""")
writeFile(nestedRoot.appendingPathComponent("sub/extra.conf"), """
include nested.conf;
server {
    listen 3101;
    server_name extra.nested;
    location / { proxy_pass http://127.0.0.1:3101; }
}
""")
writeFile(nestedRoot.appendingPathComponent("nested.conf"), """
server {
    listen 3102;
    server_name root.nested;
    location / { proxy_pass http://127.0.0.1:3102; }
}
""")
writeFile(nestedRoot.appendingPathComponent("sub/nested.conf"), """
server {
    listen 3199;
    server_name wrong.nested;
    location / { proxy_pass http://127.0.0.1:3199; }
}
""")
let nestedScan = NginxConfigScanner.projectScan(mainConfigPath: nestedRoot.appendingPathComponent("nginx.conf").path)
checkEqual(nestedScan.projects.count, 2, "嵌套 include 只加载主配置目录下的 nested.conf")
checkEqual(Set(nestedScan.projects.flatMap(\.listenPorts)), Set([3101, 3102]), "嵌套 include 项目端口")
check(!nestedScan.projects.contains(where: { $0.listenPorts.contains(3199) }), "不加载子目录里的同名 nested.conf")

// 缺失/不可读的 include 进入 warnings
let warnRoot = makeTempDir("nginx-warn")
defer { removeTempDir(warnRoot) }
writeFile(warnRoot.appendingPathComponent("nginx.conf"), """
worker_processes 1;
events { worker_connections 64; }
http {
    include missing.conf;
    include unreadable.conf;
    server { listen 3201; server_name ok.local; location / { root /tmp/ok; } }
}
""")
let unreadableURL = warnRoot.appendingPathComponent("unreadable.conf")
writeFile(unreadableURL, "server { listen 3202; }\n")
try? FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: unreadableURL.path)
let warnScan = NginxConfigScanner.projectScan(mainConfigPath: warnRoot.appendingPathComponent("nginx.conf").path)
try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: unreadableURL.path)
checkEqual(warnScan.projects.count, 1, "不可读 include 不影响其它项目解析")
check(warnScan.warnings.contains(where: { $0.contains("missing.conf") }), "缺失的 include 进入 warnings", warnScan.warnings.joined(separator: " | "))
check(warnScan.warnings.contains(where: { $0.contains("unreadable.conf") }), "不可读的 include 进入 warnings", warnScan.warnings.joined(separator: " | "))

// MARK: - 15. Nginx 草稿校验与渲染

suite("NginxDraftValidator / Renderer")
let validDraft = NginxServerDraft(port: 8088, serverName: "localhost", locations: [
    NginxLocationDraft(path: "/", kind: .root, target: "/tmp/site", indexFile: "index.html"),
    NginxLocationDraft(path: "/api", kind: .proxy, target: "http://127.0.0.1:9000", indexFile: "")
])
do {
    try NginxDraftValidator.validate(validDraft)
    check(true, "合法草稿通过校验")
} catch {
    check(false, "合法草稿通过校验", "\(error)")
}
let rendered = NginxConfigRenderer.render(validDraft)
check(rendered.contains("listen       8088;"), "渲染 listen")
check(rendered.contains("server_name  localhost;"), "渲染 server_name")
check(rendered.contains("location / {"), "渲染 location /")
check(rendered.contains("root   /tmp/site;"), "渲染 root")
check(rendered.contains("index  index.html;"), "渲染 index")
check(rendered.contains("location /api {"), "渲染 location /api")
check(rendered.contains("proxy_pass  http://127.0.0.1:9000;"), "渲染 proxy_pass")
check(!rendered.contains("index  ;"), "proxy location 不渲染 index")
let spaceTarget = NginxConfigRenderer.render(NginxServerDraft(port: 8088, serverName: "localhost", locations: [NginxLocationDraft(path: "/", kind: .root, target: "/tmp/my site", indexFile: "")]))
check(spaceTarget.contains("root   \"/tmp/my site\";"), "含空格路径自动加引号")

func expectInvalidDraft(_ name: String, _ draft: NginxServerDraft) {
    do {
        try NginxDraftValidator.validate(draft)
        check(false, name)
    } catch {
        check(true, name)
    }
}
expectInvalidDraft("拒绝端口 0", NginxServerDraft(port: 0, serverName: "localhost", locations: [NginxLocationDraft(path: "/", target: "/tmp")]))
expectInvalidDraft("拒绝端口 70000", NginxServerDraft(port: 70000, serverName: "localhost", locations: [NginxLocationDraft(path: "/", target: "/tmp")]))
expectInvalidDraft("拒绝空 server_name", NginxServerDraft(port: 8080, serverName: "  ", locations: [NginxLocationDraft(path: "/", target: "/tmp")]))
expectInvalidDraft("拒绝非法 server_name", NginxServerDraft(port: 8080, serverName: "local host;", locations: [NginxLocationDraft(path: "/", target: "/tmp")]))
expectInvalidDraft("拒绝不以 / 开头的 location", NginxServerDraft(port: 8080, serverName: "localhost", locations: [NginxLocationDraft(path: "api", target: "/tmp")]))
expectInvalidDraft("拒绝含分号的 location", NginxServerDraft(port: 8080, serverName: "localhost", locations: [NginxLocationDraft(path: "/; rm", target: "/tmp")]))
expectInvalidDraft("拒绝空目标", NginxServerDraft(port: 8080, serverName: "localhost", locations: [NginxLocationDraft(path: "/", target: " ")]))
expectInvalidDraft("拒绝非 http 的 proxy_pass", NginxServerDraft(port: 8080, serverName: "localhost", locations: [NginxLocationDraft(path: "/api", kind: .proxy, target: "ftp://x")]))
expectInvalidDraft("拒绝重复 location 路径", NginxServerDraft(port: 8080, serverName: "localhost", locations: [NginxLocationDraft(path: "/", target: "/a"), NginxLocationDraft(path: "/", target: "/b")]))
expectInvalidDraft("拒绝空 location 列表", NginxServerDraft(port: 8080, serverName: "localhost", locations: []))

func expectInvalidBlock(_ name: String, _ text: String) {
    do {
        try NginxConfigManager.validateServerBlock(text)
        check(false, name)
    } catch {
        check(true, name)
    }
}
do {
    try NginxConfigManager.validateServerBlock(rendered)
    check(true, "渲染出的 server 块通过校验")
} catch {
    check(false, "渲染出的 server 块通过校验", "\(error)")
}
expectInvalidBlock("拒绝不完整的花括号", "server { listen 80;")
expectInvalidBlock("拒绝非 server 块", "location / { root html; }")
expectInvalidBlock("拒绝两个 server 块", rendered + "\n" + rendered)
expectInvalidBlock("拒绝空文本", "   \n  ")
expectInvalidBlock("拒绝非法 listen 端口", "server { listen 99999; server_name localhost; }")

// MARK: - 16. Nginx 配置增删改

suite("NginxConfigManager")
let nginxWorkDir = makeTempDir("nginx-apply")
defer { removeTempDir(nginxWorkDir) }
let applyMainURL = nginxWorkDir.appendingPathComponent("nginx.conf")
let originalConfig = """
worker_processes 1;
events { worker_connections 1024; }
http {
    server {
        listen       81;
        server_name  localhost;
        location / {
            root   /tmp/site-a;
            index  index.html;
        }
    }
}
"""
writeFile(applyMainURL, originalConfig)
let fakeApplyNginx = nginxWorkDir.appendingPathComponent("bin/nginx")
writeExecutable(fakeApplyNginx, """
#!/bin/sh
if [ "$1" = "-s" ]; then
  exit 0
fi
if [ "$1" = "-t" ]; then
  target="$3"
  if grep -q "INVALID_MARKER" "$target" 2>/dev/null; then
    echo "nginx: [emerg] unknown directive INVALID_MARKER" >&2
    exit 1
  fi
  exit 0
fi
exit 0
""")
let backupURL = applyMainURL.deletingLastPathComponent().appendingPathComponent("nginx.conf.envsight.bak")
let addDraft = NginxServerDraft(port: 8090, serverName: "localhost", locations: [
    NginxLocationDraft(path: "/", kind: .root, target: "/tmp/site-b", indexFile: "index.html")
])
let addOp = NginxConfigOperation.add(draft: addDraft, configPath: applyMainURL.path)
check(addOp.confirmMessage.contains("nginx -t") && addOp.confirmMessage.contains("envsight.bak"), "确认说明包含校验与备份说明")
check(!addOp.isDestructive, "新增操作不是破坏性操作")

do {
    let addResult = try NginxConfigManager.apply(addOp, nginxBinary: fakeApplyNginx.path, mainConfigPath: applyMainURL.path, isRunning: true)
    check(addResult.reloaded, "新增项目后重载成功")
    check(addResult.reloadNote == nil, "重载成功无附加提示")
    check(FileManager.default.fileExists(atPath: backupURL.path), "新增前生成 .envsight.bak 备份")
    let backupContent = (try? String(contentsOf: backupURL, encoding: .utf8)) ?? ""
    checkEqual(backupContent, originalConfig, "备份内容为修改前原文")
    let afterAdd = try String(contentsOf: applyMainURL, encoding: .utf8)
    check(afterAdd.contains("listen       8090;"), "新增的 server 写入配置")
    check(afterAdd.contains("root   /tmp/site-b;"), "新增 location 写入配置")
    check(afterAdd.contains("    server {"), "新增的 server 保持缩进")
    checkEqual(afterAdd.filter { $0 == "{" }.count, afterAdd.filter { $0 == "}" }.count, "新增后花括号仍成对")
    let projectsAfterAdd = NginxConfigParser.parseProjects(content: afterAdd, sourceFile: applyMainURL.path)
    checkEqual(projectsAfterAdd.count, 2, "写入后解析出 2 个项目")
    checkEqual(projectsAfterAdd.last?.listenPorts, [8090], "新项目端口")
    check(!FileManager.default.fileExists(atPath: applyMainURL.path + ".envsight-test"), "临时校验文件已清理")
} catch {
    check(false, "新增项目执行失败", "\(error)")
}

var secondAfterAdd: NginxProject?
do {
    let content = try String(contentsOf: applyMainURL, encoding: .utf8)
    secondAfterAdd = NginxConfigParser.parseProjects(content: content, sourceFile: applyMainURL.path).last
} catch {
    check(false, "读取新增后的配置失败", "\(error)")
}

if let secondAfterAdd {
    do {
        let updatedBlock = """
        server {
            listen       8091;
            server_name  localhost;
            location / {
                root   /tmp/site-b2;
                index  index.html;
            }
        }
        """
        let updateResult = try NginxConfigManager.apply(.update(project: secondAfterAdd, newBlockText: updatedBlock), nginxBinary: fakeApplyNginx.path, mainConfigPath: applyMainURL.path, isRunning: true)
        check(updateResult.reloaded, "修改项目后重载成功")
        let afterUpdate = try String(contentsOf: applyMainURL, encoding: .utf8)
        check(afterUpdate.contains("listen       8091;"), "修改后的端口写入")
        check(!afterUpdate.contains("listen       8090;"), "旧端口被替换")
        check(afterUpdate.contains("root   /tmp/site-b2;"), "修改后的 root 写入")
        check(afterUpdate.contains("listen       81;"), "修改时其他项目保持不变")
        checkEqual(afterUpdate.filter { $0 == "{" }.count, afterUpdate.filter { $0 == "}" }.count, "修改后花括号仍成对")
    } catch {
        check(false, "修改项目执行失败", "\(error)")
    }
}

if let secondAfterAdd {
    do {
        _ = try NginxConfigManager.apply(.update(project: secondAfterAdd, newBlockText: "server { listen 80;"), nginxBinary: fakeApplyNginx.path, mainConfigPath: applyMainURL.path, isRunning: true)
        check(false, "非法配置块应被拒绝")
    } catch {
        check(true, "非法配置块在写入前被拒绝")
    }
}

var updatedProject: NginxProject?
do {
    let content = try String(contentsOf: applyMainURL, encoding: .utf8)
    updatedProject = NginxConfigParser.parseProjects(content: content, sourceFile: applyMainURL.path).last
} catch {
    check(false, "读取修改后的配置失败", "\(error)")
}

if let updatedProject {
    let badBlock = """
    server {
        listen 8092;
        server_name localhost;
        location / {
            INVALID_MARKER;
        }
    }
    """
    let beforeBad = (try? String(contentsOf: applyMainURL, encoding: .utf8)) ?? ""
    do {
        _ = try NginxConfigManager.apply(.update(project: updatedProject, newBlockText: badBlock), nginxBinary: fakeApplyNginx.path, mainConfigPath: applyMainURL.path, isRunning: true)
        check(false, "nginx -t 失败时应抛错")
    } catch let error as NginxConfigError {
        check(error.errorDescription?.contains("nginx -t") == true, "nginx -t 失败错误信息可读")
    } catch {
        check(false, "nginx -t 失败抛出 NginxConfigError", "\(error)")
    }
    let afterBad = (try? String(contentsOf: applyMainURL, encoding: .utf8)) ?? ""
    checkEqual(afterBad, beforeBad, "nginx -t 失败时不改动原配置")
}

if let updatedProject {
    let externallyModified = ((try? String(contentsOf: applyMainURL, encoding: .utf8)) ?? "")
        .replacingOccurrences(of: "/tmp/site-b2", with: "/tmp/site-changed")
    writeFile(applyMainURL, externallyModified)
    do {
        _ = try NginxConfigManager.apply(.delete(project: updatedProject), nginxBinary: fakeApplyNginx.path, mainConfigPath: applyMainURL.path, isRunning: true)
        check(false, "配置被外部修改后应提示重新扫描")
    } catch let error as NginxConfigError {
        check(error.errorDescription?.contains("重新扫描") == true, "外部修改后提示重新扫描")
    } catch {
        check(false, "外部修改抛出 NginxConfigError", "\(error)")
    }
    writeFile(applyMainURL, ((try? String(contentsOf: applyMainURL, encoding: .utf8)) ?? "").replacingOccurrences(of: "/tmp/site-changed", with: "/tmp/site-b2"))
}

if let updatedProject {
    do {
        let deleteOp = NginxConfigOperation.delete(project: updatedProject)
        check(deleteOp.isDestructive, "删除操作标记为破坏性")
        check(deleteOp.confirmMessage.contains("删除"), "删除确认说明包含删除描述")
        let deleteResult = try NginxConfigManager.apply(deleteOp, nginxBinary: fakeApplyNginx.path, mainConfigPath: applyMainURL.path, isRunning: true)
        check(deleteResult.reloaded, "删除项目后重载成功")
        let afterDelete = try String(contentsOf: applyMainURL, encoding: .utf8)
        check(!afterDelete.contains("8091"), "删除后项目配置消失")
        check(afterDelete.contains("listen       81;"), "删除后其他项目保留")
        checkEqual(afterDelete.filter { $0 == "{" }.count, afterDelete.filter { $0 == "}" }.count, "删除后花括号仍成对")
        let projectsAfterDelete = NginxConfigParser.parseProjects(content: afterDelete, sourceFile: applyMainURL.path)
        checkEqual(projectsAfterDelete.count, 1, "删除后解析出 1 个项目")
    } catch {
        check(false, "删除项目执行失败", "\(error)")
    }
}

do {
    let failReloadNginx = nginxWorkDir.appendingPathComponent("bin/nginx-reload-fail")
    writeExecutable(failReloadNginx, """
    #!/bin/sh
    if [ "$1" = "-s" ]; then
      echo "nginx: [error] reload failed" >&2
      exit 1
    fi
    exit 0
    """)
    let addDraft2 = NginxServerDraft(port: 8093, serverName: "localhost", locations: [NginxLocationDraft(path: "/", kind: .root, target: "/tmp/site-c", indexFile: "")])
    let result = try NginxConfigManager.apply(.add(draft: addDraft2, configPath: applyMainURL.path), nginxBinary: failReloadNginx.path, mainConfigPath: applyMainURL.path, isRunning: true)
    check(!result.reloaded, "重载失败时 reloaded 为 false")
    check(result.reloadNote?.contains("重启 Nginx") == true, "重载失败时给出重启提示")
    let content = try String(contentsOf: applyMainURL, encoding: .utf8)
    check(content.contains("listen       8093;"), "重载失败时配置仍已保存")
} catch {
    check(false, "重载失败场景不应抛错", "\(error)")
}

do {
    let content = try String(contentsOf: applyMainURL, encoding: .utf8)
    if let lastProject = NginxConfigParser.parseProjects(content: content, sourceFile: applyMainURL.path).last {
        let result = try NginxConfigManager.apply(.delete(project: lastProject), nginxBinary: fakeApplyNginx.path, mainConfigPath: applyMainURL.path, isRunning: false)
        check(!result.reloaded, "服务未运行时不执行重载")
        check(result.reloadNote?.contains("未运行") == true, "服务未运行时提示下次启动生效")
    } else {
        check(false, "应能解析到待删除项目")
    }
} catch {
    check(false, "服务未运行场景不应抛错", "\(error)")
}

do {
    let addDraft3 = NginxServerDraft(port: 8094, serverName: "localhost", locations: [NginxLocationDraft(path: "/", kind: .root, target: "/tmp/site-d", indexFile: "")])
    _ = try NginxConfigManager.apply(.add(draft: addDraft3, configPath: applyMainURL.path), nginxBinary: "/nonexistent/nginx", mainConfigPath: applyMainURL.path, isRunning: true)
    check(false, "nginx 可执行文件缺失时应拒绝写入")
} catch {
    check(true, "nginx 可执行文件缺失时拒绝写入")
}

// MARK: - 17. Nginx 回归：同行多块、符号链接、子配置回滚、临时文件

suite("NginxConfigManager 回归")
let inlineURL = makeTempDir("nginx-inline").appendingPathComponent("inline.conf")
let inlineConfig = "worker_processes 1;\nevents { worker_connections 64; }\nhttp { server { listen 8201; server_name a.local; location / { root /tmp/a; } } server { listen 8202; server_name b.local; location / { root /tmp/b; } } include extra.conf; }\n"
writeFile(inlineURL, inlineConfig)
let inlineProjects = NginxConfigParser.parseProjects(content: inlineConfig, sourceFile: inlineURL.path)
checkEqual(inlineProjects.count, 2, "同行两个 server 块都解析出来")
check(inlineProjects[0].id != inlineProjects[1].id, "同行多个 server 块 id 唯一")
check(inlineProjects[0].startOffset != inlineProjects[1].startOffset, "同行多个 server 块偏移不同")
do {
    _ = try NginxConfigManager.apply(.delete(project: inlineProjects[0]), nginxBinary: fakeApplyNginx.path, mainConfigPath: inlineURL.path, isRunning: false)
    let afterDelete = (try? String(contentsOf: inlineURL, encoding: .utf8)) ?? ""
    check(!afterDelete.contains("listen 8201"), "删除同行第一个 server 块")
    check(afterDelete.contains("listen 8202"), "同行第二个 server 块不受影响")
    check(afterDelete.contains("include extra.conf;"), "同行的 include 不被误删")
    let remaining = NginxConfigParser.parseProjects(content: afterDelete, sourceFile: inlineURL.path)
    checkEqual(remaining.count, 1, "删除后剩余 1 个项目")
    if let last = remaining.first {
        let newBlock = """
        server {
            listen 8203;
            server_name b2.local;
            location / {
                root /tmp/b2;
            }
        }
        """
        _ = try NginxConfigManager.apply(.update(project: last, newBlockText: newBlock), nginxBinary: fakeApplyNginx.path, mainConfigPath: inlineURL.path, isRunning: false)
        let afterUpdate = (try? String(contentsOf: inlineURL, encoding: .utf8)) ?? ""
        check(afterUpdate.contains("listen 8203"), "编辑同行 server 块写入新内容")
        check(!afterUpdate.contains("listen 8202"), "编辑同行 server 块移除旧内容")
        check(afterUpdate.contains("include extra.conf;"), "编辑同行 server 块不破坏后续 include")
        let reparsed = NginxConfigParser.parseProjects(content: afterUpdate, sourceFile: inlineURL.path)
        checkEqual(reparsed.count, 1, "同行编辑后可重新解析 1 个项目")
        checkEqual(reparsed.first?.listenPorts, [8203], "同行编辑后端口")
    } else {
        check(false, "同行删除后应剩余一个项目")
    }
} catch {
    check(false, "同行多 server 块删除/编辑失败", "\(error)")
}
removeTempDir(inlineURL.deletingLastPathComponent())

let symlinkRoot = makeTempDir("nginx-symlink")
defer { removeTempDir(symlinkRoot) }
let symlinkMain = symlinkRoot.appendingPathComponent("nginx.conf")
writeFile(symlinkMain, """
worker_processes 1;
events { worker_connections 64; }
http {
    include enabled/*.conf;
}
""")
let availableDir = symlinkRoot.appendingPathComponent("available")
let enabledDir = symlinkRoot.appendingPathComponent("enabled")
let realSite = availableDir.appendingPathComponent("site.conf")
let originalSiteContent = """
server {
    listen 8301;
    server_name symlink.local;
    location / {
        root /tmp/symlink-a;
    }
}
"""
writeFile(realSite, originalSiteContent)
try? FileManager.default.createDirectory(at: enabledDir, withIntermediateDirectories: true)
let linkSite = enabledDir.appendingPathComponent("site.conf")
try? FileManager.default.createSymbolicLink(atPath: linkSite.path, withDestinationPath: "../available/site.conf")
let symlinkScan = NginxConfigScanner.projectScan(mainConfigPath: symlinkMain.path)
checkEqual(symlinkScan.projects.count, 1, "符号链接 include 项目可扫描")
if let symProject = symlinkScan.projects.first {
    checkEqual(symProject.sourceFile, linkSite.path, "符号链接项目 sourceFile 为 include 路径")
    do {
        let newBlock = """
        server {
            listen 8302;
            server_name symlink.local;
            location / {
                root /tmp/symlink-b;
            }
        }
        """
        let result = try NginxConfigManager.apply(.update(project: symProject, newBlockText: newBlock), nginxBinary: fakeApplyNginx.path, mainConfigPath: symlinkMain.path, isRunning: false)
        checkEqual(URL(fileURLWithPath: result.touchedFile).resolvingSymlinksInPath().path, URL(fileURLWithPath: realSite.path).resolvingSymlinksInPath().path, "符号链接编辑写入真实目标文件")
        check((try? FileManager.default.destinationOfSymbolicLink(atPath: linkSite.path)) != nil, "编辑后符号链接本身保留")
        let realContent = (try? String(contentsOf: realSite, encoding: .utf8)) ?? ""
        let linkContent = (try? String(contentsOf: linkSite, encoding: .utf8)) ?? ""
        check(realContent.contains("listen 8302"), "真实目标文件已更新")
        checkEqual(linkContent, realContent, "通过符号链接读取到新内容")
        let realBackup = availableDir.appendingPathComponent("site.conf.envsight.bak")
        checkEqual((try? String(contentsOf: realBackup, encoding: .utf8)) ?? "", originalSiteContent, "备份写在真实目标同目录")
        check(!FileManager.default.fileExists(atPath: enabledDir.appendingPathComponent("site.conf.envsight.bak").path), "不在符号链接目录生成备份")
    } catch {
        check(false, "符号链接项目编辑失败", "\(error)")
    }

    let failSubBin = symlinkRoot.appendingPathComponent("bin/nginx-fail-sub")
    writeExecutable(failSubBin, """
    #!/bin/sh
    if [ "$1" = "-t" ]; then
      if grep -q "INVALID_MARKER" "\(realSite.path)" 2>/dev/null; then
        echo "nginx: [emerg] unknown directive INVALID_MARKER" >&2
        exit 1
      fi
      exit 0
    fi
    exit 0
    """)
    let symlinkScan2 = NginxConfigScanner.projectScan(mainConfigPath: symlinkMain.path)
    if let symProject2 = symlinkScan2.projects.first {
        let beforeFail = (try? String(contentsOf: realSite, encoding: .utf8)) ?? ""
        let badBlock = """
        server {
            listen 8303;
            server_name symlink.local;
            location / {
                INVALID_MARKER;
            }
        }
        """
        do {
            _ = try NginxConfigManager.apply(.update(project: symProject2, newBlockText: badBlock), nginxBinary: failSubBin.path, mainConfigPath: symlinkMain.path, isRunning: false)
            check(false, "子配置 nginx -t 失败应抛错")
        } catch let error as NginxConfigError {
            let message = error.errorDescription ?? ""
            check(message.contains("已自动恢复原配置"), "子配置校验失败提示已恢复并复检", message)
        } catch {
            check(false, "子配置校验失败抛出 NginxConfigError", "\(error)")
        }
        let afterFail = (try? String(contentsOf: realSite, encoding: .utf8)) ?? ""
        checkEqual(afterFail, beforeFail, "子配置校验失败后真实目标恢复原内容")
        check((try? FileManager.default.destinationOfSymbolicLink(atPath: linkSite.path)) != nil, "校验失败恢复后符号链接仍保留")
    } else {
        check(false, "符号链接项目更新后应仍能扫描到")
    }
} else {
    check(false, "应能扫描到符号链接 include 项目")
}

// 子配置校验失败且恢复写入也失败时，必须明确报告文件可能仍处于修改状态与备份路径
let rollbackRoot = makeTempDir("nginx-rollback-fail")
defer { removeTempDir(rollbackRoot) }
let rollbackMain = rollbackRoot.appendingPathComponent("nginx.conf")
writeFile(rollbackMain, """
worker_processes 1;
events { worker_connections 64; }
http {
    include sites/*.conf;
}
""")
let rollbackSites = rollbackRoot.appendingPathComponent("sites")
let rollbackSite = rollbackSites.appendingPathComponent("site.conf")
writeFile(rollbackSite, "server {\n    listen 8501;\n    server_name r.local;\n    location / {\n        root /tmp/r1;\n    }\n}\n")
let lockBin = rollbackRoot.appendingPathComponent("bin/nginx-lock")
writeExecutable(lockBin, """
#!/bin/sh
if [ "$1" = "-t" ]; then
  chmod 500 "\(rollbackSites.path)"
  chmod 400 "\(rollbackSite.path)"
  echo "nginx: [emerg] forced failure" >&2
  exit 1
fi
exit 0
""")
let rollbackScan = NginxConfigScanner.projectScan(mainConfigPath: rollbackMain.path)
if let rollbackProject = rollbackScan.projects.first {
    let newBlock = """
    server {
        listen 8502;
        server_name r.local;
        location / {
            root /tmp/r2;
        }
    }
    """
    do {
        _ = try NginxConfigManager.apply(.update(project: rollbackProject, newBlockText: newBlock), nginxBinary: lockBin.path, mainConfigPath: rollbackMain.path, isRunning: false)
        check(false, "恢复写入失败时应抛出 rollbackFailed")
    } catch let error as NginxConfigError {
        let message = error.errorDescription ?? ""
        check(message.contains("自动恢复原配置失败"), "恢复失败错误信息说明恢复失败", message)
        check(message.contains("可能仍处于修改状态"), "恢复失败错误信息提示文件仍处于修改状态", message)
        check(message.contains("site.conf.envsight.bak"), "恢复失败错误信息给出备份路径", message)
    } catch {
        check(false, "恢复失败抛出 NginxConfigError", "\(error)")
    }
    try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: rollbackSites.path)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: rollbackSite.path)
} else {
    check(false, "应能扫描到回滚失败测试项目")
}

let sentinelDir = makeTempDir("nginx-tempfile")
defer { removeTempDir(sentinelDir) }
let sentinelMain = sentinelDir.appendingPathComponent("nginx.conf")
writeFile(sentinelMain, "worker_processes 1;\nevents { worker_connections 64; }\nhttp {\n    server { listen 8401; server_name old.local; location / { root /tmp/old; } }\n}\n")
let fixedTemp = sentinelDir.appendingPathComponent("nginx.conf.envsight-test")
writeFile(fixedTemp, "KEEP_ME")
do {
    let draft = NginxServerDraft(port: 8402, serverName: "new.local", locations: [NginxLocationDraft(path: "/", kind: .root, target: "/tmp/new", indexFile: "")])
    _ = try NginxConfigManager.apply(.add(draft: draft, configPath: sentinelMain.path), nginxBinary: fakeApplyNginx.path, mainConfigPath: sentinelMain.path, isRunning: false)
    let sentinelContent = (try? String(contentsOf: fixedTemp, encoding: .utf8)) ?? ""
    checkEqual(sentinelContent, "KEEP_ME", "固定旧名临时文件不被覆盖或删除")
    let leftovers = (try? FileManager.default.contentsOfDirectory(atPath: sentinelDir.path))?.filter { $0.contains(".envsight-test-") } ?? []
    checkEqual(leftovers, [], "本次临时校验文件已清理")
} catch {
    check(false, "临时校验文件回归场景失败", "\(error)")
}

// 缩进回归：相对缩进 rawText 与原样连续保存字节不变
let indentRoot = makeTempDir("nginx-indent")
defer { removeTempDir(indentRoot) }
let indentURL = indentRoot.appendingPathComponent("nginx.conf")
let indentConfig = """
worker_processes 1;
events { worker_connections 64; }
http {
    server {
        listen       8701;
        server_name  localhost;
        location / {
            root   /tmp/indent-a;
            index  index.html;
        }
    }
}
"""
writeFile(indentURL, indentConfig)
let indentProjects = NginxConfigParser.parseProjects(content: indentConfig, sourceFile: indentURL.path)
checkEqual(indentProjects.count, 1, "缩进回归测试解析出 1 个项目")
if let indentProject = indentProjects.first {
    checkEqual(indentProject.rawText, "server {\n    listen       8701;\n    server_name  localhost;\n    location / {\n        root   /tmp/indent-a;\n        index  index.html;\n    }\n}", "rawText 为相对缩进而非原配置绝对缩进")
    do {
        _ = try NginxConfigManager.apply(.update(project: indentProject, newBlockText: indentProject.rawText), nginxBinary: fakeApplyNginx.path, mainConfigPath: indentURL.path, isRunning: false)
        let afterFirst = (try? String(contentsOf: indentURL, encoding: .utf8)) ?? ""
        checkEqual(afterFirst, indentConfig, "原样保存一次文件字节不变")
        _ = try NginxConfigManager.apply(.update(project: indentProject, newBlockText: indentProject.rawText), nginxBinary: fakeApplyNginx.path, mainConfigPath: indentURL.path, isRunning: false)
        let afterSecond = (try? String(contentsOf: indentURL, encoding: .utf8)) ?? ""
        checkEqual(afterSecond, indentConfig, "原样连续保存两次文件字节不变")
    } catch {
        check(false, "原样连续保存失败", "\(error)")
    }
} else {
    check(false, "应能解析缩进回归项目")
}

// 链接目录 + 相对 ../ 目标的符号链接解析
let dirLinkRoot = makeTempDir("nginx-dir-symlink")
defer { removeTempDir(dirLinkRoot) }
writeFile(dirLinkRoot.appendingPathComponent("nginx.conf"), """
worker_processes 1;
events { worker_connections 64; }
http {
    include enabled/*.conf;
}
""")
let actualEnabled = dirLinkRoot.appendingPathComponent("actual/enabled")
let actualAvailable = dirLinkRoot.appendingPathComponent("actual/available")
try? FileManager.default.createDirectory(at: actualEnabled, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: actualAvailable, withIntermediateDirectories: true)
let dirLinkRealSite = actualAvailable.appendingPathComponent("site.conf")
let dirLinkOriginal = "server {\n    listen 8711;\n    server_name dirlink.local;\n    location / {\n        root /tmp/dirlink-a;\n    }\n}\n"
writeFile(dirLinkRealSite, dirLinkOriginal)
let dirLinkFile = actualEnabled.appendingPathComponent("site.conf")
try? FileManager.default.createSymbolicLink(atPath: dirLinkFile.path, withDestinationPath: "../available/site.conf")
let dirLinkDecoy = dirLinkRoot.appendingPathComponent("available/site.conf")
let decoyContent = "server {\n    listen 8799;\n    server_name decoy.local;\n    location / {\n        root /tmp/decoy;\n    }\n}\n"
writeFile(dirLinkDecoy, decoyContent)
let dirLinkEnabled = dirLinkRoot.appendingPathComponent("enabled")
try? FileManager.default.createSymbolicLink(atPath: dirLinkEnabled.path, withDestinationPath: "actual/enabled")
let dirLinkScan = NginxConfigScanner.projectScan(mainConfigPath: dirLinkRoot.appendingPathComponent("nginx.conf").path)
checkEqual(dirLinkScan.projects.count, 1, "链接目录中的符号链接项目可扫描")
if let dirLinkProject = dirLinkScan.projects.first {
    checkEqual(dirLinkProject.listenPorts, [8711], "扫描读取真实配置")
    do {
        let newBlock = "server {\n    listen 8712;\n    server_name dirlink.local;\n    location / {\n        root /tmp/dirlink-b;\n    }\n}\n"
        let result = try NginxConfigManager.apply(.update(project: dirLinkProject, newBlockText: newBlock), nginxBinary: fakeApplyNginx.path, mainConfigPath: dirLinkRoot.appendingPathComponent("nginx.conf").path, isRunning: false)
        let expectedReal = URL(fileURLWithPath: dirLinkRealSite.path).resolvingSymlinksInPath().standardizedFileURL.path
        let actualTouched = URL(fileURLWithPath: result.touchedFile).resolvingSymlinksInPath().standardizedFileURL.path
        checkEqual(actualTouched, expectedReal, "链接目录 + 相对 .. 解析到真实目标")
        let realAfter = (try? String(contentsOf: dirLinkRealSite, encoding: .utf8)) ?? ""
        check(realAfter.contains("listen 8712"), "真实目标文件已更新")
        let decoyAfter = (try? String(contentsOf: dirLinkDecoy, encoding: .utf8)) ?? ""
        checkEqual(decoyAfter, decoyContent, "词法拼接的诱饵文件未被改动")
        check((try? FileManager.default.destinationOfSymbolicLink(atPath: dirLinkEnabled.path)) != nil, "父目录符号链接保留")
        check((try? FileManager.default.destinationOfSymbolicLink(atPath: dirLinkFile.path)) != nil, "文件符号链接保留")
        check(FileManager.default.fileExists(atPath: actualAvailable.appendingPathComponent("site.conf.envsight.bak").path), "备份写在真实目标目录")
    } catch {
        check(false, "链接目录符号链接编辑失败", "\(error)")
    }
} else {
    check(false, "应扫描到链接目录中的项目")
}

// 单行/压缩 http 块的新增、编辑、删除
let singleRoot = makeTempDir("nginx-singleline")
defer { removeTempDir(singleRoot) }
let singleURL = singleRoot.appendingPathComponent("nginx.conf")
let singleConfig = "worker_processes 1;\nevents { worker_connections 64; }\nhttp { server { listen 8611; server_name single.local; location / { root /tmp/single-a; } } include extra.conf; }\n"
writeFile(singleURL, singleConfig)
writeFile(singleRoot.appendingPathComponent("extra.conf"), "# extra\n")
let singleProjects = NginxConfigParser.parseProjects(content: singleConfig, sourceFile: singleURL.path)
checkEqual(singleProjects.count, 1, "单行 http 配置解析出 1 个项目")
do {
    let draft = NginxServerDraft(port: 8612, serverName: "single.local", locations: [NginxLocationDraft(path: "/", kind: .root, target: "/tmp/single-b", indexFile: "index.html")])
    _ = try NginxConfigManager.apply(.add(draft: draft, configPath: singleURL.path), nginxBinary: fakeApplyNginx.path, mainConfigPath: singleURL.path, isRunning: false)
    let afterAdd = (try? String(contentsOf: singleURL, encoding: .utf8)) ?? ""
    let addedProjects = NginxConfigParser.parseProjects(content: afterAdd, sourceFile: singleURL.path)
    checkEqual(addedProjects.count, 2, "单行 http 新增项目后解析出 2 个项目")
    checkEqual(Set(addedProjects.flatMap(\.listenPorts)), Set([8611, 8612]), "单行 http 新增项目端口")
    check(afterAdd.contains("http { server { listen 8611;"), "单行 http 原有内容保留在同一行开头")
    check(afterAdd.contains("include extra.conf;"), "单行 http 同行 include 保留")
    if let added = addedProjects.first(where: { $0.listenPorts == [8612] }) {
        let newBlock = "server {\n    listen 8613;\n    server_name single.local;\n    location / {\n        root /tmp/single-c;\n    }\n}\n"
        _ = try NginxConfigManager.apply(.update(project: added, newBlockText: newBlock), nginxBinary: fakeApplyNginx.path, mainConfigPath: singleURL.path, isRunning: false)
        let afterUpdate = (try? String(contentsOf: singleURL, encoding: .utf8)) ?? ""
        let updatedProjects = NginxConfigParser.parseProjects(content: afterUpdate, sourceFile: singleURL.path)
        checkEqual(Set(updatedProjects.flatMap(\.listenPorts)), Set([8611, 8613]), "单行 http 新增的项目可编辑")
        if let updated = updatedProjects.first(where: { $0.listenPorts == [8613] }) {
            _ = try NginxConfigManager.apply(.delete(project: updated), nginxBinary: fakeApplyNginx.path, mainConfigPath: singleURL.path, isRunning: false)
            let afterDelete = (try? String(contentsOf: singleURL, encoding: .utf8)) ?? ""
            let remaining = NginxConfigParser.parseProjects(content: afterDelete, sourceFile: singleURL.path)
            checkEqual(remaining.count, 1, "单行 http 新增的项目可删除")
            checkEqual(remaining.first?.listenPorts, [8611], "单行 http 删除后保留原项目")
            check(afterDelete.contains("include extra.conf;"), "单行 http 删除后 include 保留")
        } else {
            check(false, "应能解析到单行 http 中更新后的项目")
        }
    } else {
        check(false, "应能解析到单行 http 中新增的项目")
    }
} catch {
    check(false, "单行 http 新增/编辑/删除失败", "\(error)")
}

// MARK: - 汇总

print("\n────────────────────────────────────")
print("测试完成：通过 \(passedCount) 项，失败 \(failedCount) 项")
print("────────────────────────────────────")
exit(failedCount == 0 ? 0 : 1)
