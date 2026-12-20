import SwiftUI
import PromptCore

// Plain ObservableObjects instead of @State: the Command Line Tools SDK lacks the SwiftUI macro plugin.
final class SettingsUI: ObservableObject { @Published var editingID: UUID? }

/// Only editor-local UI state. The endpoint itself is edited directly in the store (no stale copy).
final class EditorModel: ObservableObject {
    let id: UUID
    @Published var key = ""
    @Published var savedKey = ""
    /// The origin (scheme + host + port) the current saved or drafted key was entered for.
    @Published var keyOrigin: String?
    /// True when the endpoint already had a valid origin when the editor opened; a brand-new
    /// endpoint may be typed URL-first or key-first without its draft being cleared mid-typing.
    @Published var originLocked = false
    @Published var reveal = false
    @Published var query = ""
    @Published var status: (ok: Bool, text: String)?
    @Published var loading = false
    init(id: UUID) { self.id = id }
}

struct SettingsView: View {
    // First run lands on Endpoints: that is where the API key goes. Remembered after that.
    @AppStorage("settings.tab") private var tab = "endpoints"

    var body: some View {
        TabView(selection: $tab) {
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }.tag("general")
            ProfileSettings()
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }.tag("profile")
            EndpointsSettings()
                .tabItem { Label("Endpoints", systemImage: "key") }.tag("endpoints")
            FeedbackSettings()
                .tabItem { Label("Feedback", systemImage: "hand.thumbsup") }.tag("feedback")
        }
        .tint(.spark)
        .frame(width: 700, height: 540)
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @StateObject private var login = LoginItem()
    @EnvironmentObject var vm: ImproverViewModel

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    LogoMark(size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Prompt Improver").font(.system(size: 16, weight: .semibold))
                        Text("Lives in your menu bar. Click the icon to open it.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Startup") {
                Toggle("Open at login", isOn: Binding(get: { login.isEnabled || login.needsApproval },
                                                      set: { login.set($0) }))
                if login.needsApproval {
                    HStack {
                        Label("macOS needs your approval in Login Items.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.orange)
                        Spacer()
                        Button("Open Login Items") { login.openSystemSettings() }.controlSize(.small)
                    }
                }
                if let err = login.lastError {
                    Text(err).font(.caption).foregroundStyle(.red)
                }
            }

            Section("Quality") {
                Picker("Depth", selection: $vm.rigor) {
                    ForEach(Rigor.allCases) { r in Text(r.rawValue).tag(r) }
                }
                .pickerStyle(.segmented)
                Text(vm.rigor.blurb)
                    .font(.caption).foregroundStyle(.secondary)
                Text("Deeper settings cost more model calls. The structural check always runs; it is local and free.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Button("Quit Prompt Improver", role: .destructive) { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
        }
    }
}

// MARK: - Profile

private struct ProfileSettings: View {
    @EnvironmentObject var profiles: ProfileStore

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Avatar(initials: profiles.profile.initials, size: 52)
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("", text: $profiles.profile.name, prompt: Text("Your name"))
                            .textFieldStyle(.plain)
                            .font(.system(size: 20, weight: .semibold))
                        TextField("", text: $profiles.profile.role, prompt: Text("What you do, e.g. product designer, student, founder"))
                            .textFieldStyle(.plain)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            } footer: {
                Text("Saved on this Mac. Everything except your name is sent to your active endpoint with each request, so prompts fit you and the app skips questions this profile already answers.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Style") {
                Picker("Expertise", selection: $profiles.profile.expertise) {
                    ForEach(UserProfile.Expertise.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Picker("Tone", selection: $profiles.profile.tone) {
                    ForEach(UserProfile.Tone.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Picker("Detail", selection: $profiles.profile.detail) {
                    ForEach(UserProfile.Detail.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Picker("Prompt language", selection: $profiles.profile.language) {
                    ForEach(UserProfile.languages, id: \.self) { Text($0).tag($0) }
                }
                HStack {
                    TextField("Usual agent / app", text: $profiles.profile.defaultAgent, prompt: Text("e.g. Claude Code"))
                    Menu {
                        ForEach(UserProfile.agents, id: \.self) { a in Button(a) { profiles.profile.defaultAgent = a } }
                    } label: { Image(systemName: "chevron.down") }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                }
            }

            Section {
                TextEditor(text: $profiles.profile.customInstructions)
                    .font(.system(size: 13))
                    .frame(minHeight: 70)
                    .scrollContentBackground(.hidden)
            } header: {
                Text("Always include")
            } footer: {
                Text("Rules for every prompt, e.g. \"cite sources\", \"output in Markdown tables\", \"assume EU context\".")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle("Learn from my ratings", isOn: $profiles.profile.learnFromFeedback)
                DisclosureGroup("What the model sees") {
                    Text(profiles.contextBlock().map { "<user_profile>\n\($0)\n</user_profile>" } ?? "")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct Avatar: View {
    let initials: String
    var size: CGFloat = 24
    var body: some View {
        Group {
            if initials == "?" { Image(systemName: "person.fill") } else { Text(initials) }
        }
            .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(LinearGradient(colors: [Color(red: 0.92, green: 0.56, blue: 0.36), Color.spark],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing)))
    }
}

// MARK: - Feedback

private struct FeedbackSettings: View {
    @EnvironmentObject var profiles: ProfileStore

    var body: some View {
        Form {
            Section {
                HStack(spacing: 24) {
                    Stat(value: "\(profiles.feedback.count)", label: "Ratings")
                    Stat(value: profiles.satisfaction.map { "\(Int($0 * 100))%" } ?? "—", label: "Liked")
                    Stat(value: "\(profiles.learnedPreferences.count)", label: "Learned")
                    Spacer()
                    LogoMark(size: 44)
                }
                .padding(.vertical, 6)
            }

            Section("Learned preferences") {
                if profiles.learnedPreferences.isEmpty {
                    Text("Rate a few prompts with the thumbs up or down buttons. When a tag shows up twice, it becomes a preference.")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    ForEach(profiles.learnedPreferences, id: \.self) { p in
                        Label(p, systemImage: "sparkle").font(.callout)
                    }
                }
            }

            Section("Recent") {
                if profiles.feedback.isEmpty {
                    Text("No ratings yet").foregroundStyle(.secondary)
                }
                ForEach(profiles.feedback.prefix(12)) { e in
                    HStack {
                        Image(systemName: e.positive ? "hand.thumbsup.fill" : "hand.thumbsdown.fill")
                            .foregroundStyle(e.positive ? Color.green : Color.orange)
                        Text(e.tags.isEmpty ? "No tags" : e.tags.joined(separator: " · ")).font(.callout)
                        Spacer()
                        Text(e.date, format: .relative(presentation: .named))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if !profiles.feedback.isEmpty {
                    Button("Clear all ratings", role: .destructive) { profiles.clearFeedback() }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct Stat: View {
    let value: String, label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 22, weight: .semibold, design: .rounded)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Endpoints

private struct EndpointsSettings: View {
    @EnvironmentObject var store: EndpointStore
    @StateObject private var ui = SettingsUI()

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 200)
            Divider()
            if let e = store.endpoints.first(where: { $0.id == ui.editingID }) {
                EndpointEditor(model: EditorModel(id: e.id)).id(e.id)
            } else {
                Text("Select an endpoint").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { ui.editingID = ui.editingID ?? store.selectedID }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $ui.editingID) {
                ForEach(store.endpoints) { e in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(store.hasKey(e) ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.name).font(.system(size: 13))
                            Text(URL(string: e.baseURL)?.host ?? e.baseURL)
                                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        if e.id == store.selectedID {
                            Image(systemName: "checkmark").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .tag(Optional(e.id))
                }
            }
            .listStyle(.sidebar)

            HStack(spacing: 2) {
                Menu {
                    ForEach(Endpoint.presets, id: \.name) { p in
                        Button(p.name) { ui.editingID = store.add(p).id }
                    }
                    Divider()
                    Button("Custom…") { ui.editingID = store.add(Endpoint(name: "Custom", baseURL: "https://")).id }
                } label: { Image(systemName: "plus").frame(width: 22, height: 22) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()

                Button {
                    if let e = store.endpoints.first(where: { $0.id == ui.editingID }) { store.remove(e) }
                    ui.editingID = store.endpoints.first?.id
                } label: { Image(systemName: "minus").frame(width: 22, height: 22) }
                .buttonStyle(.borderless)
                Spacer()
            }
            .padding(6)
        }
    }
}

private struct EndpointEditor: View {
    @EnvironmentObject var store: EndpointStore
    @StateObject var model: EditorModel

    /// Reasoning effort values the unified OpenAI/OrcaRouter syntax understands. A legacy custom
    /// value already saved on an endpoint is kept and shown too.
    private static let efforts = ["none", "minimal", "low", "medium", "high", "xhigh", "max"]

    private static func effortLabel(_ value: String) -> String {
        switch value.lowercased() {
        case "none": return "None"
        case "minimal": return "Minimal"
        case "low": return "Low"
        case "medium": return "Medium"
        case "high": return "High"
        case "xhigh": return "Extra high"
        case "max": return "Max"
        default: return value.capitalized
        }
    }

    private var current: Endpoint? { store.endpoints.first { $0.id == model.id } }

    private var keyIsDirty: Bool {
        model.key.trimmingCharacters(in: .whitespacesAndNewlines) != model.savedKey
    }

    /// Binding straight into the store, so edits are saved immediately and never overwrite newer data.
    private func field<T>(_ kp: WritableKeyPath<Endpoint, T>, fallback: T) -> Binding<T> {
        Binding(
            get: { current?[keyPath: kp] ?? fallback },
            set: { v in guard var e = current else { return }; e[keyPath: kp] = v; store.update(e) })
    }

    /// Changing the origin (scheme, host or port) drops the stored/drafted key and catalog, so a
    /// key is never sent to a host it wasn't entered for. Origin comparison trims surrounding
    /// whitespace, so a pasted `" https://other/v1"` cannot slip past it.
    private var baseURL: Binding<String> {
        Binding(
            get: { current?.baseURL ?? "" },
            set: { v in
                guard var e = current else { return }
                e.baseURL = v
                guard let newOrigin = e.origin else {
                    // Still an incomplete URL: save the text but keep keys/models tied to the
                    // last valid origin until a real host appears.
                    store.update(e)
                    model.status = nil
                    return
                }
                // A brand-new endpoint has no baseline host yet: let the URL be typed without
                // clearing a key drafted before it. Once saved, changes are guarded below.
                if !model.originLocked, !store.hasKey(e) {
                    model.keyOrigin = newOrigin
                    store.update(e)
                    model.status = nil
                    return
                }
                guard newOrigin != model.keyOrigin else {
                    store.update(e)
                    model.status = nil
                    return
                }
                // A different scheme, host or port: models and the key belong to the old origin.
                e.models = []
                e.selectedModel = nil
                store.update(e)
                let hadStored = store.hasKey(e)
                let hadDirty = keyIsDirty
                if hadStored { store.setAPIKey("", for: e) }
                model.status = nil
                if hadStored || hadDirty {
                    model.key = ""
                    model.savedKey = ""
                    model.status = (false, "Host changed, so the key was removed. Enter the key for the new host.")
                }
                model.keyOrigin = newOrigin
            })
    }

    private var format: Binding<APIFormat> {
        Binding(
            get: { current?.format ?? .openAI },
            set: { v in
                guard var e = current else { return }
                e.format = v
                store.update(e)
                model.status = nil
            })
    }

    /// Typing a replacement key clears an old test error so it cannot sit above "Unsaved changes".
    private var keyField: Binding<String> {
        Binding(
            get: { model.key },
            set: { v in
                model.key = v
                if model.status != nil { model.status = nil }
            })
    }

    var body: some View {
        if let e = current { form(e) }
    }

    private func form(_ e: Endpoint) -> some View {
        Form {
            Section {
                HStack(spacing: 6) {
                    Group {
                        if model.reveal {
                            TextField("API key", text: keyField, prompt: Text(e.keyPlaceholder))
                        } else {
                            SecureField("API key", text: keyField, prompt: Text(e.keyPlaceholder))
                        }
                    }
                    .font(.system(.body, design: .monospaced))
                    .disabled(model.loading)
                    .onSubmit { Task { await test() } }

                    Button { model.reveal.toggle() } label: {
                        Image(systemName: model.reveal ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.borderless)
                    .disabled(model.loading)
                    .help(model.reveal ? "Hide" : "Show")

                    if keyIsDirty {
                        Button("Save") { saveKey() }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(model.loading)
                            .help("Save this key to the macOS Keychain")
                    }
                }

                HStack(spacing: 8) {
                    if let s = model.status {
                        Label(s.text, systemImage: s.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(s.ok ? Color.green : Color.red)
                            .textSelection(.enabled)
                            .lineLimit(3)
                            .help(s.text)
                    } else if keyIsDirty {
                        Label("Unsaved changes", systemImage: "pencil")
                            .font(.caption).foregroundStyle(.secondary)
                    } else if store.hasKey(e) {
                        Label("Stored in your macOS Keychain", systemImage: "lock.fill")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Label("No key saved yet", systemImage: "lock.open")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let url = e.consoleURL {
                        Link("Get a key", destination: url).font(.caption)
                    }
                    if store.hasKey(e) {
                        Button("Remove", role: .destructive) { removeKey() }
                            .buttonStyle(.borderless)
                            .controlSize(.small)
                            .disabled(model.loading)
                            .help("Remove the stored key from the macOS Keychain")
                    }
                    Button(model.loading ? "Testing…" : "Test & fetch models") { Task { await test() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.loading)
                }
            } header: {
                Text("API key")
            } footer: {
                if e.isOrcaRouter {
                    let host = URL(string: e.baseURL.trimmingCharacters(in: .whitespacesAndNewlines))?.host
                    Text("OrcaRouter keys start with sk-orca-. Saved only when you press Save or Test & fetch models, stored in your macOS Keychain, never in preferences, and sent only to \(host ?? "this endpoint").")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Connection") {
                TextField("Name", text: field(\.name, fallback: ""))
                    .disabled(model.loading)
                TextField("Base URL", text: baseURL)
                    .font(.system(.body, design: .monospaced))
                    .disabled(model.loading)
                Picker("Format", selection: format) {
                    ForEach(APIFormat.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(model.loading)
            }

            Section("Model") {
                if e.models.isEmpty {
                    Text("Test the key to load the model catalog.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    if e.models.count > 8 {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass").font(.caption).foregroundStyle(.secondary)
                            TextField("Search \(e.models.count) models", text: $model.query)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12))
                            if !model.query.isEmpty {
                                Button { model.query = "" } label: {
                                    Image(systemName: "xmark.circle.fill").font(.caption).foregroundStyle(.secondary)
                                        .frame(width: 20, height: 20).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .help("Clear search")
                            }
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.06)))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
                    }
                    modelList(e)
                }
                Picker("Reasoning effort", selection: field(\.reasoningEffort, fallback: nil)) {
                    Text("Model default").tag(String?.none)
                    ForEach(Self.efforts, id: \.self) { Text(Self.effortLabel($0)).tag(Optional($0)) }
                    if let r = e.reasoningEffort, !Self.efforts.contains(r) {
                        Text(Self.effortLabel(r)).tag(Optional(r))
                    }
                }
                .disabled(e.format == .anthropic)
                Text("Clarify, review and tests lower medium or higher to low; the write keeps your setting.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Button(store.selectedID == e.id ? "Active endpoint" : "Use this endpoint") {
                    store.selectedID = e.id
                }
                .disabled(store.selectedID == e.id)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            let saved = store.apiKey(for: e) ?? ""
            model.key = saved
            model.savedKey = saved
            model.keyOrigin = e.origin
            model.originLocked = e.origin != nil
        }
    }

    @ViewBuilder
    private func modelList(_ e: Endpoint) -> some View {
        let query = model.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = query.isEmpty ? e.models : e.models.filter { $0.lowercased().contains(query) }
        if matches.isEmpty {
            Text(query.isEmpty ? "No models loaded." : "No model matches “\(model.query)”.")
                .font(.caption).foregroundStyle(.secondary)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(matches, id: \.self) { m in
                        Button { setModel(m, on: e) } label: {
                            HStack(spacing: 6) {
                                Text(m)
                                    .font(.system(size: 12))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 6)
                                if e.selectedModel == m {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(Color.spark)
                                }
                            }
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(e.selectedModel == m ? Color.white.opacity(0.08) : Color.clear))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(m)
                    }
                }
            }
            .frame(height: min(CGFloat(matches.count) * 25 + 4, 165))
        }
    }

    private func setModel(_ m: String, on e: Endpoint) {
        guard var c = current else { return }
        c.selectedModel = m
        store.update(c)
    }

    @discardableResult
    private func saveKey() -> Bool {
        guard let e = current else { return false }
        guard e.origin != nil else {
            model.status = (false, "Enter a valid Base URL before saving the key.")
            return false
        }
        let trimmed = model.key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard store.setAPIKey(trimmed, for: e) else {
            model.status = (false, "Couldn't save the API key to the macOS Keychain.")
            return false
        }
        model.key = trimmed
        model.savedKey = trimmed
        model.keyOrigin = e.origin
        model.originLocked = true
        model.status = nil
        return true
    }

    private func removeKey() {
        guard let e = current else { return }
        _ = store.setAPIKey("", for: e)
        model.key = ""
        model.savedKey = ""
        model.keyOrigin = e.origin
        if e.origin != nil { model.originLocked = true }
        model.status = nil
    }

    private func test() async {
        guard !model.loading, let e = current else { return }
        let candidate = model.key.trimmingCharacters(in: .whitespacesAndNewlines)
        // A drafted key is tested before it is saved, so a typo never overwrites a working key.
        if keyIsDirty {
            guard !candidate.isEmpty else { model.status = (false, "Enter an API key first."); return }
            model.loading = true; defer { model.loading = false }
            do {
                let updated = try await store.connect(e, apiKey: candidate)
                model.savedKey = candidate
                model.keyOrigin = e.origin
                model.originLocked = true
                model.status = (true, "Connected · \(updated.models.count) models")
            } catch {
                model.status = (false, error.localizedDescription)
            }
            return
        }
        guard store.hasKey(e) else { model.status = (false, "Enter an API key first."); return }
        model.loading = true; defer { model.loading = false }
        do {
            let updated = try await store.refreshModels(e)
            model.originLocked = true
            model.status = (true, "Connected · \(updated.models.count) models")
        } catch {
            model.status = (false, error.localizedDescription)
        }
    }
}
