import Foundation

public protocol ModelGreetingProviding: Sendable {
    func generateGreeting(prompt: String, apiKey: String) async throws -> String
}

public struct DisabledModelGreetingProvider: ModelGreetingProviding {
    public init() {}

    public func generateGreeting(prompt: String, apiKey: String) async throws -> String {
        throw ModelGreetingProviderError.disabled
    }
}

public enum ModelGreetingProviderError: Error {
    case disabled
    case emptyResponse
}
