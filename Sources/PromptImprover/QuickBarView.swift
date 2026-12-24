import SwiftUI
import PromptCore

// MARK: - Root: cards stacked on top of the bar

struct QuickBarView: View {
    @EnvironmentObject var store: EndpointStore
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var ui: QuickBarUI

    private var missingKey: Bool { store.selected.map { !store.hasKey($0) } ?? true }
    private var connectIdentity: String {
        guard let e = store.selected else { return "none" }
        return "\(e.id.uuidString)|\(e.requestBase)"
    }
    private var hasResult: Bool { !vm.output.isEmpty || vm.isBusy }
    private var showExpanded: Bool { vm.expanded && hasResult }

    var body: some View {
        VStack(spacing: 8) {
            if let err = vm.error, !(missingKey && err == LLMError.missingKey.errorDescription) {
                ErrorRow(message: err)
            }
            if missingKey { ConnectCard().id(connectIdentity) }

            if showExpanded {
                ExpandedResult()
                    .frame(height: max(280, min(680, ui.maxHeight - 280)))
                    .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .bottom)))
            } else {
                if !vm.questions.isEmpty && vm.phase == .answering { QuestionsCard() }
                if hasResult { ResultPreview().transition(.opacity.combined(with: .offset(y: 4))) }
            }

            PromptBar()
        }
        .frame(width: showExpanded ? 780 : 660)
        .padding(QuickBarController.shadowMargin)
        .fixedSize(horizontal: false, vertical: true)
        .tint(.spark)
        .environment(\.colorScheme, .dark)
        .animation(.enter, value: vm.phase)
        .animation(.enter, value: vm.expanded)
        .onChange(of: missingKey) {
            if !missingKey, vm.error == LLMError.missingKey.errorDescription { vm.error = nil }
        }
        .task {
            guard !vm.didAutoFetch, let e = store.selected, store.hasKey(e) else { return }
            vm.didAutoFetch = true
            do { try await store.refreshModels(e) }
            catch { vm.reportBackground("Couldn't load models: \(error.localizedDescription)") }
        }
    }
}

// MARK: - Command bar

struct PromptBar: View {
    @EnvironmentObject var store: EndpointStore
    @EnvironmentObject var profiles: ProfileStore
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var ui: QuickBarUI
    @FocusState private var focused: Bool

    private var canSend: Bool { !vm.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func send() {
        guard canSend, !vm.isBusy, vm.phase != .answering else { return }
        vm.start(store: store, profile: profiles)
    }

    private func submit() {
        guard vm.phase != .done else { return }
        send()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                AppMenu()
                    .padding(.top, 4)

                TextField("Describe what you want to build or ask", text: $vm.draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.entry)
                    .lineSpacing(4)
                    .lineLimit(1...(vm.expanded ? 3 : 8))
                    .focused($focused)
                    .onSubmit(submit)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)

                SendButton(canSend: canSend) {
                    vm.isBusy ? vm.cancel() : send()
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 12)
            .padding(.top, 16)
            .padding(.bottom, 8)

            HStack(spacing: 16) {
                TargetMenu()
                ModelMenu()
                OptionsMenu()

                Spacer(minLength: 0)

                if vm.phase != .idle && !vm.isBusy {
                    Button {
                        vm.reset()
                        focused = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .medium))
                            Text("New")
                                .font(.ui)
                        }
                        .foregroundStyle(.secondary)
                        .frame(height: 24)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("New prompt")
                }

                Button { ui.openSettings() } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Settings & API keys (⌘,)")
                .accessibilityLabel("Settings and API keys")

                if canSend && !vm.isBusy && vm.phase != .answering {
                    Text(vm.phase == .done ? "⌘↩" : "↩")
                        .font(.meta)
                        .foregroundStyle(.tertiary)
                        .transition(.opacity)
                }
            }
            // Lines up with the text field: inset, mark, gap.
            .padding(.leading, 48)
            .padding(.trailing, 16)
            .frame(height: 32)
            .padding(.bottom, 8)
        }
        .animation(.feedback, value: canSend)
        .card(radius: 16, focused: focused)
        .onAppear { focused = true }
        .onChange(of: ui.focusToken) { focused = true }
    }
}

private struct SendButton: View {
    @EnvironmentObject var vm: ImproverViewModel
    let canSend: Bool
    let action: () -> Void

    private var live: Bool { (canSend && vm.phase != .answering) || vm.isBusy }

    var body: some View {
        Button(action: action) {
            Image(systemName: vm.isBusy ? "stop.fill" : "arrow.up")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(vm.isBusy ? Color.primary : (live ? Color.inkOnPaper : Color.secondary.opacity(0.5)))
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(vm.isBusy ? Color.raisedHover : (live ? Color.paper : Color.raised)))
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .animation(.feedback, value: live)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(vm.phase == .answering || (vm.expanded && vm.phase == .done)
                          ? nil
                          : KeyboardShortcut(.return, modifiers: .command))
        .disabled(!live)
        .help(vm.isBusy ? "Stop" : "Improve prompt")
    }
}

private struct AppMenu: View {
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var ui: QuickBarUI

    var body: some View {
        Menu {
            Button("Settings & API Keys…") { ui.openSettings() }
                .keyboardShortcut(",")
            Button("New prompt") { vm.reset() }
            Button("Hide") { ui.hide() }
            Divider()
            Button("Quit Prompt Improver") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(nsImage: PromptGlyph.image)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .tint(Color.secondary)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Prompt Improver menu")
    }
}

private struct TargetMenu: View {
    @EnvironmentObject var vm: ImproverViewModel

    var body: some View {
        Menu {
            Picker("Write for", selection: $vm.target) {
                ForEach(PromptTarget.allCases) { t in
                    Label(t.rawValue, systemImage: t.icon).tag(t)
                }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: vm.target.icon)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                Text(vm.target.rawValue)
                    .font(.ui)
                    .foregroundStyle(.secondary)
            }
        }
        .menuStyle(.borderlessButton)
        .tint(Color.secondary)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("What the prompt is for")
    }
}

private struct OptionsMenu: View {
    @EnvironmentObject var vm: ImproverViewModel

    var body: some View {
        Menu {
            Picker("Depth", selection: $vm.rigor) {
                ForEach(Rigor.allCases) { r in Text(r.rawValue).tag(r) }
            }
            .pickerStyle(.inline)
            Divider()
            Toggle("Ask clarifying questions", isOn: $vm.askQuestions)
            Toggle("Use Superpowers workflow", isOn: $vm.useSuperpowers)
                .disabled(vm.target != .agentTask)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                Text(vm.rigor.rawValue)
                    .font(.ui)
                    .foregroundStyle(.secondary)
            }
        }
        .menuStyle(.borderlessButton)
        .tint(Color.secondary)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("\(vm.rigor.rawValue): \(vm.rigor.blurb) · Questions \(vm.askQuestions ? "on" : "off") · Superpowers \(vm.target == .agentTask && vm.useSuperpowers ? "on" : "off")")
    }
}

enum PromptGlyph {
    static let image: NSImage = {
        let img = NSImage(size: NSSize(width: 20, height: 20), flipped: true) { _ in
            NSColor(Color.paper).set()
            let chevron = NSBezierPath()
            chevron.lineWidth = 2
            chevron.lineCapStyle = .round
            chevron.lineJoinStyle = .round
            chevron.move(to: NSPoint(x: 4, y: 5))
            chevron.line(to: NSPoint(x: 9.5, y: 10))
            chevron.line(to: NSPoint(x: 4, y: 15))
            chevron.stroke()
            NSColor(Color.spark).set()
            NSBezierPath(roundedRect: NSRect(x: 12, y: 4, width: 4, height: 12), xRadius: 1, yRadius: 1).fill()
            return true
        }
        img.isTemplate = false
        return img
    }()
}
