import Foundation
import SwiftUI

enum AppTab: Hashable {
    case camera
    case reader
    case history
    case wordbook
    case settings
}

enum TextLayoutMode: String, CaseIterable, Identifiable {
    case auto
    case horizontal
    case vertical

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "自动"
        case .horizontal: return "横排"
        case .vertical: return "竖排"
        }
    }

    var description: String {
        switch self {
        case .auto:
            return "自动判断排版，适合大多数情况。"
        case .horizontal:
            return "文字从左到右排列时选择，可提高横排识别率。"
        case .vertical:
            return "文字从上到下排列时选择，可提高竖排识别率。"
        }
    }
}

struct RecognizedTextLine: Identifiable, Hashable {
    let id = UUID()
    var text: String
    var boundingBox: CGRect
}

struct ReadingFragment: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var surface: String
    var furigana: String?
    var romaji: String?
    var translation: String?

    enum CodingKeys: String, CodingKey {
        case surface, furigana, romaji, translation
    }
    
    init(id: UUID = UUID(), surface: String, furigana: String? = nil, romaji: String? = nil, translation: String? = nil) {
        self.id = id
        self.surface = surface
        self.furigana = furigana
        self.romaji = romaji
        self.translation = translation
    }
}

struct ExampleSentence: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var original: String
    var reading: String?
    var translation: String?
    
    enum CodingKeys: String, CodingKey {
        case original, reading, translation
    }

    init(id: UUID = UUID(), original: String, reading: String? = nil, translation: String? = nil) {
        self.id = id
        self.original = original
        self.reading = reading
        self.translation = translation
    }
}

struct ReadingLine: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var fragments: [ReadingFragment]
    var translation: String?
    
    enum CodingKeys: String, CodingKey {
        case fragments, translation
    }

    init(id: UUID = UUID(), fragments: [ReadingFragment], translation: String? = nil) {
        self.id = id
        self.fragments = fragments
        self.translation = translation
    }
}

struct VocabularyEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var surface: String
    var kana: String
    var romaji: String?
    var translation: String
    var notes: String?
    var examples: [ExampleSentence]
    var createdAt: Date = .now
    
    enum CodingKeys: String, CodingKey {
        case surface, kana, romaji, translation, notes, examples
    }

    init(
        id: UUID = UUID(),
        surface: String,
        kana: String,
        romaji: String? = nil,
        translation: String,
        notes: String? = nil,
        examples: [ExampleSentence] = [],
        createdAt: Date = .now
    ) {
        self.id = id
        self.surface = surface
        self.kana = kana
        self.romaji = romaji
        self.translation = translation
        self.notes = notes
        self.examples = examples
        self.createdAt = createdAt
    }
}

struct ReadingSession: Identifiable, Codable, Hashable {
    let id: UUID
    var createdAt: Date
    var rawText: String
    var languageCode: String
    var lines: [ReadingLine]
    var vocabSuggestions: [VocabularyEntry]
    var imagePreviewData: Data?

    var isEnriched: Bool {
        lines.contains { line in
            line.translation?.isEmpty == false ||
            line.fragments.contains { $0.furigana?.isEmpty == false }
        }
    }

    init(
        id: UUID = UUID(),
        createdAt: Date = .now,
        rawText: String,
        languageCode: String = Locale.current.identifier,
        lines: [ReadingLine],
        vocabSuggestions: [VocabularyEntry] = [],
        imagePreviewData: Data? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.rawText = rawText
        self.languageCode = languageCode
        self.lines = lines
        self.vocabSuggestions = vocabSuggestions
        self.imagePreviewData = imagePreviewData
    }
}

struct AIEnrichmentResult: Codable {
    var lines: [ReadingLine]
    var vocabulary: [VocabularyEntry]
}

