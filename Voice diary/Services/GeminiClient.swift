//
//  GeminiClient.swift
//  Voice diary
//
//  Core responsibility: Minimal Google Gemini REST client. Currently exposes
//  only the validation call; summarize/embed will be added in later passes.

import Foundation

enum GeminiValidationResult: Equatable {
    case valid
    case invalid(reason: String)
}

struct GeminiClient {
    let apiKey: String

    private static let baseURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/")!

    /// Validates the API key by hitting Gemini's `models` listing endpoint.
    /// Free, fast, doesn't consume tokens, and confirms both key validity and network reachability.
    func validateKey() async -> GeminiValidationResult {
        var components = URLComponents(
            url: Self.baseURL.appendingPathComponent("models"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "key", value: apiKey)]

        guard let url = components.url else {
            return .invalid(reason: "Couldn't construct request URL.")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .invalid(reason: "Unexpected response from Google.")
            }

            switch http.statusCode {
            case 200:
                return .valid
            case 400:
                return .invalid(reason: parseErrorMessage(data) ?? "Request rejected — check that the key was pasted correctly.")
            case 401, 403:
                return .invalid(reason: parseErrorMessage(data) ?? "Google rejected this key. It may be invalid, expired, or restricted.")
            case 429:
                return .invalid(reason: "Rate limit hit — try again in a moment.")
            case 500...599:
                return .invalid(reason: "Google's servers returned an error. Try again later.")
            default:
                return .invalid(reason: parseErrorMessage(data) ?? "Unexpected status code \(http.statusCode).")
            }
        } catch let error as URLError where error.code == .notConnectedToInternet {
            return .invalid(reason: "No internet connection.")
        } catch {
            return .invalid(reason: error.localizedDescription)
        }
    }

    private func parseErrorMessage(_ data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = json["error"] as? [String: Any],
              let message = error["message"] as? String
        else { return nil }
        return message
    }

    // MARK: - Non-streaming summarize (preferred for short summaries)

    /// Calls Gemini 2.5 Flash with a single (non-streaming) request and returns the full text.
    /// Reliable: no SSE parsing, no risk of dropped trailing chunks.
    func summarize(transcripts: [String], period: String, grain: SummaryGrain) async throws -> String {
        var components = URLComponents(
            url: Self.baseURL.appendingPathComponent("models/gemini-2.5-flash:generateContent"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "key", value: apiKey)]
        guard let url = components.url else {
            throw GeminiError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60

        let body: [String: Any] = [
            "contents": [[
                "parts": [["text": Self.buildPrompt(transcripts: transcripts, period: period, grain: grain)]]
            ]],
            "generationConfig": [
                "temperature": 0.4,
                "maxOutputTokens": grain.maxOutputTokens ?? 600,
            ],
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let message = parseErrorMessage(data) ?? "HTTP \(http.statusCode)"
            throw GeminiError.requestFailed(status: http.statusCode, message: message)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]]
        else {
            throw GeminiError.requestFailed(status: 0, message: "Couldn't parse Gemini response.")
        }

        let text = parts
            .compactMap { $0["text"] as? String }
            .joined()
        return text
    }

    // MARK: - Streaming summarize (kept for future use; non-streaming is preferred today)

    /// Streams a first-person summary of the supplied transcripts via Gemini 2.5 Flash.
    /// Yields incremental text chunks as they arrive (SSE).
    func streamSummary(transcripts: [String], period: String, grain: SummaryGrain) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var components = URLComponents(
                        url: Self.baseURL.appendingPathComponent("models/gemini-2.5-flash:streamGenerateContent"),
                        resolvingAgainstBaseURL: false
                    )!
                    components.queryItems = [
                        URLQueryItem(name: "key", value: apiKey),
                        URLQueryItem(name: "alt", value: "sse"),
                    ]
                    guard let url = components.url else {
                        throw GeminiError.badURL
                    }

                    var request = URLRequest(url: url)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.timeoutInterval = 60

                    let body: [String: Any] = [
                        "contents": [[
                            "parts": [["text": Self.buildPrompt(transcripts: transcripts, period: period, grain: grain)]]
                        ]],
                        "generationConfig": [
                            "temperature": 0.4,
                            "maxOutputTokens": grain.maxOutputTokens ?? 500,
                        ],
                    ]
                    request.httpBody = try JSONSerialization.data(withJSONObject: body)

                    let (bytes, response) = try await URLSession.shared.bytes(for: request)

                    if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                        // Drain a little to get an error message.
                        var collected = Data()
                        for try await byte in bytes.prefix(2048) {
                            collected.append(byte)
                        }
                        let message = parseErrorMessage(collected) ?? "HTTP \(http.statusCode)"
                        throw GeminiError.requestFailed(status: http.statusCode, message: message)
                    }

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let jsonString = String(line.dropFirst("data: ".count))
                        guard jsonString != "[DONE]",
                              let data = jsonString.data(using: .utf8),
                              let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              let candidates = parsed["candidates"] as? [[String: Any]],
                              let content = candidates.first?["content"] as? [String: Any],
                              let parts = content["parts"] as? [[String: Any]],
                              let text = parts.first?["text"] as? String,
                              !text.isEmpty
                        else { continue }
                        continuation.yield(text)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func buildPrompt(transcripts: [String], period: String, grain: SummaryGrain) -> String {
        let lengthGuidance: String
        switch grain {
        case .day: lengthGuidance = "2-3 sentences"
        case .week: lengthGuidance = "3-5 sentences"
        case .month: lengthGuidance = "5-7 sentences"
        case .raw: lengthGuidance = "2 sentences"
        }

        let numbered = transcripts.enumerated()
            .map { "\($0.offset + 1). \($0.element)" }
            .joined(separator: "\n")

        return """
        You're recapping voice notes someone recorded. Write a first-person summary they could read back.

        Rules:
        - Use "I" — never "the user", "they", or "the speaker".
        - Cover every main topic from the notes. Don't drop subjects to be brief.
        - Be specific (mention the real subjects, not "various things").
        - Don't infer events, emotions, or context that isn't explicitly in the notes.
        - \(lengthGuidance) of plain prose. No bullet points, no headings, no preamble like "Summary:".
        - Always finish with a full stop. Never end mid-clause.

        Period: \(period)

        Voice notes:
        \(numbered)

        Recap:
        """
    }
}

enum GeminiError: LocalizedError {
    case badURL
    case requestFailed(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "Couldn't construct the request URL."
        case .requestFailed(let status, let message):
            return "Gemini request failed (\(status)): \(message)"
        }
    }
}
