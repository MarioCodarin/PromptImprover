import Foundation

/// Runtime prompt and wire-format rules derived from the target model ID.
///
/// Only models with documented special requirements diverge from `.standard`.
/// DeepSeek-V3 (`deepseek-chat`) stays `.standard` because it officially supports
/// system prompts, `temperature`, JSON mode, and few-shot examples.
public enum ModelProfile: String, Sendable, Equatable {
    case standard
    case deepSeekReasoner

    /// Auto-detects DeepSeek-R1 / `deepseek-reasoner` model IDs across direct and routed catalogs
    /// (e.g. `deepseek-reasoner`, `deepseek/deepseek-r1`, `deepseek-r1-0528`).
    public static func detect(model: String) -> ModelProfile {
        let m = model.lowercased()
        if m.contains("deepseek-reasoner") || m.contains("deepseek-r1") || m.contains("deepseek_r1") {
            return .deepSeekReasoner
        }
        return .standard
    }

    /// DeepSeek-R1 official guidance: avoid `role: "system"` and place instructions in `user`.
    public var mergeSystemIntoUser: Bool { self == .deepSeekReasoner }

    /// DeepSeek-R1 official guidance: few-shot examples degrade reasoning; prefer zero-shot.
    public var omitFewShotExemplar: Bool { self == .deepSeekReasoner }

    /// DeepSeek-R1 / thinking mode ignores or rejects `temperature`.
    public var omitTemperature: Bool { self == .deepSeekReasoner }
}
