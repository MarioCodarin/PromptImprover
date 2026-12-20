import Foundation
import Security
import PromptCore

@MainActor
final class EndpointStore: ObservableObject {
    @Published var endpoints: [Endpoint] { didSet { save() } }
    @Published var selectedID: UUID? { didSet { save() } }
    /// Which endpoints have a key, so views don't hit the Keychain on every render.
    @Published private(set) var keyed: Set<UUID> = []

    private let defaultsKey = "endpoints.v1"
    private let selectedKey = "endpoints.selected.v1"
    private let migratedKey = "endpoints.orcaMigrated.v1"

    init() {
        let d = UserDefaults.standard
        var list: [Endpoint]
        var selected: UUID?
        if let data = d.data(forKey: defaultsKey),
           let stored = try? JSONDecoder().decode([Endpoint].self, from: data), !stored.isEmpty {
            list = stored
            selected = d.string(forKey: selectedKey).flatMap(UUID.init) ?? list.first?.id
            // Fresh installs start on OrcaRouter. An existing install that still has the stock,
            // unmodified OpenAI default is moved over once: a stored key is kept on its own
            // endpoint (never sent to a new host) and OrcaRouter is added beside it; an unkeyed
            // stock default is replaced by a fresh UUID so a Keychain item we could not read (for
            // example a denied prompt) can never attach to the new host. Custom endpoints are
            // left alone.
            if !d.bool(forKey: migratedKey) {
                d.set(true, forKey: migratedKey)
                if let i = list.firstIndex(where: {
                    $0.name == Endpoint.openAI.name && $0.baseURL == Endpoint.openAI.baseURL
                        && $0.format == .openAI
                }) {
                    let old = list[i]
                    if Keychain.get(old.id.uuidString) != nil {
                        if let j = list.firstIndex(where: { $0.isOrcaRouter }) {
                            if selected == old.id { selected = list[j].id }
                        } else {
                            let orca = Endpoint.orcaRouter
                            list.append(orca)
                            if selected == old.id { selected = orca.id }
                        }
                    } else {
                        let orca = Endpoint.orcaRouter
                        list[i] = orca
                        if selected == old.id { selected = orca.id }
                    }
                }
            }
        } else {
            list = [.orcaRouter]
            selected = list.first?.id
            d.set(true, forKey: migratedKey)   // a fresh install is already on OrcaRouter
        }
        endpoints = list
        selectedID = selected ?? list.first?.id
        keyed = Set(list.map(\.id).filter { Keychain.get($0.uuidString) != nil })
        // `didSet` does not run during init, so persist the freshly generated default endpoint and
        // its selected id now; otherwise the first relaunch would mint a new UUID and orphan the key.
        save()
    }

    func hasKey(_ e: Endpoint) -> Bool { keyed.contains(e.id) }

    var selected: Endpoint? {
        endpoints.first { $0.id == selectedID } ?? endpoints.first
    }

    func update(_ e: Endpoint) {
        if let i = endpoints.firstIndex(where: { $0.id == e.id }) { endpoints[i] = e }
    }

    func add(_ preset: Endpoint) -> Endpoint {
        var e = preset
        e.id = UUID()
        endpoints.append(e)
        return e
    }

    func remove(_ e: Endpoint) {
        endpoints.removeAll { $0.id == e.id }
        Keychain.delete(e.id.uuidString)
        setKeyed(e.id, false)
        if endpoints.isEmpty { _ = add(.orcaRouter) }   // fresh id, so no stale key can attach to it
        if selectedID == e.id || !endpoints.contains(where: { $0.id == selectedID }) { selectedID = endpoints.first?.id }
    }

    func select(_ e: Endpoint, model: String) {
        var c = e
        c.selectedModel = model
        update(c)
        selectedID = e.id
    }

    /// Fetches /models, stores them, keeps the current pick if it still exists.
    @discardableResult
    func refreshModels(_ e: Endpoint) async throws -> Endpoint {
        guard let key = apiKey(for: e) else { throw LLMError.missingKey }
        let models = try await LLMClient(endpoint: e, apiKey: key).listModels()
        guard !models.isEmpty else { throw LLMError.api("The endpoint returned no models.") }
        return applyModels(models, to: try unchanged(e))
    }

    /// Fetches the catalog with a key that has not been stored yet, then saves the key on success.
    /// Used by the inline connect card and by Test & fetch models in Settings so a typo never
    /// overwrites a working key or hides the form. The endpoint is re-read after the await: a key
    /// entered for one host is never saved if the form was pointed at another host meanwhile.
    @discardableResult
    func connect(_ e: Endpoint, apiKey key: String) async throws -> Endpoint {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LLMError.missingKey }
        let models = try await LLMClient(endpoint: e, apiKey: trimmed).listModels()
        guard !models.isEmpty else { throw LLMError.api("The endpoint returned no models.") }
        let current = try unchanged(e)
        guard setAPIKey(trimmed, for: current) else {
            throw LLMError.api("Couldn't save the API key to the macOS Keychain.")
        }
        return applyModels(models, to: current)
    }

    /// Re-reads the endpoint after an await and refuses to attach results to a different URL.
    private func unchanged(_ e: Endpoint) throws -> Endpoint {
        guard let current = endpoints.first(where: { $0.id == e.id }) else {
            throw LLMError.api("That endpoint was removed.")
        }
        guard current.requestBase == e.requestBase else {
            throw LLMError.api("The endpoint changed during the request. Try again.")
        }
        return current
    }

    /// Stores a fetched catalog and keeps or picks a model. OrcaRouter always offers its auto router
    /// first, so a fresh key has a working default even before the user studies 170 model ids.
    private func applyModels(_ fetched: [String], to e: Endpoint) -> Endpoint {
        var c = e
        var models = fetched
        if e.isOrcaRouter {
            models.removeAll { $0 == "orcarouter/auto" }
            models.insert("orcarouter/auto", at: 0)
        }
        c.models = models
        if c.selectedModel.map({ !models.contains($0) }) ?? true {
            c.selectedModel = e.isOrcaRouter ? "orcarouter/auto" : models.first
        }
        update(c)
        return c
    }

    func apiKey(for e: Endpoint) -> String? { Keychain.get(e.id.uuidString) }

    /// Stores or clears the key. Returns whether the Keychain now holds what was asked for.
    ///
    /// The caller marks the endpoint keyed from this result. It used to insert into `keyed`
    /// unconditionally, so a Keychain refusal left the UI claiming a key that no request could
    /// read, and the failure surfaced much later as "add your API key" on a screen that said one
    /// was saved.
    @discardableResult
    func setAPIKey(_ key: String, for e: Endpoint) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard endpoints.contains(where: { $0.id == e.id }) else { return false }   // never resurrect a removed endpoint's key
        if trimmed.isEmpty {
            Keychain.delete(e.id.uuidString)
            setKeyed(e.id, false)
            return true
        }
        guard Keychain.set(trimmed, for: e.id.uuidString) else { return false }
        setKeyed(e.id, true)
        return true
    }

    /// Publishes only when membership actually changes, so redundant updates cannot invalidate
    /// every view observing the store.
    private func setKeyed(_ id: UUID, _ present: Bool) {
        if present, !keyed.contains(id) { keyed.insert(id) }
        if !present, keyed.contains(id) { keyed.remove(id) }
    }

    private func save() {
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(endpoints) { d.set(data, forKey: defaultsKey) }
        d.set(selectedID?.uuidString, forKey: selectedKey)
    }
}

/// Minimal Keychain wrapper — API keys never touch UserDefaults.
enum Keychain {
    private static let service = "local.PromptImprover.apikeys"

    /// Writes the key. Returns whether the Keychain accepted it.
    ///
    /// The `SecItemAdd` status used to be discarded, so a refused write was indistinguishable
    /// from a stored one and the UI showed "saved" for a key no request could read.
    @discardableResult
    static func set(_ value: String, for account: String) -> Bool {
        delete(account)
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func get(_ account: String) -> String? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(_ account: String) {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(q as CFDictionary)
    }
}
