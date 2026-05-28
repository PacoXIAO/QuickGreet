import XCTest
@testable import QuickGreetCore

final class ModelGreetingProviderTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testOpenAICompatibleProviderPostsChatCompletionRequest() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let provider = OpenAICompatibleModelGreetingProvider(urlSession: URLSession(configuration: configuration))
        let request = ModelGreetingRequest(
            prompt: "请写一条自然问候",
            apiKey: "test-key",
            baseURL: "https://api.minimax.io/v1",
            model: "MiniMax-M2.7"
        )

        MockURLProtocol.handler = { urlRequest in
            XCTAssertEqual(urlRequest.url?.absoluteString, "https://api.minimax.io/v1/chat/completions")
            XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(urlRequest.bodyData)
            let payload = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            XCTAssertEqual(payload?["model"] as? String, "MiniMax-M2.7")
            let messages = try XCTUnwrap(payload?["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.first?["role"] as? String, "user")
            XCTAssertEqual(messages.first?["content"] as? String, "请写一条自然问候")

            let response = HTTPURLResponse(
                url: try XCTUnwrap(urlRequest.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )
            let data = """
            {
              "choices": [
                {
                  "message": {
                    "role": "assistant",
                    "content": "刚看到这条消息，觉得你可能会感兴趣。"
                  }
                }
              ]
            }
            """.data(using: .utf8)!
            return (try XCTUnwrap(response), data)
        }

        let greeting = try await provider.generateGreeting(request: request)

        XCTAssertEqual(greeting, "刚看到这条消息，觉得你可能会感兴趣。")
    }

    func testOpenAICompatibleProviderOmitsAuthorizationHeaderWhenAPIKeyIsEmpty() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let provider = OpenAICompatibleModelGreetingProvider(urlSession: URLSession(configuration: configuration))
        let request = ModelGreetingRequest(
            prompt: "请写一条自然问候",
            apiKey: " ",
            baseURL: "https://openrouter.ai/api/v1",
            model: "openrouter/free"
        )

        MockURLProtocol.handler = { urlRequest in
            XCTAssertNil(urlRequest.value(forHTTPHeaderField: "Authorization"))

            let response = HTTPURLResponse(
                url: try XCTUnwrap(urlRequest.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )
            let data = """
            {
              "choices": [
                {
                  "message": {
                    "role": "assistant",
                    "content": "看到这条更新，觉得和你最近关注的方向挺贴近。"
                  }
                }
              ]
            }
            """.data(using: .utf8)!
            return (try XCTUnwrap(response), data)
        }

        let greeting = try await provider.generateGreeting(request: request)

        XCTAssertEqual(greeting, "看到这条更新，觉得和你最近关注的方向挺贴近。")
    }

    func testOpenAICompatibleProviderPreservesServerErrorMessage() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let provider = OpenAICompatibleModelGreetingProvider(urlSession: URLSession(configuration: configuration))
        let request = ModelGreetingRequest(
            prompt: "请只回复：QuickGreet OK",
            apiKey: "bad-key",
            baseURL: "https://api.example.com/v1",
            model: "missing-model"
        )

        MockURLProtocol.handler = { urlRequest in
            let response = HTTPURLResponse(
                url: try XCTUnwrap(urlRequest.url),
                statusCode: 401,
                httpVersion: nil,
                headerFields: nil
            )
            let data = """
            {
              "error": {
                "message": "Incorrect API key provided"
              }
            }
            """.data(using: .utf8)!
            return (try XCTUnwrap(response), data)
        }

        do {
            _ = try await provider.generateGreeting(request: request)
            XCTFail("Expected request failure")
        } catch ModelGreetingProviderError.requestFailedWithMessage(let statusCode, let message) {
            XCTAssertEqual(statusCode, 401)
            XCTAssertEqual(message, "Incorrect API key provided")
        }
    }

    func testResponseCleanerRemovesClosedThinkBlockAndKeepsFinalMessage() {
        let raw = """
        <think>The user asks for a greeting. I should not reveal this.</think>
        看到这条 AI 工具更新，感觉和你最近关注的方向挺贴近，顺手发你看看。
        """

        let cleaned = ModelGreetingResponseCleaner.clean(raw)

        XCTAssertEqual(cleaned, "看到这条 AI 工具更新，感觉和你最近关注的方向挺贴近，顺手发你看看。")
    }

    func testResponseCleanerRejectsUnclosedThinkBlock() {
        let raw = """
        <think>The user asks: "你是 QuickGreet 的问候语生成器。" Then there are principles.
        """

        XCTAssertNil(ModelGreetingResponseCleaner.clean(raw))
    }

    func testResponseCleanerRejectsEnglishReasoning() {
        let raw = "Then there are principles: natural short message, like sharing a message. Use language zh-Hans."

        XCTAssertNil(ModelGreetingResponseCleaner.clean(raw))
    }
}

private extension URLRequest {
    var bodyData: Data? {
        if let httpBody {
            return httpBody
        }

        guard let httpBodyStream else {
            return nil
        }

        httpBodyStream.open()
        defer { httpBodyStream.close() }

        var data = Data()
        let bufferSize = 1024
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }

        while httpBodyStream.hasBytesAvailable {
            let bytesRead = httpBodyStream.read(buffer, maxLength: bufferSize)
            guard bytesRead > 0 else { break }
            data.append(buffer, count: bytesRead)
        }

        return data
    }
}

private final class MockURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.handler else {
            XCTFail("Missing URL request handler")
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
