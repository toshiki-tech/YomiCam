import Foundation
import Combine

@MainActor
final class ReadingHistoryStore: ObservableObject {
    @Published private(set) var sessions: [ReadingSession] = []
    private let fileURL: URL

    init(fileName: String = "reading_history.json") {
        let supportURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        fileURL = supportURL.appendingPathComponent(fileName)
        sessions = loadSessions()
    }

    func add(_ session: ReadingSession) {
        sessions.removeAll { $0.id == session.id }
        sessions.insert(session, at: 0)
        persist()
    }

    func replace(_ session: ReadingSession) {
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[index] = session
        } else {
            sessions.insert(session, at: 0)
        }
        persist()
    }

    func remove(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) where sessions.indices.contains(index) {
            sessions.remove(at: index)
        }
        persist()
    }

    func clear() {
        sessions.removeAll()
        persist()
    }

    private func loadSessions() -> [ReadingSession] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ReadingSession].self, from: data)) ?? []
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(sessions)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Failed to persist history: \(error)")
        }
    }
}

