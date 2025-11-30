import SwiftUI

struct WordbookView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @State private var searchText = ""

    private var filteredEntries: [VocabularyEntry] {
        guard !searchText.isEmpty else { return viewModel.wordbookEntries }
        return viewModel.wordbookEntries.filter { entry in
            let keyword = searchText.lowercased()
            return entry.surface.lowercased().contains(keyword)
                || entry.kana.lowercased().contains(keyword)
                || entry.translation.lowercased().contains(keyword)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if filteredEntries.isEmpty {
                    ContentUnavailableView(
                        searchText.isEmpty ? "尚无词条" : "无匹配词条",
                        systemImage: "book.closed",
                        description: Text(searchText.isEmpty ? "在阅读页中点击收藏即可把词条放入单词本。" : "请尝试其它关键字。")
                    )
                } else {
                    ForEach(filteredEntries) { entry in
                        NavigationLink {
                            WordDetailView(entry: entry)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(entry.surface)
                                    .font(.headline)
                                Text(entry.kana)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                if let romaji = entry.romaji, !romaji.isEmpty {
                                    Text(romaji)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text(entry.translation.isEmpty ? "暂无释义" : entry.translation)
                                    .font(.body)
                            }
                        }
                    }
                    .onDelete { indexSet in
                        let globalOffsets = IndexSet(indexSet.compactMap { localIndex in
                            guard let globalIndex = viewModel.wordbookEntries.firstIndex(where: { $0.id == filteredEntries[localIndex].id }) else {
                                return nil
                            }
                            return globalIndex
                        })
                        viewModel.removeWord(at: globalOffsets)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("单词本")
            .searchable(text: $searchText, prompt: "搜索词条")
        }
    }
}

private struct WordDetailView: View {
    let entry: VocabularyEntry

    var body: some View {
        List {
            Section("基本信息") {
                LabeledContent("词条", value: entry.surface)
                LabeledContent("假名", value: entry.kana)
                if let romaji = entry.romaji {
                    LabeledContent("罗马音", value: romaji)
                }
                LabeledContent("释义", value: entry.translation.isEmpty ? "暂无释义" : entry.translation)
            }

            if let notes = entry.notes, !notes.isEmpty {
                Section("备注") {
                    Text(notes)
                }
            }

            if !entry.examples.isEmpty {
                Section("例句") {
                    ForEach(entry.examples) { example in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(example.original)
                                Spacer()
                                SpeakButton(text: example.original)
                            }
                            
                            if let reading = example.reading {
                                Text(reading)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            if let translation = example.translation {
                                Text(translation)
                                    .font(.footnote)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle(entry.surface)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SpeakButton: View {
    let text: String
    @EnvironmentObject private var viewModel: AppViewModel

    var body: some View {
        Button {
            viewModel.speakText(text)
        } label: {
            Image(systemName: "speaker.wave.2.circle.fill")
                .font(.title3)
                .foregroundStyle(.blue)
        }
        .buttonStyle(.plain)
    }
}


