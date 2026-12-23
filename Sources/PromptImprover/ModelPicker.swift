import SwiftUI
import PromptCore

struct ModelMenu: View {
    @EnvironmentObject var store: EndpointStore
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var barUI: QuickBarUI
    @StateObject private var ui = ModelPickerUI()

    var body: some View {
        Button {
            ui.endpointID = store.selected?.id
            ui.query = ""
            ui.notice = nil
            ui.open = true
        } label: {
            HStack(spacing: 6) {
                Circle().fill(statusColor).frame(width: 6, height: 6)
                Text(shortName(store.selected?.selectedModel) ?? "Choose model")
                    .font(.ui)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
        .popover(isPresented: $ui.open, arrowEdge: .bottom) {
            ModelPickerPopover(ui: ui)
                .environmentObject(store)
                .environmentObject(vm)
                .environmentObject(barUI)
        }
    }

    private var statusColor: Color {
        guard let e = store.selected else { return .secondary }
        guard store.hasKey(e) else { return .warn }
        return e.selectedModel == nil ? .secondary : .ok
    }

    private var help: String {
        guard let e = store.selected else { return "Choose a model" }
        var parts = [e.selectedModel ?? "Choose a model", e.name]
        if !store.hasKey(e) { parts.append("API key needed") }
        else if e.selectedModel == nil { parts.append("No model selected") }
        return parts.joined(separator: " · ")
    }

    private func shortName(_ m: String?) -> String? {
        guard let m else { return nil }
        if m == "orcarouter/auto" { return "Auto" }
        let base = m.split(separator: "/").last.map(String.init) ?? m
        return base.count > 20 ? String(base.prefix(18)) + "…" : base
    }
}

final class ModelPickerUI: ObservableObject {
    @Published var open = false
    @Published var query = ""
    @Published var endpointID: UUID?
    @Published var refreshing = false
    @Published var notice: String?
}

private struct ModelGroup: Identifiable {
    let provider: String?
    let models: [String]
    var id: String { provider ?? "" }
}

private struct ModelPickerPopover: View {
    @EnvironmentObject var store: EndpointStore
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var barUI: QuickBarUI
    @ObservedObject var ui: ModelPickerUI
    @FocusState private var searchFocused: Bool

    private var viewing: Endpoint? {
        store.endpoints.first { $0.id == ui.endpointID } ?? store.selected ?? store.endpoints.first
    }

    private var filtered: [String] {
        let models = viewing?.models ?? []
        let q = ui.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return q.isEmpty ? models : models.filter { $0.lowercased().contains(q) }
    }

    private var groups: [ModelGroup] {
        let models = filtered
        let prefixed = models.contains { $0.contains("/") }
        var order: [String?] = []
        var map: [String?: [String]] = [:]
        for m in models {
            let key: String? = prefixed && m.contains("/")
                ? m.split(separator: "/").first.map(String.init)
                : nil
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(m)
        }
        return order.map { ModelGroup(provider: $0, models: map[$0] ?? []) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            search
            if let notice = ui.notice {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(Color.bad).frame(width: 5, height: 5)
                    Text(notice)
                        .font(.meta)
                        .foregroundStyle(Color.bad)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
        }
        .padding(14)
        .frame(width: 340)
        .background(Color.barSurface)
        .onAppear { searchFocused = true }
    }

    private var header: some View {
        HStack(spacing: 8) {
            if store.endpoints.count > 1 {
                Menu {
                    ForEach(store.endpoints) { e in
                        Button {
                            ui.endpointID = e.id
                            ui.query = ""
                            ui.notice = nil
                        } label: {
                            if e.id == viewing?.id { Label(e.name, systemImage: "checkmark") }
                            else { Text(e.name) }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(viewing?.name ?? "Models").font(.heading)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            } else {
                Text(viewing?.name ?? "Models").font(.heading)
            }
            Spacer()
            Button { refresh() } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .disabled(ui.refreshing || viewing == nil || !(viewing.map(store.hasKey) ?? false))
            .help("Refresh models")
        }
    }

    private var search: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.meta).foregroundStyle(.tertiary)
            TextField("Search models", text: $ui.query)
                .textFieldStyle(.plain)
                .font(.ui)
                .focused($searchFocused)
                .onSubmit { if let first = filtered.first { choose(first) } }
            if !ui.query.isEmpty {
                Button { ui.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.meta).foregroundStyle(.tertiary)
                        .frame(width: 20, height: 20).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Clear search")
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
    }

    @ViewBuilder
    private var content: some View {
        if let e = viewing, !store.hasKey(e) {
            VStack(spacing: 10) {
                Text("Add an API key to fetch models.")
                    .font(.meta)
                    .foregroundStyle(.secondary)
                Button("Open API & Models settings") {
                    ui.open = false
                    barUI.openSettings()
                }
                .buttonStyle(QuietButtonStyle())
            }
            .frame(maxWidth: .infinity, minHeight: 84)
        } else if filtered.isEmpty {
            Text(viewing?.models.isEmpty == true
                 ? "No models loaded. Press refresh to fetch the catalog."
                 : "No model matches \u{201C}\(ui.query)\u{201D}.")
                .font(.meta)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 72, alignment: .center)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(groups) { group in
                        if let p = group.provider {
                            Text(providerName(p))
                                .font(.meta)
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 8)
                                .padding(.top, 8)
                                .padding(.bottom, 2)
                        }
                        ForEach(group.models, id: \.self) { m in
                            modelRow(m, provider: group.provider)
                        }
                    }
                }
                .padding(.bottom, 2)
            }
            .frame(maxHeight: 320)
        }
    }

    private func modelRow(_ model: String, provider: String?) -> some View {
        let selected = viewing?.id == store.selected?.id && model == store.selected?.selectedModel
        let label: String = model == "orcarouter/auto"
            ? "Auto router"
            : (provider.map { String(model.dropFirst($0.count + 1)) } ?? model)
        return Button {
            choose(model)
        } label: {
            HStack(spacing: 8) {
                Text(label)
                    .font(.ui)
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.spark)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(selected ? Color.raisedHover : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(selected ? Color.hairline : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(model)
        .accessibilityLabel(model)
        .accessibilityValue(selected ? "Selected" : "")
    }

    private func choose(_ model: String) {
        guard let e = viewing else { return }
        store.select(e, model: model)
        if vm.error == "Pick a model first." { vm.error = nil }
        ui.open = false
    }

    private func refresh() {
        guard let e = viewing, !ui.refreshing else { return }
        ui.refreshing = true
        ui.notice = nil
        Task { @MainActor in
            defer { ui.refreshing = false }
            do {
                _ = try await store.refreshModels(e)
                ui.notice = nil
            } catch {
                ui.notice = "Couldn't load models: \(error.localizedDescription)"
            }
        }
    }

    private func providerName(_ prefix: String) -> String {
        switch prefix.lowercased() {
        case "openai": return "OpenAI"
        case "anthropic": return "Anthropic"
        case "google": return "Google"
        case "deepseek": return "DeepSeek"
        case "grok": return "xAI Grok"
        case "qwen": return "Qwen"
        case "kimi": return "Kimi"
        case "minimax": return "MiniMax"
        case "z-ai": return "Z.ai"
        case "orcarouter": return "OrcaRouter"
        case "amazon": return "Amazon"
        case "meta": return "Meta"
        case "tencent": return "Tencent"
        case "xiaomi": return "Xiaomi"
        default: return prefix.prefix(1).uppercased() + prefix.dropFirst()
        }
    }
}
