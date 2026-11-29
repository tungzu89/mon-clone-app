import Foundation

enum ProxyKind: String, Codable, CaseIterable, Identifiable {
    case none
    case http
    case socks5
    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "Không proxy (IP nhà)"
        case .http: return "HTTP CONNECT"
        case .socks5: return "SOCKS5"
        }
    }
}

/// One compartment = one Muse account.
/// `id` doubles as the WKWebsiteDataStore identifier, so each profile gets a
/// persistent, fully separate cookie/storage jar on disk (iOS 17+).
struct Profile: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var startURL: String
    var proxyKind: ProxyKind
    var proxyHost: String
    var proxyPort: Int
    var proxyUser: String
    var proxyPass: String

    init(id: UUID = UUID(),
         name: String,
         startURL: String = "https://muse.ai",
         proxyKind: ProxyKind = .none,
         proxyHost: String = "",
         proxyPort: Int = 1080,
         proxyUser: String = "",
         proxyPass: String = "") {
        self.id = id
        self.name = name
        self.startURL = startURL
        self.proxyKind = proxyKind
        self.proxyHost = proxyHost
        self.proxyPort = proxyPort
        self.proxyUser = proxyUser
        self.proxyPass = proxyPass
    }

    var hasProxy: Bool { proxyKind != .none && !proxyHost.isEmpty && proxyPort > 0 }
}

final class ProfileStore: ObservableObject {
    @Published var profiles: [Profile] = [] {
        didSet { save() }
    }
    @Published var selectedID: UUID?

    private var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("MonClone", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profiles.json")
    }

    init() {
        load()
        if profiles.isEmpty {
            // First run: seed the three Mon team compartments.
            profiles = [
                Profile(name: "MonZ"),
                Profile(name: "MonX"),
                Profile(name: "MonY")
            ]
        }
        if selectedID == nil { selectedID = profiles.first?.id }
    }

    var selected: Profile? {
        profiles.first { $0.id == selectedID } ?? profiles.first
    }

    func add(_ p: Profile) {
        profiles.append(p)
        selectedID = p.id
    }

    func update(_ p: Profile) {
        if let i = profiles.firstIndex(where: { $0.id == p.id }) {
            profiles[i] = p
        }
    }

    func remove(_ p: Profile) {
        profiles.removeAll { $0.id == p.id }
        if selectedID == p.id { selectedID = profiles.first?.id }
    }

    private func save() {
        guard !profiles.isEmpty || FileManager.default.fileExists(atPath: fileURL.path) else { return }
        if let data = try? JSONEncoder().encode(profiles) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }

    private func load() {
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([Profile].self, from: data) {
            profiles = decoded
        }
    }
}
