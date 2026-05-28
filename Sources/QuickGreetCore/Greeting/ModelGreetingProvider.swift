import Foundation

public protocol ModelGreetingProviding: Sendable {
    func generateGreeting(request: ModelGreetingRequest) async throws -> String
}

public struct ModelGreetingRequest: Equatable, Sendable {
    public var prompt: String
    public var apiKey: String
    public var baseURL: String
    public var model: String

    public init(prompt: String, apiKey: String, baseURL: String, model: String) {
        self.prompt = prompt
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.model = model
    }
}

public struct DisabledModelGreetingProvider: ModelGreetingProviding {
    public init() {}

    public func generateGreeting(request: ModelGreetingRequest) async throws -> String {
        throw ModelGreetingProviderError.disabled
    }
}

public enum ModelGreetingProviderError: Error {
    case disabled
    case invalidConfiguration
    case requestFailed(Int)
    case requestFailedWithMessage(Int, String)
    case emptyResponse
}

public struct OpenAICompatibleModelGreetingProvider: ModelGreetingProviding {
    private let urlSession: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    public init(urlSession: URLSession = .shared) {
        self.urlSession = urlSession
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
    }

    public func generateGreeting(request: ModelGreetingRequest) async throws -> String {
        let endpoint = try chatCompletionsEndpoint(from: request.baseURL)
        let payload = ChatCompletionRequest(
            model: request.model,
            messages: [
                ChatMessage(role: "user", content: request.prompt)
            ],
            temperature: 0.7
        )
        var urlRequest = URLRequest(url: endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let trimmedKey = request.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            urlRequest.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
        }
        urlRequest.httpBody = try encoder.encode(payload)

        let (data, response) = try await urlSession.data(for: urlRequest)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode)
        else {
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            if let message = serverErrorMessage(from: data) {
                throw ModelGreetingProviderError.requestFailedWithMessage(statusCode, message)
            }
            throw ModelGreetingProviderError.requestFailed(statusCode)
        }

        let completion = try decoder.decode(ChatCompletionResponse.self, from: data)
        guard let rawContent = completion.choices.first?.message.content,
              let content = ModelGreetingResponseCleaner.clean(rawContent)
        else {
            throw ModelGreetingProviderError.emptyResponse
        }

        return content
    }

    private func chatCompletionsEndpoint(from baseURLString: String) throws -> URL {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed),
              components.scheme != nil,
              components.host != nil
        else {
            throw ModelGreetingProviderError.invalidConfiguration
        }

        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasSuffix("chat/completions") {
            return try resolvedURL(from: components)
        }

        components.path = "/" + ([path, "chat/completions"].filter { !$0.isEmpty }.joined(separator: "/"))
        return try resolvedURL(from: components)
    }

    private func resolvedURL(from components: URLComponents) throws -> URL {
        guard let url = components.url else {
            throw ModelGreetingProviderError.invalidConfiguration
        }

        return url
    }

    private func serverErrorMessage(from data: Data) -> String? {
        if let errorResponse = try? decoder.decode(ChatCompletionErrorResponse.self, from: data) {
            return errorResponse.error.message.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        }

        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nilIfEmpty
    }
}

public enum ModelGreetingResponseCleaner {
    public static func clean(_ value: String) -> String? {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        text = removeClosedThinkBlocks(from: text)

        if text.lowercased().hasPrefix("<think>") {
            return nil
        }

        text = text
            .replacingOccurrences(of: #"\A```(?:text|markdown)?\s*"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s*```\z"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !isMetaReasoningLine($0) }
        text = lines.joined(separator: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty,
              containsCJK(text),
              !looksLikeReasoning(text)
        else {
            return nil
        }

        return concise(text)
    }

    private static func removeClosedThinkBlocks(from value: String) -> String {
        value.replacingOccurrences(
            of: #"(?is)<think>.*?</think>"#,
            with: "",
            options: .regularExpression
        )
    }

    private static func isMetaReasoningLine(_ line: String) -> Bool {
        let lowercased = line.lowercased()
        return [
            "the user asks",
            "then there are principles",
            "principles:",
            "reference content",
            "relationship classification",
            "use language",
            "the user wants",
            "no prefix",
            "natural short message"
        ].contains { lowercased.contains($0) }
    }

    private static func looksLikeReasoning(_ value: String) -> Bool {
        let lowercased = value.lowercased()
        return lowercased.contains("<think>")
            || lowercased.contains("the user asks")
            || lowercased.contains("then there are principles")
            || lowercased.contains("natural short message")
    }

    private static func containsCJK(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(Int(scalar.value))
        }
    }

    private static func concise(_ value: String) -> String {
        let sentenceEndings = CharacterSet(charactersIn: "。！？!?")
        if let endIndex = value.unicodeScalars.firstIndex(where: { sentenceEndings.contains($0) }) {
            let stringIndex = String.Index(endIndex, within: value) ?? value.startIndex
            return String(value[...stringIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let maxLength = 80
        guard value.count > maxLength else {
            return value
        }

        return String(value.prefix(maxLength)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct ChatCompletionRequest: Encodable {
    var model: String
    var messages: [ChatMessage]
    var temperature: Double
}

private struct ChatMessage: Codable {
    var role: String
    var content: String
}

private struct ChatCompletionResponse: Decodable {
    var choices: [Choice]

    struct Choice: Decodable {
        var message: ChatMessage
    }
}

private struct ChatCompletionErrorResponse: Decodable {
    var error: ErrorBody

    struct ErrorBody: Decodable {
        var message: String
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
