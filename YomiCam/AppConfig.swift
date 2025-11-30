import Foundation

enum AppConfig {
    private static let configuration: [String: Any] = {
        guard
            let url = Bundle.main.url(forResource: "Configuration", withExtension: "plist"),
            let data = try? Data(contentsOf: url),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
            let dictionary = plist as? [String: Any]
        else {
            return [:]
        }
        return dictionary
    }()

    static var openAIAPIKey: String? {
        configuration["OpenAIAPIKey"] as? String
    }
}


