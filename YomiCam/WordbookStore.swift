import Foundation
import Combine

@MainActor
final class WordbookStore: ObservableObject {
    @Published private(set) var entries: [VocabularyEntry] = []
    private let fileURL: URL

    init(fileName: String = "wordbook.json") {
        let supportURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        fileURL = supportURL.appendingPathComponent(fileName)
        entries = loadEntries()
    }

    func add(_ entry: VocabularyEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else {
            entries.insert(entry, at: 0)
        }
        persist()
    }

    func remove(_ entry: VocabularyEntry) {
        entries.removeAll { $0.id == entry.id }
        persist()
    }

    func remove(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) where entries.indices.contains(index) {
            entries.remove(at: index)
        }
        persist()
    }

    func replaceAll(with newEntries: [VocabularyEntry]) {
        entries = newEntries
        persist()
    }

    private func loadEntries() -> [VocabularyEntry] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([VocabularyEntry].self, from: data)) ?? []
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(entries)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Failed to persist wordbook: \(error)")
        }
    }
}

