import SwiftUI
import PromptCore

struct QualityBadge: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.figure)
            .monospacedDigit()
            .foregroundStyle(.tertiary)
            .help("Structure is the deterministic linter: same input, same score, every time. "
                  + "Review (Deep) lists quoted defects the linter cannot see, such as invented facts.")
    }
}

struct QualityPanel: View {
    @EnvironmentObject var vm: ImproverViewModel
    @StateObject private var ui = QualityUI()

    var body: some View {
        if vm.lint != nil || vm.critique != nil {
            DisclosureGroup(isExpanded: $ui.open) {
                VStack(alignment: .leading, spacing: 14) {
                    metricsStrip
                    if let c = vm.critique { verdict(c) }
                    if let l = vm.lint { structure(l) }
                    if let s = vm.evalSuite { tests(s) }
                }
                .padding(.top, 10)
                .padding(.bottom, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                HStack(spacing: 8) {
                    Circle().fill(tint).frame(width: 6, height: 6)
                    Text("Quality").font(.ui.weight(.medium))
                    if let line = vm.qualityLine {
                        Text(line)
                            .font(.figure)
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            Rectangle().fill(Color.hairline).frame(height: 1)
        }
    }

    private var tint: Color {
        guard let l = vm.lint else { return .secondary }
        if !l.blockers.isEmpty { return .bad }
        return l.isClean ? .ok : .warn
    }

    private static func formatCost(_ value: Double) -> String {
        let digits = value > 0 && value < 0.001 ? 5 : (value < 0.01 ? 4 : 3)
        return "$" + String(format: "%.\(digits)f", value)
    }

    private var metricsStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let l = vm.lint {
                ScoreRow(label: "Structure", value: l.score, suffix: "/100",
                         help: "Deterministic linter. Same input, same score, every time.")
                Text(l.summary).font(.meta).foregroundStyle(.secondary)
            }

            // Compact tabular metadata bar
            HStack(spacing: 12) {
                metric("\(vm.calls)", label: vm.calls == 1 ? "call" : "calls")
                metric(String(format: "%.1fs", vm.elapsed), label: "time")
                metric("\(vm.tokensIn)/\(vm.tokensOut)", label: "tokens")
                if let c = vm.costUSD {
                    metric(Self.formatCost(c), label: "cost")
                }
                if let cr = vm.critique {
                    metric(cr.issues.isEmpty ? "Clean" : "\(cr.issues.count)", label: "review")
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.raised))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline))

            if let c = vm.critique, !c.strengths.isEmpty {
                Text("Working: " + c.strengths.joined(separator: " · "))
                    .font(.meta).foregroundStyle(.secondary)
            }
            if let note = repairNote {
                Text(note).font(.meta).foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if vm.timedOut {
                Text("The run reached its time limit. The prompt is complete; later stages did not run.")
                    .font(.meta).foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func metric(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.figure.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(Color.primary.opacity(0.9))
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
    }

    private func verdict(_ c: Critique) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !c.summary.isEmpty {
                Text(c.summary).font(.ui).foregroundStyle(Color.primary.opacity(0.88))
            }
            ForEach(Array(c.issues.enumerated()), id: \.offset) { _, issue in
                IssueRow(severity: issue.severity.rawValue,
                         title: "\(issue.axis) · \(issue.problem)",
                         detail: issue.quote.isEmpty ? issue.fix : "\u{201C}\(issue.quote)\u{201D} → \(issue.fix)")
            }
        }
    }

    private var repairNote: String? {
        switch vm.repairOutcome {
        case .applied:
            return "One repair pass was applied. Review issues, if any, describe the text before it — refine if you want more changed."
        case .reverted:
            let why = vm.repairNote.map { " \($0.prefix(1).uppercased())\($0.dropFirst())." } ?? ""
            return "A repair was attempted and discarded.\(why) The prompt below is the pre-repair text."
        case .none:
            return nil
        }
    }

    private func structure(_ l: PromptLinter.Report) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if l.issues.isEmpty {
                Text("No structural defects").font(.meta).foregroundStyle(.secondary)
            }
            ForEach(l.issues) { issue in
                IssueRow(severity: issue.severity.rawValue, title: issue.title, detail: issue.detail)
            }
        }
    }

    private func tests(_ s: EvalSuite) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(Color.hairline).frame(height: 1)
            HStack {
                Text("Acceptance tests").font(.ui.weight(.medium))
                Spacer()
                Button(vm.copied ? "Copied" : "Copy tests") { vm.copyTests() }
                    .buttonStyle(QuietButtonStyle())
            }
            ForEach(Array(s.cases.enumerated()), id: \.offset) { _, c in
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.name).font(.ui)
                    if !c.trap.isEmpty {
                        Text(c.trap).font(.meta).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

final class QualityUI: ObservableObject { @Published var open = false }

private struct ScoreRow: View {
    let label: String
    let value: Int
    let suffix: String
    var help: String? = nil

    private var barColor: Color {
        if value >= 90 { return .ok }
        if value >= 70 { return .warn }
        return .bad
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(label).font(.meta).foregroundStyle(.secondary).frame(width: 60, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(barColor.opacity(0.85))
                        .frame(width: max(2, geo.size.width * CGFloat(min(100, max(0, value))) / 100))
                }
            }
            .frame(height: 4)
            Text("\(value)\(suffix)")
                .font(.figure.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(Color.primary.opacity(0.9))
                .fixedSize()
                .frame(minWidth: 48, alignment: .trailing)
        }
        .help(help ?? "")
    }
}

private struct IssueRow: View {
    let severity: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(severity.prefix(1).uppercased())
                .font(.figure.weight(.medium))
                .foregroundStyle(color)
                .frame(width: 12, alignment: .leading)
                .help(severity)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.ui)
                    .fixedSize(horizontal: false, vertical: true)
                if !detail.isEmpty {
                    Text(detail).font(.meta).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var color: Color {
        switch severity {
        case "blocker": return .bad
        case "major": return .warn
        default: return .secondary
        }
    }
}
