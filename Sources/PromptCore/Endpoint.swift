import Foundation

public enum APIFormat: String, Codable, CaseIterable, Identifiable {
    case openAI = "OpenAI"
    case anthropic = "Anthropic"
    public var id: String { rawValue }
}

public struct Endpoint: Codable, Identifiable, Hashable {
    public var id = UUID()
    public var name: String
    public var baseURL: String
    public var format: APIFormat = .openAI
    public var models: [String] = []
    public var selectedModel: String?
    /// nil = don't send. Otherwise sent as `reasoning_effort` (OpenAI format only).
    public var reasoningEffort: String?

    /// First-run default. OrcaRouter speaks the OpenAI wire format, routes to every major provider,
    /// and its auto router is a safe model pick before the catalog has been fetched.
    public static let orcaRouter = Endpoint(
        name: "OrcaRouter",
        baseURL: "https://api.orcarouter.ai/v1",
        format: .openAI,
        models: ["orcarouter/auto"],
        selectedModel: "orcarouter/auto"
    )

    /// The stock OpenAI endpoint, kept as a preset and as the migration signature for old defaults.
    public static let openAI = Endpoint(name: "OpenAI", baseURL: "https://api.openai.com/v1")

    /// True for the OrcaRouter gateway. Gates OrcaRouter-only conveniences: the auto-router entry in
    /// the model list, the billed-cost usage header, and the console link.
    public var isOrcaRouter: Bool {
        guard let host = URL(string: baseURL)?.host?.lowercased() else { return false }
        return host == "orcarouter.ai" || host.hasSuffix(".orcarouter.ai")
    }

    /// Where to create an API key, when the provider has a public console.
    public var consoleURL: URL? {
        isOrcaRouter ? URL(string: "https://www.orcarouter.ai/console") : nil
    }

    /// Placeholder for the key field, tailored to the provider when we know it.
    public var keyPlaceholder: String {
        isOrcaRouter ? "sk-orca-…" : "Paste your key"
    }

    /// Base URL without surrounding whitespace or slashes: the string requests are actually built
    /// from, so two spellings of the same gateway compare equal.
    public var requestBase: String {
        baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    /// Scheme + host + effective port: the identity an API key is bound to. Nil when the URL is
    /// incomplete, so callers can tell "still typing" from "a different host".
    public var origin: String? {
        guard let url = URL(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased() else { return nil }
        let port = url.port ?? (scheme == "https" ? 443 : scheme == "http" ? 80 : 0)
        return "\(scheme)://\(host):\(port)"
    }

    public init(id: UUID = UUID(), name: String, baseURL: String, format: APIFormat = .openAI,
         models: [String] = [], selectedModel: String? = nil, reasoningEffort: String? = nil) {
        self.id = id; self.name = name; self.baseURL = baseURL; self.format = format
        self.models = models; self.selectedModel = selectedModel; self.reasoningEffort = reasoningEffort
    }

    /// Tolerant decoding: missing or unknown fields fall back to defaults instead of failing the whole list.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Endpoint"
        baseURL = try c.decodeIfPresent(String.self, forKey: .baseURL) ?? ""
        format = (try? c.decodeIfPresent(APIFormat.self, forKey: .format)) ?? .openAI
        models = (try? c.decodeIfPresent([String].self, forKey: .models)) ?? []
        selectedModel = try? c.decodeIfPresent(String.self, forKey: .selectedModel)
        reasoningEffort = try? c.decodeIfPresent(String.self, forKey: .reasoningEffort)
    }

    public static let presets: [Endpoint] = [
        .orcaRouter,
        .openAI,
        Endpoint(name: "Anthropic", baseURL: "https://api.anthropic.com/v1", format: .anthropic),
        Endpoint(name: "DeepSeek", baseURL: "https://api.deepseek.com/v1"),
        Endpoint(name: "OpenRouter", baseURL: "https://openrouter.ai/api/v1"),
        Endpoint(name: "Ollama (local)", baseURL: "http://localhost:11434/v1"),
    ]
}

