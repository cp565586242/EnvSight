import SwiftUI
import EnvSightCore

enum PackageTab: String, CaseIterable, Identifiable {
    case node
    case npm
    case brew

    var id: String { rawValue }

    var title: String {
        switch self {
        case .node: return "Node 版本"
        case .npm: return "npm 全局包"
        case .brew: return "Homebrew 软件"
        }
    }

    var symbol: String {
        switch self {
        case .node: return "cube"
        case .npm: return "shippingbox"
        case .brew: return "cup.and.saucer"
        }
    }
}

enum NodeReleaseFilter: String, CaseIterable, Identifiable {
    case recent
    case lts
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: return "主流版本"
        case .lts: return "LTS 长期支持"
        case .all: return "全部系列"
        }
    }
}

enum CatalogLoadState: Equatable {
    case idle
    case loading
    case loaded
    case failed(String)

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    var isLoaded: Bool {
        if case .loaded = self { return true }
        return false
    }

    var errorMessage: String? {
        if case .failed(let message) = self { return message }
        return nil
    }
}

final class PackageCenterModel: ObservableObject {
    @Published var selectedTab: PackageTab = .node

    // Node 在线版本
    @Published var nodeReleases: [NodeRelease] = []
    @Published var nodeState: CatalogLoadState = .idle
    @Published var nodeFilter: NodeReleaseFilter = .recent

    // npm 最新版本 & 搜索
    @Published var npmLatestByName: [String: NpmPackageInfo] = [:]
    @Published var npmLatestState: CatalogLoadState = .idle
    @Published var npmSearchText: String = ""
    @Published var npmSearchResults: [NpmPackageInfo] = []
    @Published var npmSearchState: CatalogLoadState = .idle
    @Published var npmHasSearched = false
    @Published var npmSearchQueryUsed = ""

    // Homebrew 最新版本 & 搜索
    @Published var brewInfoByName: [String: BrewFormulaInfo] = [:]
    @Published var brewCatalogState: CatalogLoadState = .idle
    @Published var brewSearchText: String = ""
    @Published var brewSearchResults: [String] = []
    @Published var brewSearchState: CatalogLoadState = .idle
    @Published var brewHasSearched = false
    @Published var brewSearchQueryUsed = ""

    // 目标 Node（nil = 自动跟随当前 PATH）
    @Published var selectedNodeVersion: String?

    @Published var isRefreshing = false
    @Published var lastUpdated: Date?

    private var refreshGeneration = 0
    private var npmSearchGeneration = 0
    private var brewSearchGeneration = 0

    // MARK: - Node 版本派生

    private func nodeMajor(of release: NodeRelease) -> Int {
        VersionComparator.parse(release.version)?.numbers.first ?? 0
    }

    /// 每个主版本只保留最新稳定补丁版本。
    var nodeMajorReleases: [NodeRelease] {
        var seen = Set<Int>()
        var result: [NodeRelease] = []
        for release in nodeReleases {
            let major = nodeMajor(of: release)
            guard major > 0 else { continue }
            if seen.insert(major).inserted {
                result.append(release)
            }
        }
        return result
    }

    var nodeRecentReleases: [NodeRelease] {
        nodeMajorReleases.filter { nodeMajor(of: $0) >= 18 }
    }

    var nodeLTSReleases: [NodeRelease] {
        nodeMajorReleases.filter { $0.isLTS && nodeMajor(of: $0) >= 18 }
    }

    func nodeFilterCount(_ filter: NodeReleaseFilter) -> Int {
        switch filter {
        case .recent: return nodeRecentReleases.count
        case .lts: return nodeLTSReleases.count
        case .all: return nodeMajorReleases.count
        }
    }

    var filteredNodeReleases: [NodeRelease] {
        switch nodeFilter {
        case .recent: return nodeRecentReleases
        case .lts: return nodeLTSReleases
        case .all: return nodeMajorReleases
        }
    }

    // MARK: - 更新判断

    func updateAvailable(installed: String, latest: String?) -> Bool {
        guard let latest, !latest.isEmpty else { return false }
        return VersionComparator.compare(latest, installed) > 0
    }

    func brewLatestVersion(for record: BrewFormulaRecord) -> String? {
        brewInfoByName[record.name]?.version ?? record.latestVersion
    }

    func brewNeedsUpdate(_ record: BrewFormulaRecord) -> Bool {
        if record.outdated { return true }
        guard let latest = brewLatestVersion(for: record), let installed = record.primaryVersion else { return false }
        return VersionComparator.compare(latest, installed) > 0
    }

    func normalizeTarget(availableVersions: [String]) {
        if let selectedNodeVersion, !availableVersions.contains(selectedNodeVersion) {
            self.selectedNodeVersion = nil
        }
    }

    // MARK: - 加载与刷新

    func loadIfNeeded(snapshot: ScanSnapshot) {
        normalizeTarget(availableVersions: snapshot.nodeManager.versions.map(\.version))
        guard !isRefreshing, nodeState == .idle, npmLatestState == .idle, brewCatalogState == .idle else { return }
        refresh(snapshot: snapshot)
    }

    func refresh(snapshot: ScanSnapshot) {
        guard !isRefreshing else { return }
        refreshGeneration += 1
        let generation = refreshGeneration
        isRefreshing = true
        nodeState = .loading
        npmLatestState = .loading

        let brewInstalled = snapshot.brewInstalled
        let brewPath = snapshot.brewExecutablePath
        if brewInstalled, brewPath != nil {
            brewCatalogState = .loading
        } else {
            brewCatalogState = .loaded
            brewInfoByName = [:]
        }

        let registries = PackageCatalogService.registryBaseURLs(currentURL: snapshot.registry.currentURL)
        var npmNameSet = Set(NpmRecommendedCatalog.all.map(\.name))
        for version in snapshot.nodeManager.versions {
            for package in version.globalPackages {
                npmNameSet.insert(package.name)
            }
        }
        let npmNames = npmNameSet.sorted()
        let brewNames = BrewRecommendedCatalog.all.map(\.name)

        let group = DispatchGroup()

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = PackageCatalogService.fetchNodeReleases()
            DispatchQueue.main.async {
                defer { group.leave() }
                guard let self, generation == self.refreshGeneration else { return }
                switch result {
                case .success(let releases):
                    self.nodeReleases = releases
                    self.nodeState = .loaded
                case .failure(let error):
                    self.nodeState = .failed(error.message)
                }
            }
        }

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = PackageCatalogService.fetchNpmLatest(names: npmNames, registries: registries)
            DispatchQueue.main.async {
                defer { group.leave() }
                guard let self, generation == self.refreshGeneration else { return }
                switch result {
                case .success(let map):
                    self.npmLatestByName = map
                    self.npmLatestState = .loaded
                case .failure(let error):
                    self.npmLatestState = .failed(error.message)
                }
            }
        }

        if brewInstalled, let brewPath {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let result = PackageCatalogService.fetchBrewInfo(formulae: brewNames, brewPath: brewPath)
                DispatchQueue.main.async {
                    defer { group.leave() }
                    guard let self, generation == self.refreshGeneration else { return }
                    switch result {
                    case .success(let map):
                        self.brewInfoByName = map
                        self.brewCatalogState = .loaded
                    case .failure(let error):
                        self.brewCatalogState = .failed(error.message)
                    }
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self, generation == self.refreshGeneration else { return }
            self.isRefreshing = false
            self.lastUpdated = Date()
        }
    }

    // MARK: - npm 搜索

    func searchNpm(snapshot: ScanSnapshot) {
        let query = npmSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            resetNpmSearch()
            return
        }
        npmSearchGeneration += 1
        let generation = npmSearchGeneration
        npmHasSearched = true
        npmSearchQueryUsed = query
        npmSearchResults = []
        guard PackageValidator.isValidNpmSearchQuery(query) else {
            npmSearchState = .failed("搜索词需为 1–80 个字符，仅支持文字、数字与 @ . _ / + - 等符号")
            return
        }
        npmSearchState = .loading
        let registries = PackageCatalogService.registryBaseURLs(currentURL: snapshot.registry.currentURL)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = PackageCatalogService.fetchNpmSearch(query: query, registries: registries)
            DispatchQueue.main.async {
                guard let self, generation == self.npmSearchGeneration else { return }
                switch result {
                case .success(let items):
                    self.npmSearchResults = items
                    self.npmSearchState = .loaded
                case .failure(let error):
                    self.npmSearchResults = []
                    self.npmSearchState = .failed(error.message)
                }
            }
        }
    }

    func resetNpmSearch() {
        npmSearchGeneration += 1
        npmSearchText = ""
        npmSearchResults = []
        npmSearchState = .idle
        npmHasSearched = false
        npmSearchQueryUsed = ""
    }

    // MARK: - Homebrew 搜索

    func searchBrew(snapshot: ScanSnapshot) {
        let query = brewSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            resetBrewSearch()
            return
        }
        brewSearchGeneration += 1
        let generation = brewSearchGeneration
        brewHasSearched = true
        brewSearchQueryUsed = query
        brewSearchResults = []
        guard PackageValidator.isValidBrewSearchQuery(query) else {
            brewSearchState = .failed("搜索词需为 1–64 位字母、数字或 @ . _ + -，且以字母或数字开头")
            return
        }
        guard snapshot.brewInstalled, let brewPath = snapshot.brewExecutablePath else {
            brewSearchState = .failed("未检测到 Homebrew，无法搜索")
            return
        }
        brewSearchState = .loading
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = PackageCatalogService.searchBrewFormulae(query: query, brewPath: brewPath)
            DispatchQueue.main.async {
                guard let self, generation == self.brewSearchGeneration else { return }
                switch result {
                case .success(let names):
                    self.brewSearchResults = names
                    self.brewSearchState = .loaded
                case .failure(let error):
                    self.brewSearchResults = []
                    self.brewSearchState = .failed(error.message)
                }
            }
        }
    }

    func resetBrewSearch() {
        brewSearchGeneration += 1
        brewSearchText = ""
        brewSearchResults = []
        brewSearchState = .idle
        brewHasSearched = false
        brewSearchQueryUsed = ""
    }
}
