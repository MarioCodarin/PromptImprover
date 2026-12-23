import SwiftUI
import PromptCore

// Plain ObservableObjects instead of @State: the Command Line Tools SDK lacks the SwiftUI macro plugin.
final class SettingsUI: ObservableObject { @Published var editingID: UUID? }

final class EditorModel: ObservableObject {
    let id: UUID
    @Published var key = ""
    @Published var savedKey = ""
    @Published var keyOrigin: String?
    @Published var originLocked = false
    @Published var reveal = false
    @Published var query = ""
    @Published var status: (ok: Bool, text: String)?
    @Published var loading = false
    init(id: UUID) { self.id = id }
}

private enum SettingsSection: String, CaseIterable, Identifiable {
    case endpoints = "endpoints"
    case general = "general"
    case profile = "profile"
    case feedback = "feedback"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .endpoints: return "API & Models"
        case .general: return "General"
        case .profile: return "Profile"
        case .feedback: return "Feedback"
        }
    }

    var icon: String {
        switch self {
        case .endpoints: return "key"
        case .general: return "gearshape"
        case .profile: return "person"
        case .feedback: return "hand.thumbsup"
        }
    }
}

struct SettingsView: View {
    @AppStorage("settings.tab") private var tab = SettingsSection.endpoints.rawValue
    @EnvironmentObject var store: EndpointStore

    private var activeSection: SettingsSection {
        SettingsSection(rawValue: tab) ?? .endpoints
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 204)
                .background(Color.canvas)

            Rectangle().fill(Color.hairline).frame(width: 1)

            ZStack {
                Color(red: 0.067, green: 0.067, blue: 0.075)
                Group {
                    switch activeSection {
                    case .endpoints:
                        EndpointsSettings()
                    case .general:
                        GeneralSettings(openAPI: { tab = SettingsSection.endpoints.rawValue })
                    case .profile:
                        ProfileSettings()
                    case .feedback:
                        FeedbackSettings()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 780, height: 560)
        .ignoresSafeArea(.container, edges: .top)
        .tint(.spark)
        .environment(\.colorScheme, .dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Space for transparent macOS window buttons
            Spacer().frame(height: 36)

            HStack(spacing: 10) {
                LogoMark(size: 28)
                Text("Prompt Improver")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.primary)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)

            VStack(spacing: 2) {
                ForEach(SettingsSection.allCases) { section in
                    let selected = activeSection == section
                    Button {
                        tab = section.rawValue
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: section.icon)
                                .font(.system(size: 13))
                                .foregroundStyle(selected ? Color.spark : Color.secondary)
                                .frame(width: 16)
                            Text(section.title)
                                .font(.system(size: 13, weight: selected ? .medium : .regular))
                                .foregroundStyle(selected ? Color.primary : Color.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(selected ? Color.raised : Color.clear))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(selected ? Color.hairline : Color.clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            Rectangle().fill(Color.hairline).frame(height: 1).padding(.horizontal, 12)

            if let e = store.selected {
                let keyed = store.hasKey(e)
                Button {
                    tab = SettingsSection.endpoints.rawValue
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(keyed ? Color.ok : Color.warn)
                            .frame(width: 6, height: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.name)
                                .font(.meta.weight(.medium))
                                .foregroundStyle(Color.primary.opacity(0.9))
                                .lineLimit(1)
                            Text(keyed ? "API key ready" : "No API key")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Shared Settings Components

private struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color.primary)
            Text(subtitle)
                .font(.ui)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CardTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
    }
}

private struct SegmentPicker<T: Identifiable & Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { opt in
                let active = opt == selection
                Button {
                    selection = opt
                } label: {
                    Text(label(opt))
                        .font(.system(size: 12, weight: active ? .medium : .regular))
                        .foregroundStyle(active ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(active ? Color.raisedHover : Color.clear))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(active ? Color.hairlineStrong : Color.clear))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .animation(.feedback, value: selection)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.canvas))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @StateObject private var login = LoginItem()
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var store: EndpointStore
    let openAPI: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageHeader(title: "General", subtitle: "Startup, default depth, and active API key status.")

                // Quick API key status & jump straight to key management
                if let e = store.selected {
                    let hasKey = store.hasKey(e)
                    HStack(spacing: 12) {
                        Circle()
                            .fill(hasKey ? Color.ok : Color.warn)
                            .frame(width: 7, height: 7)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hasKey ? "API key configured for \(e.name)" : "No API key set for \(e.name)")
                                .font(.heading)
                            Text(hasKey
                                 ? (e.selectedModel ?? "No model selected")
                                 : "Add a key stored in the macOS Keychain to start improving prompts.")
                                .font(.meta)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(hasKey ? "Change key" : "Add key", action: openAPI)
                            .buttonStyle(hasKey ? AnyButtonStyle(QuietButtonStyle()) : AnyButtonStyle(PrimaryButtonStyle()))
                    }
                    .settingsCard()
                }

                VStack(alignment: .leading, spacing: 12) {
                    CardTitle(text: "Startup")
                    Toggle(isOn: Binding(get: { login.isEnabled || login.needsApproval },
                                         set: { login.set($0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Open at login").font(.ui)
                            Text("Keeps the menu bar icon ready without a Dock icon.")
                                .font(.meta).foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)

                    if login.needsApproval {
                        HStack {
                            Text("macOS needs your approval in Login Items.")
                                .font(.meta).foregroundStyle(Color.warn)
                            Spacer()
                            Button("Open Login Items") { login.openSystemSettings() }
                                .buttonStyle(QuietButtonStyle())
                        }
                    }
                    if let err = login.lastError {
                        Text(err).font(.meta).foregroundStyle(Color.bad)
                    }
                }
                .settingsCard()

                VStack(alignment: .leading, spacing: 10) {
                    CardTitle(text: "Default depth")
                    SegmentPicker(options: Rigor.allCases, selection: $vm.rigor) { $0.rawValue }
                    Text(vm.rigor.blurb)
                        .font(.meta).foregroundStyle(.secondary)
                    Text("The deterministic structural check always runs locally at no cost.")
                        .font(.meta).foregroundStyle(.tertiary)
                }
                .settingsCard()

                HStack {
                    Spacer()
                    Button("Quit Prompt Improver") { NSApp.terminate(nil) }
                        .buttonStyle(DestructiveButtonStyle())
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .padding(.top, 34)
        }
        .onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
        }
    }
}

private struct AnyButtonStyle: ButtonStyle {
    private let builder: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ style: S) {
        self.builder = { AnyView(style.makeBody(configuration: $0)) }
    }
    func makeBody(configuration: Configuration) -> some View { builder(configuration) }
}

// MARK: - Profile

private struct ProfileSettings: View {
    @EnvironmentObject var profiles: ProfileStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageHeader(title: "Profile", subtitle: "Everything except your name is sent to your active endpoint so questions and prompts fit you.")

                HStack(spacing: 14) {
                    Avatar(initials: profiles.profile.initials, size: 44)
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("", text: $profiles.profile.name, prompt: Text("Your name (local only)"))
                            .textFieldStyle(.plain)
                            .font(.system(size: 15, weight: .medium))
                        TextField("", text: $profiles.profile.role, prompt: Text("Role, e.g. designer, engineer, founder"))
                            .textFieldStyle(.plain)
                            .font(.ui)
                            .foregroundStyle(.secondary)
                    }
                }
                .settingsCard()

                VStack(alignment: .leading, spacing: 14) {
                    CardTitle(text: "Style preferences")
                    labeledRow("Expertise") {
                        SegmentPicker(options: UserProfile.Expertise.allCases, selection: $profiles.profile.expertise) { $0.rawValue }
                    }
                    labeledRow("Tone") {
                        SegmentPicker(options: UserProfile.Tone.allCases, selection: $profiles.profile.tone) { $0.rawValue }
                    }
                    labeledRow("Detail") {
                        SegmentPicker(options: UserProfile.Detail.allCases, selection: $profiles.profile.detail) { $0.rawValue }
                    }
                    Rectangle().fill(Color.hairline).frame(height: 1)
                    HStack {
                        Text("Prompt language").font(.ui).foregroundStyle(.secondary)
                        Spacer()
                        Picker("", selection: $profiles.profile.language) {
                            ForEach(UserProfile.languages, id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 170)
                    }
                    HStack {
                        Text("Usual agent / app").font(.ui).foregroundStyle(.secondary)
                        Spacer()
                        HStack(spacing: 6) {
                            TextField("", text: $profiles.profile.defaultAgent, prompt: Text("e.g. Claude Code"))
                                .textFieldStyle(.plain)
                                .font(.ui)
                            Menu {
                                ForEach(UserProfile.agents, id: \.self) { a in
                                    Button(a) { profiles.profile.defaultAgent = a }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .menuStyle(.borderlessButton)
                            .menuIndicator(.hidden)
                            .fixedSize()
                        }
                        .padding(.horizontal, 10)
                        .frame(width: 170, height: 28)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
                    }
                }
                .settingsCard()

                VStack(alignment: .leading, spacing: 8) {
                    CardTitle(text: "Always include")
                    TextEditor(text: $profiles.profile.customInstructions)
                        .font(.ui)
                        .frame(minHeight: 72)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
                    Text("Rules applied to every prompt, e.g. \"cite primary sources\" or \"assume EU context\".")
                        .font(.meta).foregroundStyle(.tertiary)
                }
                .settingsCard()

                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Learn from my ratings", isOn: $profiles.profile.learnFromFeedback)
                        .toggleStyle(.switch)
                        .font(.ui)
                    DisclosureGroup("What the model sees") {
                        Text(profiles.contextBlock().map { "<user_profile>\n\($0)\n</user_profile>" } ?? "")
                            .font(.figure)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.canvas))
                            .padding(.top, 6)
                    }
                    .font(.meta)
                    .foregroundStyle(.secondary)
                }
                .settingsCard()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .padding(.top, 34)
        }
    }

    private func labeledRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.ui)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            content()
        }
    }
}

struct Avatar: View {
    let initials: String
    var size: CGFloat = 24
    var body: some View {
        Group {
            if initials == "?" {
                Image(systemName: "person")
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(.secondary)
            } else {
                Text(initials)
                    .font(.system(size: size * 0.36, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.spark)
            }
        }
        .frame(width: size, height: size)
        .background(Circle().fill(Color.raised))
        .overlay(Circle().strokeBorder(Color.hairlineStrong))
    }
}

// MARK: - Feedback

private struct FeedbackSettings: View {
    @EnvironmentObject var profiles: ProfileStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageHeader(title: "Feedback", subtitle: "Local tag counts only — prompt text is never stored.")

                HStack(spacing: 12) {
                    statCard(value: "\(profiles.feedback.count)", label: "Ratings")
                    statCard(value: profiles.satisfaction.map { "\(Int($0 * 100))%" } ?? "—", label: "Liked")
                    statCard(value: "\(profiles.learnedPreferences.count)", label: "Learned")
                }

                VStack(alignment: .leading, spacing: 8) {
                    CardTitle(text: "Learned preferences")
                    if profiles.learnedPreferences.isEmpty {
                        Text("Rate prompts with thumbs up or down. When a tag appears twice in your last 30 ratings, it becomes a preference.")
                            .font(.ui)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(profiles.learnedPreferences, id: \.self) { p in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Circle().fill(Color.spark).frame(width: 5, height: 5).padding(.top, 2)
                                Text(p).font(.ui)
                            }
                        }
                    }
                }
                .settingsCard()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        CardTitle(text: "Recent ratings")
                        Spacer()
                        if !profiles.feedback.isEmpty {
                            Button("Clear all") { profiles.clearFeedback() }
                                .buttonStyle(DestructiveButtonStyle())
                        }
                    }
                    if profiles.feedback.isEmpty {
                        Text("No ratings yet").font(.ui).foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(profiles.feedback.prefix(12).enumerated()), id: \.element.id) { idx, e in
                            if idx > 0 { Rectangle().fill(Color.hairline).frame(height: 1) }
                            HStack(spacing: 10) {
                                Image(systemName: e.positive ? "hand.thumbsup" : "hand.thumbsdown")
                                    .font(.system(size: 12))
                                    .foregroundStyle(e.positive ? Color.ok : Color.warn)
                                    .frame(width: 16)
                                Text(e.tags.isEmpty ? "No tags" : e.tags.joined(separator: " · "))
                                    .font(.ui)
                                Spacer()
                                Text(e.date, format: .relative(presentation: .named))
                                    .font(.meta)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                .settingsCard()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .padding(.top, 34)
        }
    }

    private func statCard(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.primary)
            Text(label)
                .font(.meta)
                .foregroundStyle(.secondary)
        }
        .settingsCard(padding: 16)
    }
}

// MARK: - API & Models (Endpoints)

private struct EndpointsSettings: View {
    @EnvironmentObject var store: EndpointStore
    @StateObject private var ui = SettingsUI()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    PageHeader(title: "API & Models",
                               subtitle: "Manage API keys, providers, and models. Keys live only in your macOS Keychain.")
                    Spacer()
                    Menu {
                        ForEach(Endpoint.presets, id: \.name) { p in
                            Button(p.name) { ui.editingID = store.add(p).id }
                        }
                        Divider()
                        Button("Custom…") {
                            ui.editingID = store.add(Endpoint(name: "Custom", baseURL: "https://")).id
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus").font(.system(size: 11, weight: .medium))
                            Text("Add provider").font(.ui)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }

                // Compact endpoint selector row
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(store.endpoints) { e in
                            let editing = e.id == ui.editingID
                            let active = e.id == store.selectedID
                            let keyed = store.hasKey(e)
                            Button {
                                ui.editingID = e.id
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(keyed ? Color.ok : Color.warn)
                                        .frame(width: 6, height: 6)
                                    Text(e.name)
                                        .font(.system(size: 12, weight: editing ? .medium : .regular))
                                        .foregroundStyle(editing ? Color.primary : Color.secondary)
                                    if active {
                                        Text("active")
                                            .font(.system(size: 10))
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 30)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(editing ? Color.raisedHover : Color.barSurface))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(editing ? Color.hairlineStrong : Color.hairline))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(e.name)\(active ? ", active" : "")")
                            .accessibilityValue(keyed ? "API key saved" : "No API key")
                        }
                    }
                }

                if let e = store.endpoints.first(where: { $0.id == ui.editingID }) {
                    EndpointEditor(model: EditorModel(id: e.id),
                                   onRemove: {
                                       store.remove(e)
                                       ui.editingID = store.selectedID ?? store.endpoints.first?.id
                                   })
                        .id(e.id)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .padding(.top, 34)
        }
        .onAppear { ui.editingID = ui.editingID ?? store.selectedID ?? store.endpoints.first?.id }
    }
}

private struct EndpointEditor: View {
    @EnvironmentObject var store: EndpointStore
    @StateObject var model: EditorModel
    let onRemove: () -> Void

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

    private func field<T>(_ kp: WritableKeyPath<Endpoint, T>, fallback: T) -> Binding<T> {
        Binding(
            get: { current?[keyPath: kp] ?? fallback },
            set: { v in guard var e = current else { return }; e[keyPath: kp] = v; store.update(e) })
    }

    private var baseURL: Binding<String> {
        Binding(
            get: { current?.baseURL ?? "" },
            set: { v in
                guard var e = current else { return }
                e.baseURL = v
                guard let newOrigin = e.origin else {
                    store.update(e)
                    model.status = nil
                    return
                }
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
                    let msg = hadStored
                        ? "Host changed, so the stored key was removed. Enter a key for the new host."
                        : "Host changed, so the unsaved key was cleared. Enter a key for the new host."
                    model.status = (false, msg)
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

    private var keyField: Binding<String> {
        Binding(
            get: { model.key },
            set: { v in
                model.key = v
                if model.status != nil { model.status = nil }
            })
    }

    var body: some View {
        if let e = current { editorContent(e) }
    }

    private func editorContent(_ e: Endpoint) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // 1. API Key card (most prominent)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    CardTitle(text: "API key")
                    Spacer()
                    statusBadge(e)
                    if let url = e.consoleURL {
                        Link("Get a key", destination: url)
                            .font(.meta)
                            .foregroundStyle(Color.spark)
                    }
                }

                HStack(spacing: 8) {
                    Group {
                        if model.reveal {
                            TextField("API key", text: keyField, prompt: Text(e.keyPlaceholder))
                        } else {
                            SecureField("API key", text: keyField, prompt: Text(e.keyPlaceholder))
                        }
                    }
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .disabled(model.loading)
                    .onSubmit { Task { await test() } }

                    Button { model.reveal.toggle() } label: {
                        Image(systemName: model.reveal ? "eye.slash" : "eye")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.loading)
                    .help(model.reveal ? "Hide key" : "Show key")
                    .accessibilityLabel(model.reveal ? "Hide API key" : "Show API key")
                }
                .padding(.leading, 12)
                .padding(.trailing, 6)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))

                HStack(spacing: 8) {
                    if let s = model.status {
                        HStack(spacing: 6) {
                            Circle().fill(s.ok ? Color.ok : Color.bad).frame(width: 5, height: 5)
                            Text(s.text)
                                .font(.meta)
                                .foregroundStyle(s.ok ? Color.ok : Color.bad)
                                .textSelection(.enabled)
                                .lineLimit(2)
                        }
                    } else if e.isOrcaRouter {
                        let parsed = URL(string: e.baseURL.trimmingCharacters(in: .whitespacesAndNewlines))
                        let scheme = parsed?.scheme?.lowercased()
                        let host = parsed?.host
                        let transportNote = scheme == "https"
                            ? "Sent only to \(host ?? "this endpoint") over HTTPS."
                            : "Warning: use https:// before sending your key."
                        Text(transportNote)
                            .font(.meta)
                            .foregroundStyle(scheme == "https" ? AnyShapeStyle(.tertiary) : AnyShapeStyle(Color.warn))
                    }
                    Spacer()
                    if store.hasKey(e) {
                        Button("Remove key") { removeKey() }
                            .buttonStyle(DestructiveButtonStyle())
                            .disabled(model.loading)
                    }
                    if keyIsDirty {
                        Button("Save key") { saveKey() }
                            .buttonStyle(QuietButtonStyle())
                            .disabled(model.loading)
                    }
                    Button(model.loading ? "Testing…" : "Test & fetch models") { Task { await test() } }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(model.loading)
                }
            }
            .settingsCard()

            // 2. Connection card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardTitle(text: "Connection")
                    Spacer()
                    if store.selectedID != e.id {
                        Button("Set active") { store.selectedID = e.id }
                            .buttonStyle(QuietButtonStyle())
                    }
                }
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Name").font(.meta).foregroundStyle(.tertiary)
                        TextField("Provider name", text: field(\.name, fallback: ""))
                            .textFieldStyle(.plain)
                            .font(.ui)
                            .disabled(model.loading)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
                    }
                    .frame(width: 170)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Base URL").font(.meta).foregroundStyle(.tertiary)
                        TextField("https://api.example.com/v1", text: baseURL)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12, design: .monospaced))
                            .disabled(model.loading)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
                    }
                }
                HStack(spacing: 12) {
                    Text("Wire format").font(.meta).foregroundStyle(.tertiary).frame(width: 72, alignment: .leading)
                    SegmentPicker(options: APIFormat.allCases, selection: format) { $0.rawValue }
                        .disabled(model.loading)
                        .frame(width: 200)
                    Spacer()
                    if store.endpoints.count > 1 {
                        Button("Delete provider", action: onRemove)
                            .buttonStyle(DestructiveButtonStyle())
                    }
                }
            }
            .settingsCard()

            // 3. Model & reasoning card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardTitle(text: "Model")
                    Spacer()
                    if let selected = e.selectedModel {
                        Text(selected)
                            .font(.figure)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }

                if e.models.isEmpty {
                    Text("Test your API key to load available models.")
                        .font(.meta).foregroundStyle(.secondary)
                } else {
                    if e.models.count > 8 {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass").font(.meta).foregroundStyle(.tertiary)
                            TextField("Search \(e.models.count) models", text: $model.query)
                                .textFieldStyle(.plain)
                                .font(.ui)
                            if !model.query.isEmpty {
                                Button { model.query = "" } label: {
                                    Image(systemName: "xmark.circle.fill").font(.meta).foregroundStyle(.tertiary)
                                }
                                .buttonStyle(.plain)
                                .help("Clear search")
                                .accessibilityLabel("Clear search")
                            }
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
                    }
                    modelList(e)
                }

                Rectangle().fill(Color.hairline).frame(height: 1)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reasoning effort").font(.ui)
                        Text("JSON stages lower medium or higher to low; the write keeps your setting.")
                            .font(.meta).foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Picker("", selection: field(\.reasoningEffort, fallback: nil)) {
                        Text("Model default").tag(String?.none)
                        ForEach(Self.efforts, id: \.self) { Text(Self.effortLabel($0)).tag(Optional($0)) }
                        if let r = e.reasoningEffort, !Self.efforts.contains(r) {
                            Text(Self.effortLabel(r)).tag(Optional(r))
                        }
                    }
                    .labelsHidden()
                    .frame(width: 140)
                    .disabled(e.format == .anthropic)
                }
            }
            .settingsCard()
        }
        .onAppear { syncFromKeychain(e, force: true) }
        .onChange(of: store.keyed.contains(e.id)) {
            if let fresh = current { syncFromKeychain(fresh, force: false) }
        }
    }

    private func syncFromKeychain(_ e: Endpoint, force: Bool) {
        let saved = store.apiKey(for: e) ?? ""
        if force || !keyIsDirty {
            model.key = saved
        }
        model.savedKey = saved
        if let origin = e.origin {
            if !model.originLocked || force {
                model.keyOrigin = origin
                model.originLocked = true
            }
        }
    }

    @ViewBuilder
    private func statusBadge(_ e: Endpoint) -> some View {
        if keyIsDirty {
            Text("Unsaved").font(.meta).foregroundStyle(Color.warn)
        } else if store.hasKey(e) {
            HStack(spacing: 4) {
                Image(systemName: "lock.fill").font(.system(size: 10))
                Text("In Keychain").font(.meta)
            }
            .foregroundStyle(Color.ok)
        } else {
            Text("No key").font(.meta).foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder
    private func modelList(_ e: Endpoint) -> some View {
        let query = model.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = query.isEmpty ? e.models : e.models.filter { $0.lowercased().contains(query) }
        if matches.isEmpty {
            Text("No model matches \u{201C}\(model.query)\u{201D}.")
                .font(.meta).foregroundStyle(.secondary)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(matches, id: \.self) { m in
                        let selected = e.selectedModel == m
                        Button { setModel(m, on: e) } label: {
                            HStack(spacing: 6) {
                                Text(m)
                                    .font(.ui)
                                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 6)
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(Color.spark)
                                }
                            }
                            .padding(.horizontal, 8)
                            .frame(height: 26)
                            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(selected ? Color.raisedHover : Color.clear))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(m)
                    }
                }
            }
            .frame(height: min(CGFloat(matches.count) * 28 + 4, 150))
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
        model.status = trimmed.isEmpty ? (true, "Key removed from Keychain.") : (true, "Saved to macOS Keychain.")
        return true
    }

    private func removeKey() {
        guard let e = current else { return }
        _ = store.setAPIKey("", for: e)
        model.key = ""
        model.savedKey = ""
        model.keyOrigin = e.origin
        if e.origin != nil { model.originLocked = true }
        model.status = (true, "Key removed from Keychain.")
    }

    private func test() async {
        guard !model.loading, let e = current else { return }
        let candidate = model.key.trimmingCharacters(in: .whitespacesAndNewlines)
        if keyIsDirty {
            guard !candidate.isEmpty else { model.status = (false, "Enter an API key first."); return }
            model.loading = true; defer { model.loading = false }
            do {
                let updated = try await store.connect(e, apiKey: candidate)
                model.key = candidate
                model.savedKey = candidate
                if let origin = e.origin {
                    model.keyOrigin = origin
                    model.originLocked = true
                }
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
