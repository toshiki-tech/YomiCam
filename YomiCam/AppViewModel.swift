import SwiftUI
import UIKit
import Combine

@MainActor
final class AppViewModel: ObservableObject {
    @Published var selectedTab: AppTab = .camera
    @Published var isProcessingCapture = false
    @Published var isCallingAI = false
    @Published var readingSession: ReadingSession?
    @Published var recognizedLines: [RecognizedTextLine] = []
    @Published var lastCapturedImage: UIImage?
    @Published private(set) var wordbookEntries: [VocabularyEntry] = []
    @Published private(set) var readingHistory: [ReadingSession] = []
    @Published var textLayoutMode: TextLayoutMode {
        didSet { UserDefaults.standard.set(textLayoutMode.rawValue, forKey: DefaultsKey.layoutMode) }
    }
    @Published var speechRate: Float {
        didSet { persist(value: speechRate, key: DefaultsKey.speechRate) }
    }
    @Published var speechPitch: Float {
        didSet { persist(value: speechPitch, key: DefaultsKey.speechPitch) }
    }
    @Published var autoPlayEnabled: Bool {
        didSet { UserDefaults.standard.set(autoPlayEnabled, forKey: DefaultsKey.autoPlayEnabled) }
    }
    @Published var alertMessage: String?
    @Published var showAlert = false

    private let textRecognizer = TextRecognitionService()
    private let wordbookStore = WordbookStore()
    private let historyStore = ReadingHistoryStore()
    private let speechService = SpeechService()
    private lazy var openAIService = OpenAIService { AppConfig.openAIAPIKey }

    private enum DefaultsKey {
        static let speechRate = "yomicam.speechRate"
        static let speechPitch = "yomicam.speechPitch"
        static let autoPlayEnabled = "yomicam.autoPlay"
        static let layoutMode = "yomicam.layoutMode"
    }

    init() {
        let defaults = UserDefaults.standard
        let storedRate = defaults.object(forKey: DefaultsKey.speechRate) as? Float ?? 0.45
        let storedPitch = defaults.object(forKey: DefaultsKey.speechPitch) as? Float ?? 1.05
        let storedAutoPlay = defaults.object(forKey: DefaultsKey.autoPlayEnabled) as? Bool ?? true
        let storedLayout = defaults.string(forKey: DefaultsKey.layoutMode)
        let defaultLayout = TextLayoutMode(rawValue: storedLayout ?? "") ?? .auto

        speechRate = storedRate
        speechPitch = storedPitch
        autoPlayEnabled = storedAutoPlay
        textLayoutMode = defaultLayout
        refreshWordbook()
        refreshHistory()
    }

    func handlePickedImage(_ image: UIImage) {
        lastCapturedImage = image
        recognizeText(in: image)
    }

    func recognizeText(in image: UIImage) {
        guard let cgImage = image.cgImage else {
            alert(message: "无法读取图片数据。")
            return
        }
        isProcessingCapture = true
        let previewData = image.jpegData(compressionQuality: 0.6)
        let targetImage = cgImage
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        let layoutMode = textLayoutMode
        Task(priority: .userInitiated) {
            defer { isProcessingCapture = false }
            do {
                let result = try await textRecognizer.recognizeText(
                    in: targetImage,
                    orientation: orientation,
                    layoutMode: layoutMode
                )
                let placeholderLines = result.lines.map { line in
                    ReadingLine(
                        fragments: [ReadingFragment(surface: line.text)],
                        translation: nil
                    )
                }
                recognizedLines = result.lines
                let session = ReadingSession(
                    rawText: result.plainText,
                    lines: placeholderLines,
                    imagePreviewData: previewData
                )
                readingSession = session
                historyStore.add(session)
                refreshHistory()
                selectedTab = .reader
            } catch {
                handleError(error)
            }
        }
    }

    func requestAIEnrichment() {
        guard !recognizedLines.isEmpty else {
            alert(message: "请先完成文字识别。")
            return
        }
        let lines = recognizedLines
        let service = openAIService
        let shouldAutoPlay = autoPlayEnabled
        isCallingAI = true
        Task(priority: .userInitiated) {
            defer { isCallingAI = false }
            do {
                let result = try await service.enrich(lines: lines, targetLanguage: .current)
                if var session = readingSession {
                    session.lines = result.lines
                    session.vocabSuggestions = result.vocabulary
                    readingSession = session
                    historyStore.replace(session)
                } else {
                    let newSession = ReadingSession(
                        rawText: lines.map(\.text).joined(separator: "\n"),
                        lines: result.lines,
                        vocabSuggestions: result.vocabulary
                    )
                    readingSession = newSession
                    historyStore.add(newSession)
                }
                refreshHistory()
                if shouldAutoPlay {
                    speakFullText()
                }
            } catch {
                handleError(error)
            }
        }
    }

    func requestSingleLineEnrichment(lineID: UUID) {
        guard var session = readingSession else { return }
        guard let index = session.lines.firstIndex(where: { $0.id == lineID }) else { return }
        
        // 构造一个临时的 RecognizedTextLine，只包含当前行
        let targetLine = session.lines[index]
        let text = targetLine.fragments.map(\.surface).joined()
        let dummyBox = CGRect.zero
        let singleRequestLine = RecognizedTextLine(text: text, boundingBox: dummyBox)
        
        isCallingAI = true
        let service = openAIService
        
        Task(priority: .userInitiated) {
            defer { isCallingAI = false }
            do {
                let result = try await service.enrich(lines: [singleRequestLine], targetLanguage: .current)
                
                // 确保只取回第一个结果并更新
                if let enrichedLine = result.lines.first {
                    // 更新 session 数据
                    // 注意：需要在 MainActor 上下文中重新获取最新的 session，防止数据竞争
                    if var currentSession = readingSession,
                       let idx = currentSession.lines.firstIndex(where: { $0.id == lineID }) {
                        currentSession.lines[idx] = enrichedLine
                        readingSession = currentSession
                        historyStore.replace(currentSession)
                        refreshHistory()
                    }
                }
            } catch {
                handleError(error)
            }
        }
    }

    func speakLine(_ line: ReadingLine) {
        let text = line.fragments.map(\.surface).joined()
        speechService.speak(text, language: "ja-JP", rate: speechRate, pitch: speechPitch)
    }

    func speakFullText() {
        guard let session = readingSession else { return }
        let text = session.lines
            .map { line in line.fragments.map(\.surface).joined() }
            .joined(separator: "。")
        speechService.speak(text, language: "ja-JP", rate: speechRate, pitch: speechPitch)
    }

    func speakText(_ text: String) {
        speechService.speak(text, language: "ja-JP", rate: speechRate, pitch: speechPitch)
    }

    func speakSampleSentence() {
        let sample = "こんにちは。東京の街を一緒に散歩しましょう。"
        speechService.speak(sample, language: "ja-JP", rate: speechRate, pitch: speechPitch)
    }

    func stopSpeaking() {
        speechService.stop()
    }

    func addVocabulary(_ entry: VocabularyEntry) {
        wordbookStore.add(entry)
        refreshWordbook()
        alert(message: "已加入单词本：\(entry.surface)")
    }

    func addFragmentToWordbook(_ fragment: ReadingFragment) {
        guard let entry = buildVocabularyEntry(from: fragment) else { return }
        addVocabulary(entry)
    }

    func removeWord(at offsets: IndexSet) {
        wordbookStore.remove(at: offsets)
        refreshWordbook()
    }

    func refreshWordbook() {
        wordbookEntries = wordbookStore.entries
    }

    func refreshHistory() {
        readingHistory = historyStore.sessions
    }

    func deleteHistory(at offsets: IndexSet) {
        historyStore.remove(at: offsets)
        refreshHistory()
    }

    func clearHistory() {
        historyStore.clear()
        refreshHistory()
    }

    func openHistorySession(_ session: ReadingSession) {
        readingSession = session
        recognizedLines = session.lines.map { line in
            RecognizedTextLine(text: line.fragments.map(\.surface).joined(), boundingBox: .zero)
        }
        selectedTab = .reader
    }

    func updateFragment(lineID: UUID, fragment: ReadingFragment) {
        guard var session = readingSession else { return }
        guard let lineIndex = session.lines.firstIndex(where: { $0.id == lineID }) else { return }
        guard let fragmentIndex = session.lines[lineIndex].fragments.firstIndex(where: { $0.id == fragment.id }) else { return }
        session.lines[lineIndex].fragments[fragmentIndex] = fragment
        readingSession = session

        if recognizedLines.indices.contains(lineIndex) {
            let updatedText = session.lines[lineIndex].fragments.map(\.surface).joined()
            let existingBox = recognizedLines[lineIndex].boundingBox
            recognizedLines[lineIndex] = RecognizedTextLine(text: updatedText, boundingBox: existingBox)
        }

        historyStore.replace(session)
        refreshHistory()
    }

    func deleteLine(id: UUID) {
        guard var session = readingSession else { return }
        guard let lineIndex = session.lines.firstIndex(where: { $0.id == id }) else { return }
        session.lines.remove(at: lineIndex)
        readingSession = session
        
        if recognizedLines.indices.contains(lineIndex) {
            recognizedLines.remove(at: lineIndex)
        }
        
        historyStore.replace(session)
        refreshHistory()
    }

    func deleteLine(at offsets: IndexSet) {
        guard var session = readingSession else { return }
        
        // 降序遍历删除，防止索引越界
        for index in offsets.sorted(by: >) {
            if session.lines.indices.contains(index) {
                session.lines.remove(at: index)
            }
            if recognizedLines.indices.contains(index) {
                recognizedLines.remove(at: index)
            }
        }
        
        readingSession = session
        historyStore.replace(session)
        refreshHistory()
    }

    func clearReadingSession() {
        readingSession = nil
        recognizedLines = []
        lastCapturedImage = nil
    }

    func alert(message: String) {
        alertMessage = message
        showAlert = true
    }

    private func handleError(_ error: Error) {
        if let localized = (error as? LocalizedError)?.errorDescription {
            alert(message: localized)
        } else {
            alert(message: error.localizedDescription)
        }
    }

    private func persist(value: Float, key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }

    private func buildVocabularyEntry(from fragment: ReadingFragment) -> VocabularyEntry? {
        if let suggestion = suggestedEntry(for: fragment) {
            return suggestion
        }

        let trimmedSurface = fragment.surface.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSurface.isEmpty else {
            alert(message: "词条内容为空，无法收藏。请先编辑。")
            return nil
        }

        let translation = fragment.translation?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let translationValue = translation, !translationValue.isEmpty else {
            alert(message: "请先编辑词条并补充释义后再收藏。")
            return nil
        }

        let kanaValue = fragment.furigana?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? trimmedSurface
        let romajiValue = fragment.romaji?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty

        return VocabularyEntry(
            surface: trimmedSurface,
            kana: kanaValue,
            romaji: romajiValue,
            translation: translationValue,
            examples: []
        )
    }

    private func suggestedEntry(for fragment: ReadingFragment) -> VocabularyEntry? {
        guard let suggestions = readingSession?.vocabSuggestions else { return nil }
        let normalizedSurface = fragment.surface.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedKana = fragment.furigana?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedRomaji = fragment.romaji?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard let matched = suggestions.first(where: { entry in
            entry.surface == normalizedSurface
                || (normalizedKana != nil && entry.kana == normalizedKana)
                || (normalizedRomaji != nil && entry.romaji?.lowercased() == normalizedRomaji)
        }) else { return nil }

        return VocabularyEntry(
            surface: matched.surface,
            kana: matched.kana,
            romaji: matched.romaji,
            translation: matched.translation,
            notes: matched.notes,
            examples: matched.examples
        )
    }
}

private extension String {
    var nonEmpty: String? {
        let trimmed = self.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

