import SwiftUI
import PromptCore

// MARK: - Questions

struct QuestionsCard: View {
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var ui: QuickBarUI

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("\(vm.questions.count) question\(vm.questions.count == 1 ? "" : "s")")
                        .font(.heading)
                    Spacer()
                    Text("Unanswered become assumptions")
                        .font(.meta)
                        .foregroundStyle(.tertiary)
                }
                if let brief = vm.diagnosis?.brief.trimmingCharacters(in: .whitespacesAndNewlines),
                   !brief.isEmpty {
                    Text(brief)
                        .font(.meta)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Rectangle().fill(Color.hairline).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(Array(vm.questions.enumerated()), id: \.element.id) { i, q in
                        QuestionRow(number: i + 1, question: binding(q.id))
                    }
                }
                .padding(.vertical, 2)
            }
            .frame(maxHeight: max(240, ui.maxHeight * 0.52))

            Rectangle().fill(Color.hairline).frame(height: 1)

            HStack(spacing: 8) {
                Button("Skip") { vm.skipQuestions() }
                    .buttonStyle(.plain)
                    .font(.ui)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                Spacer()
                HStack(spacing: 4) {
                    Text("newline").font(.meta).foregroundStyle(.tertiary)
                    Keycap(keys: "⌥↩")
                }
                .padding(.trailing, 4)
                Keycap(keys: "⌘↩")
                Button("Write prompt") { vm.generate() }
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .card(padding: 16)
        .transition(.opacity.combined(with: .offset(y: 6)))
    }

    private func binding(_ id: UUID) -> Binding<ClarifyingQuestion> {
        Binding(
            get: { vm.questions.first { $0.id == id } ?? ClarifyingQuestion(question: "", why: "", options: []) },
            set: { new in if let i = vm.questions.firstIndex(where: { $0.id == id }) { vm.questions[i] = new } }
        )
    }
}

private struct QuestionRow: View {
    let number: Int
    @Binding var question: ClarifyingQuestion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(number)")
                    .font(.figure.weight(.medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: 14, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(question.question)
                        .font(.heading)
                        .fixedSize(horizontal: false, vertical: true)
                    if !question.why.isEmpty {
                        Text(question.why)
                            .font(.meta)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                if !question.options.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(Array(question.options.enumerated()), id: \.offset) { _, opt in
                            let isDefault = !question.default.isEmpty &&
                                opt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ==
                                question.default.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                            Chip(title: opt, selected: question.answer == opt, isDefault: isDefault) {
                                question.answer = question.answer == opt ? "" : opt
                            }
                        }
                    }
                }

                // Multi-line: a real answer is a sentence or three; ⌥↩ inserts a line break.
                TextField(question.options.isEmpty ? "Your answer" : "Or write your own answer",
                          text: $question.answer, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.ui)
                    .lineLimit(2...6)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))

                if !question.default.isEmpty {
                    Text("Default if skipped: \(question.default)")
                        .font(.meta)
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, 22)
        }
    }
}

/// Sharp selectable option tile (nested 8pt radius) used for clarifying options and feedback tags.
struct Chip: View {
    let title: String
    let selected: Bool
    var isDefault: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.spark)
                }
                Text(title)
                    .font(.ui)
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .lineLimit(1)
                if isDefault && !selected {
                    Text("default")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(selected ? Color.spark.opacity(0.14) : Color.raised))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(selected ? Color.spark.opacity(0.55) : Color.hairline))
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(title)
        .animation(.feedback, value: selected)
    }
}

// MARK: - Inline stage progress

/// Quiet 2px indeterminate hairline sweep along the top edge of an active card.
struct StageProgressBar: View {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if active {
            if reduceMotion {
                Rectangle()
                    .fill(Color.spark.opacity(0.6))
                    .frame(height: 2)
                    .allowsHitTesting(false)
            } else {
                GeometryReader { geo in
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                        let w = geo.size.width * 0.28
                        let x = -w + (geo.size.width + w) * t
                        Rectangle()
                            .fill(Color.spark.opacity(0.85))
                            .frame(width: w, height: 2)
                            .offset(x: x)
                    }
                }
                .frame(height: 2)
                .clipped()
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
    }
}

// MARK: - Result (compact preview)

struct ResultPreview: View {
    @EnvironmentObject var vm: ImproverViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if vm.output.isEmpty {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.spark)
                            .frame(width: 6, height: 6)
                        Text(vm.phase.label.isEmpty ? "Writing the prompt" : vm.phase.label)
                            .font(.ui)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                } else {
                    Text(vm.output)
                        .font(.system(size: 12, design: .monospaced))
                        .lineSpacing(5)
                        .foregroundStyle(Color.primary.opacity(0.9))
                        .lineLimit(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                }
            }
            .padding(16)
            .contentShape(Rectangle())
            .onTapGesture { if !vm.output.isEmpty { vm.expanded = true } }

            Rectangle().fill(Color.hairline).frame(height: 1)

            HStack(spacing: 8) {
                if vm.isBusy {
                    HStack(spacing: 6) {
                        Text(vm.phase.label)
                            .font(.meta)
                            .foregroundStyle(.secondary)
                        if wordCount > 0 {
                            Text("· \(wordCount) words")
                                .font(.figure)
                                .foregroundStyle(.tertiary)
                        }
                    }
                } else {
                    Thumbs()
                }
                Spacer()
                if let q = vm.qualityLine {
                    QualityBadge(text: q)
                }
                Button("Expand") { vm.expanded = true }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(vm.output.isEmpty)
                CopyButton()
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
        }
        .overlay(alignment: .top) { StageProgressBar(active: vm.isBusy) }
        .card()
    }

    private var wordCount: Int { vm.output.split(whereSeparator: \.isWhitespace).count }
}

// MARK: - Result (expanded)

struct ExpandedResult: View {
    @EnvironmentObject var vm: ImproverViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { vm.expanded = false } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 12))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Collapse")
                .accessibilityLabel("Collapse")
                Keycap(keys: "esc")

                Text("Prompt")
                    .font(.heading)
                    .padding(.leading, 4)

                if vm.isBusy {
                    Text(vm.phase.label)
                        .font(.meta)
                        .foregroundStyle(.secondary)
                    Button { vm.cancel() } label: {
                        Image(systemName: "stop.circle")
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Stop")
                    .accessibilityLabel("Stop")
                }

                Spacer()

                Text("\(wordCount) words · ~\(vm.output.count / 4) tokens")
                    .font(.figure)
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                SaveButton()
                CopyButton()
            }
            .padding(.horizontal, 12)
            .frame(height: 44)

            Rectangle().fill(Color.hairline).frame(height: 1)

            if !vm.analysis.isEmpty {
                DisclosureGroup {
                    Text(vm.analysis)
                        .font(.ui)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(.top, 8)
                } label: {
                    Text("Diagnosis")
                        .font(.ui)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                Rectangle().fill(Color.hairline).frame(height: 1)
            }

            QualityPanel()

            ScrollView {
                Text(vm.output)
                    .font(.system(size: 12.5, design: .monospaced))
                    .lineSpacing(6)
                    .foregroundStyle(Color.primary.opacity(0.92))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
            }
            .frame(maxHeight: .infinity)

            if vm.phase == .done {
                Rectangle().fill(Color.hairline).frame(height: 1)
                HStack(spacing: 8) {
                    Thumbs()
                    Rectangle().fill(Color.hairline).frame(width: 1, height: 16)
                    HStack(spacing: 8) {
                        TextField("Refine (e.g. shorter, add a table, for Claude Code)",
                                  text: $vm.refineText, axis: .vertical)
                            .textFieldStyle(.plain)
                            .font(.ui)
                            .lineLimit(1...4)
                            .onSubmit { vm.refine() }
                        Button("Refine") { vm.refine() }
                            .buttonStyle(QuietButtonStyle())
                            .disabled(vm.refineText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 4)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
        }
        .overlay(alignment: .top) { StageProgressBar(active: vm.isBusy) }
        .card()
    }

    private var wordCount: Int { vm.output.split(whereSeparator: \.isWhitespace).count }
}

/// Writes the prompt, and the acceptance tests beside it when there are any, to disk.
private struct SaveButton: View {
    @EnvironmentObject var vm: ImproverViewModel

    var body: some View {
        Button("Save") { save() }
            .buttonStyle(QuietButtonStyle())
            .disabled(vm.output.isEmpty || vm.isBusy)
    }

    private func save() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "prompt.md"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try vm.output.write(to: url, atomically: true, encoding: .utf8)
            if let suite = vm.evalSuite, !suite.cases.isEmpty {
                let tests = url.deletingPathExtension().appendingPathExtension("tests.md")
                try suite.markdown.write(to: tests, atomically: true, encoding: .utf8)
            }
        } catch {
            vm.error = "Could not save: \(error.localizedDescription)"
        }
    }
}

private struct CopyButton: View {
    @EnvironmentObject var vm: ImproverViewModel
    var body: some View {
        Button(vm.copied ? "Copied" : "Copy") { vm.copyOutput() }
            .buttonStyle(PrimaryButtonStyle())
            .help("Copy (⇧⌘C)")
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(vm.output.isEmpty || vm.isBusy)
    }
}

// MARK: - Feedback

final class FeedbackUI: ObservableObject {
    @Published var open = false
    @Published var positive = true
    @Published var tags: Set<String> = []
}

private struct Thumbs: View {
    @EnvironmentObject var vm: ImproverViewModel
    @EnvironmentObject var profiles: ProfileStore
    @StateObject private var ui = FeedbackUI()

    var body: some View {
        HStack(spacing: 2) {
            thumb(true)
            thumb(false)
        }
        .popover(isPresented: $ui.open, arrowEdge: .bottom) { picker }
    }

    private func thumb(_ up: Bool) -> some View {
        let active = vm.rated == up
        return Button {
            ui.positive = up; ui.tags = []; ui.open = true
        } label: {
            Image(systemName: up ? (active ? "hand.thumbsup.fill" : "hand.thumbsup")
                                 : (active ? "hand.thumbsdown.fill" : "hand.thumbsdown"))
                .font(.system(size: 12))
                .foregroundStyle(active ? (up ? Color.ok : Color.warn) : Color.secondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(vm.rated != nil)
        .help(up ? "Good prompt" : "Needs work")
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ui.positive ? "What worked" : "What was off")
                .font(.heading)
            FlowLayout(spacing: 6) {
                ForEach(ui.positive ? FeedbackTag.positive : FeedbackTag.negative, id: \.self) { t in
                    Chip(title: t, selected: ui.tags.contains(t)) {
                        if ui.tags.contains(t) { ui.tags.remove(t) } else { ui.tags.insert(t) }
                    }
                }
            }
            HStack {
                if profiles.profile.learnFromFeedback {
                    Text("Shapes future prompts").font(.meta).foregroundStyle(.tertiary)
                }
                Spacer()
                Button("Send") {
                    vm.rate(positive: ui.positive, tags: Array(ui.tags).sorted(), profile: profiles)
                    ui.open = false
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 300)
        .background(Color.barSurface)
    }
}

// MARK: - Small pieces

final class ConnectUI: ObservableObject {
    @Published var key = ""
    @Published var busy = false
    @Published var error: String?
    @Published var reveal = false
}

struct ConnectCard: View {
    @EnvironmentObject var store: EndpointStore
    @EnvironmentObject var ui: QuickBarUI
    @StateObject private var state = ConnectUI()

    private var placeholder: String { store.selected?.keyPlaceholder ?? "Paste your key" }
    private var subtitle: String {
        if store.selected?.isOrcaRouter == true {
            return "Paste your OrcaRouter key (sk-orca-…). Stored in the macOS Keychain."
        }
        return "Paste an API key for this endpoint. Stored in the macOS Keychain."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Circle()
                    .fill(Color.warn)
                    .frame(width: 6, height: 6)
                    .padding(.top, 5)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connect \(store.selected?.name ?? "provider")").font(.heading)
                    Text(subtitle)
                        .font(.meta)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if let url = store.selected?.consoleURL {
                    Button("Get a key") { NSWorkspace.shared.open(url) }
                        .buttonStyle(QuietButtonStyle())
                        .help("Open the OrcaRouter console")
                }
                Button("Settings") { ui.openSettings() }
                    .buttonStyle(QuietButtonStyle())
            }

            HStack(spacing: 8) {
                Group {
                    if state.reveal {
                        TextField("API key", text: $state.key, prompt: Text(placeholder))
                    } else {
                        SecureField("API key", text: $state.key, prompt: Text(placeholder))
                    }
                }
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
                .disabled(state.busy)
                .onSubmit { Task { await connect() } }

                Button { state.reveal.toggle() } label: {
                    Image(systemName: state.reveal ? "eye.slash" : "eye")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(state.busy)
                .help(state.reveal ? "Hide" : "Show")
                .accessibilityLabel(state.reveal ? "Hide API key" : "Show API key")

                Button(state.busy ? "Connecting" : "Save & connect") { Task { await connect() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(state.busy || state.key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .onChange(of: state.key) { if state.error != nil { state.error = nil } }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))

            if let err = state.error {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(Color.bad).frame(width: 5, height: 5)
                    Text(err)
                        .font(.meta)
                        .foregroundStyle(Color.bad)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }
        .card(padding: 16, radius: 14)
    }

    private func connect() async {
        guard !state.busy, let e = store.selected else { return }
        let k = state.key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !k.isEmpty else { state.error = "Enter an API key first."; return }
        state.busy = true
        state.error = nil
        do {
            _ = try await store.connect(e, apiKey: k)
            if store.selected?.id == e.id { state.key = "" }
        } catch {
            state.error = error.localizedDescription
        }
        state.busy = false
    }
}

struct ErrorRow: View {
    @EnvironmentObject var vm: ImproverViewModel
    let message: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(Color.bad).frame(width: 6, height: 6).padding(.top, 2)
            Text(message)
                .font(.ui)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { vm.error = nil } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tertiary)
            .help("Dismiss")
            .accessibilityLabel("Dismiss error")
        }
        .card(padding: 12, radius: 12)
    }
}

// MARK: - Shared styling
//
// Direction: calm, exact, architectural. Neutral graphite ramp (#0E0E10 → #141416 → #1C1C1F),
// hairline rules, off-white primary actions, and coral (#CC6B4D) reserved strictly for active
// state, selection, the chevron mark, and the live progress edge.

extension Color {
    /// Brand accent from the logo's spark, reserved for active state and key selections.
    static let spark = Color(red: 0.80, green: 0.42, blue: 0.30)
    /// Deepest neutral surface (Settings sidebar, inset panels).
    static let canvas = Color(red: 0.055, green: 0.055, blue: 0.063)
    /// Primary elevated card / bar surface.
    static let barSurface = Color(red: 0.078, green: 0.078, blue: 0.086)
    /// Raised interactive surface (inputs, chips, quiet buttons, active nav row).
    static let raised = Color(red: 0.110, green: 0.110, blue: 0.122)
    /// Hover / pressed step above `raised`.
    static let raisedHover = Color(red: 0.145, green: 0.145, blue: 0.157)
    /// Hairline border rules.
    static let hairline = Color.white.opacity(0.08)
    static let hairlineStrong = Color.white.opacity(0.14)
    /// Off-white primary action surface with dark ink.
    static let paper = Color(red: 0.937, green: 0.925, blue: 0.902)
    static let inkOnPaper = Color(red: 0.067, green: 0.067, blue: 0.075)
    /// Semantic colours, muted to sit cleanly on neutral graphite.
    static let ok = Color(red: 0.37, green: 0.66, blue: 0.47)
    static let warn = Color(red: 0.85, green: 0.64, blue: 0.35)
    static let bad = Color(red: 0.87, green: 0.42, blue: 0.40)
}

extension Font {
    static let meta = Font.system(size: 11)
    static let ui = Font.system(size: 12)
    static let heading = Font.system(size: 13, weight: .medium)
    static let entry = Font.system(size: 14.5)
    static let figure = Font.system(size: 11, design: .monospaced)
}

extension Animation {
    static let feedback = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.15)
    static let enter = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.24)
}

extension View {
    /// Unified dark graphite surface with hairline edge, subtle top highlight, and restrained shadow.
    func card(padding: CGFloat = 0, radius: CGFloat = 16, focused: Bool = false) -> some View {
        self.padding(padding)
            .background(
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(Color.barSurface.opacity(0.98))
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(LinearGradient(colors: [Color.white.opacity(0.035), .clear],
                                             startPoint: .top, endPoint: .center))
                        .frame(height: 36)
                        .clipped()
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(focused ? Color.hairlineStrong : Color.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
    }

    /// Flat hairline card for Settings (no drop shadow inside a window).
    func settingsCard(padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.barSurface))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.hairline))
    }
}

struct Keycap: View {
    let keys: String
    var body: some View {
        Text(keys)
            .font(.system(size: 10.5, weight: .medium, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.52))
            .padding(.horizontal, 5)
            .frame(minWidth: 20, minHeight: 20)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.raised))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Color.hairline))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Color.inkOnPaper)
            .padding(.horizontal, 12)
            .frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.paper.opacity(configuration.isPressed ? 0.88 : 1)))
            .opacity(enabled ? 1 : 0.38)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.feedback, value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui)
            .foregroundStyle(Color.primary.opacity(0.88))
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(configuration.isPressed ? Color.raisedHover : Color.raised))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.hairline))
            .opacity(enabled ? 1 : 0.38)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.feedback, value: configuration.isPressed)
    }
}

struct DestructiveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui)
            .foregroundStyle(Color.bad)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.bad.opacity(configuration.isPressed ? 0.16 : 0.08)))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.bad.opacity(0.24)))
            .opacity(enabled ? 1 : 0.38)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.feedback, value: configuration.isPressed)
    }
}

extension PromptTarget {
    var icon: String {
        switch self {
        case .agentTask: return "bolt.horizontal"
        case .systemPrompt: return "gearshape.2"
        case .chat: return "bubble.left"
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(ProposedViewSize(width: maxW.isFinite ? maxW : nil, height: nil))
            if x > 0 && x + s.width > maxW { y += rowH + spacing; x = 0; rowH = 0 }
            x += s.width + spacing
            rowH = max(rowH, s.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: widest, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + s.width > bounds.maxX { y += rowH + spacing; x = bounds.minX; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}
