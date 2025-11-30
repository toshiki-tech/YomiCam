import Foundation

enum OpenAIError: Error, LocalizedError {
    case missingAPIKey
    case decodingFailed
    case invalidResponse
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "缺少 OpenAI API Key，请先在设置中填写。"
        case .decodingFailed:
            return "AI 返回的数据无法解析。"
        case .invalidResponse:
            return "未能从 AI 获取有效内容。"
        case let .serverError(message):
            return "OpenAI 响应错误：\(message)"
        }
    }
}

final class OpenAIService {
    private let apiKeyProvider: () -> String?
    private let session: URLSession
    private let model: String

    init(model: String = "gpt-4o-mini", apiKeyProvider: @escaping () -> String?) {
        self.model = model
        self.apiKeyProvider = apiKeyProvider
        self.session = URLSession(configuration: .default)
    }

    func enrich(lines: [RecognizedTextLine], targetLanguage: Locale = .current) async throws -> AIEnrichmentResult {
        guard let apiKey = apiKeyProvider(), !apiKey.isEmpty else {
            throw OpenAIError.missingAPIKey
        }

        let textList = lines
            .map(\.text)
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !textList.isEmpty else { throw OpenAIError.invalidResponse }

        let targetLanguageName = Locale.current.localizedString(forIdentifier: targetLanguage.identifier) ?? "User Language"

        let systemPrompt = """
你是一名日语老师兼语言学家，请严格按照 JSON 模式输出结果，用于在 iOS App 中显示日文汉字的假名、翻译与例句。除 JSON 外不要输出任何额外文本。
"""

        let schemaPrompt = """
Text language: Japanese.
Target translation language: \(targetLanguageName).
Return JSON only, matching the schema:
{
  "lines": [
    {
      "fragments": [
        {
          "surface": "<original word or kanji chunk>",
          "furigana": "<hiragana reading, empty if not needed>",
          "romaji": "<romaji reading>",
          "translation": "<short meaning in \(targetLanguageName)>"
        }
      ],
      "translation": "<full sentence translation in \(targetLanguageName)>"
    }
  ],
  "vocabulary": [
    {
      "surface": "<word>",
      "kana": "<kana reading>",
      "romaji": "<romaji reading>",
      "translation": "<meaning in \(targetLanguageName)>",
      "notes": "<short usage note or empty>",
      "examples": [
        {
          "original": "<example sentence in Japanese>",
          "reading": "<hiragana reading>",
          "translation": "<translation in \(targetLanguageName)>"
        }
      ]
    }
  ]
}
"""

        let enumeratedLines = lines
            .enumerated()
            .map { "\($0.offset + 1). \($0.element.text)" }
            .joined(separator: "\n")

        let userPrompt = """
\(schemaPrompt)
Input Japanese text lines:
\(enumeratedLines)
"""

        let requestBody = ChatRequest(
            model: model,
            messages: [
                .init(role: "system", content: systemPrompt),
                .init(role: "user", content: userPrompt)
            ],
            temperature: 0.2
        )

        let requestData = try JSONEncoder().encode(requestBody)

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = requestData

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw OpenAIError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let message = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw OpenAIError.serverError(message)
        }

        let decoder = JSONDecoder()
        let chatResponse = try decoder.decode(ChatResponse.self, from: data)
        guard let content = chatResponse.choices.first?.message.content else {
            throw OpenAIError.invalidResponse
        }

        let sanitized = content
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let jsonData = sanitized.data(using: .utf8) else {
            throw OpenAIError.invalidResponse
        }

        do {
            return try decoder.decode(AIEnrichmentResult.self, from: jsonData)
        } catch {
            print("JSON Decoding Failed. Raw content:\n\(sanitized)")
            print("Error details: \(error)")
            throw OpenAIError.decodingFailed
        }
    }
}

private struct ChatRequest: Encodable {
    struct Message: Encodable {
        var role: String
        var content: String
    }

    var model: String
    var messages: [Message]
    var temperature: Double
}

private struct ChatResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            var content: String

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                if let stringContent = try? container.decode(String.self, forKey: .content) {
                    content = stringContent
                    return
                }

                if var partsContainer = try? container.nestedUnkeyedContainer(forKey: .content) {
                    var combined = ""
                    while !partsContainer.isAtEnd {
                        guard let part = try? partsContainer.decode(ContentPart.self) else { break }
                        if let text = part.text {
                            combined.append(text)
                        }
                    }
                    content = combined
                } else {
                    content = ""
                }
            }

            enum CodingKeys: String, CodingKey {
                case content
            }

            struct ContentPart: Decodable {
                var type: String
                var text: String?
            }
        }

        var message: Message
    }

    var choices: [Choice]
}

