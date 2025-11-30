import Foundation
import SwiftUI
import UIKit

struct ReadingSessionView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @State private var editingContext: EditingFragmentContext?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("阅读结果")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        if viewModel.readingSession != nil {
                            Button {
                                viewModel.requestAIEnrichment()
                            } label: {
                                if viewModel.isCallingAI {
                                    ProgressView()
                                } else {
                                    Label("AI 标注", systemImage: "sparkles")
                                }
                            }
                        }
                    }
                }
        }
        .overlay {
            if viewModel.isProcessingCapture {
                ProgressView("正在识别…")
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .safeAreaInset(edge: .bottom, alignment: .center) {
            if viewModel.readingSession != nil {
                readingActionBar
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
            }
        }
        .sheet(item: $editingContext) { context in
            FragmentEditSheet(fragment: context.fragment) { updated in
                viewModel.updateFragment(lineID: context.lineID, fragment: updated)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let session = viewModel.readingSession {
            List {
                if let data = session.imagePreviewData, let image = UIImage(data: data) {
                    Section("原图预览") {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .padding(.vertical, 4)
                    }
                }

                if !session.isEnriched && !viewModel.isCallingAI {
                    Section {
                        Button {
                            viewModel.requestAIEnrichment()
                        } label: {
                            HStack {
                                Image(systemName: "sparkles")
                                    .font(.title)
                                VStack(alignment: .leading) {
                                    Text("AI 注音与翻译")
                                        .font(.headline)
                                    Text("为汉字标注假名，并提供整句翻译")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("ふりがな与翻译") {
                    ForEach(session.lines) { line in
                        ReadingLineCard(
                            line: line,
                            speakAction: { viewModel.speakLine(line) },
                            addAction: {
                                if let fragment = line.fragments.first {
                                    viewModel.addFragmentToWordbook(fragment)
                                }
                            },
                            editRequest: { fragment in
                                editingContext = EditingFragmentContext(lineID: line.id, fragment: fragment)
                            },
                            aiAction: {
                                viewModel.requestSingleLineEnrichment(lineID: line.id)
                            }
                        )
                        .listRowInsets(.init(top: 8, leading: 0, bottom: 8, trailing: 0))
                    }
                    .onDelete(perform: viewModel.deleteLine)
                }

                if !session.vocabSuggestions.isEmpty {
                    Section("AI 推荐词条") {
                        ForEach(session.vocabSuggestions) { entry in
                            VocabularySuggestionCard(
                                entry: entry,
                                saveAction: { viewModel.addVocabulary(entry) }
                            )
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
        } else {
            VStack(spacing: 16) {
                Image(systemName: "text.viewfinder")
                    .font(.system(size: 60))
                    .foregroundStyle(.secondary)
                Text("暂无阅读内容")
                    .font(.title3)
                Text("请先在相机页拍照或导入图片，完成文字识别后会在这里显示结果。")
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
                Button {
                    viewModel.selectedTab = .camera
                } label: {
                    Label("前往相机", systemImage: "camera")
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private extension ReadingSessionView {
    var readingActionBar: some View {
        HStack(spacing: 16) {
            Button {
                viewModel.speakFullText()
            } label: {
                Label("朗读全部", systemImage: "speaker.wave.2")
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)

            Button {
                viewModel.stopSpeaking()
            } label: {
                Label("停止", systemImage: "stop.fill")
            }
            .buttonStyle(.bordered)
            .tint(.gray)

            Button(role: .destructive) {
                viewModel.clearReadingSession()
            } label: {
                Label("清空", systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ReadingLineCard: View {
    let line: ReadingLine
    let speakAction: () -> Void
    let addAction: () -> Void
    let editRequest: (ReadingFragment) -> Void
    let aiAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                FuriganaLineView(fragments: line.fragments)
                    .padding(.vertical, 4)
            }

            if let translation = line.translation, !translation.isEmpty {
                Text(translation)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Divider()

            HStack(spacing: 24) {
                // 朗读
                Button(action: speakAction) {
                    Image(systemName: "speaker.wave.2")
                }
                .foregroundStyle(.blue)
                
                // 收藏
                Button(action: addAction) {
                    Image(systemName: "bookmark")
                }
                .foregroundStyle(.orange)

                // 编辑 (如果只有一段文字，直接点编辑；如果有多段，弹菜单)
                if line.fragments.count <= 1 {
                    Button {
                        if let first = line.fragments.first {
                            editRequest(first)
                        }
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .foregroundStyle(.gray)
                } else {
                    Menu {
                        ForEach(line.fragments) { fragment in
                            Button(fragment.surface.isEmpty ? "未命名词条" : fragment.surface) {
                                editRequest(fragment)
                            }
                        }
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .foregroundStyle(.gray)
                }
                
                // AI (如果未翻译)
                if line.translation?.isEmpty ?? true {
                    Button(action: aiAction) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(.purple)
                    }
                }

                Spacer()
            }
            .font(.system(size: 20))
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
        )
    }

}

private struct FuriganaLineView: View {
    let fragments: [ReadingFragment]

    var body: some View {
        Group {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(fragments) { fragment in
                    VStack(spacing: 2) {
                        if let furigana = fragment.furigana, !furigana.isEmpty {
                            Text(furigana)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Text(fragment.surface)
                            .font(.title3)
                    }
                }
            }
        }
    }

}

private struct VocabularySuggestionCard: View {
    let entry: VocabularyEntry
    let saveAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.surface)
                        .font(.title3)
                    Text(entry.kana)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    saveAction()
                } label: {
                    Label("加入", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.borderedProminent)
            }

            Text(entry.translation)
                .font(.body)

            if let notes = entry.notes, !notes.isEmpty {
                Text(notes)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let example = entry.examples.first {
                VStack(alignment: .leading, spacing: 4) {
                    Text("例句")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(example.original)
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
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.tertiarySystemBackground)))
    }
}

private struct EditingFragmentContext: Identifiable {
    let lineID: UUID
    let fragment: ReadingFragment
    var id: UUID { fragment.id }
}

private struct FragmentEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var surface: String
    @State private var furigana: String
    @State private var romaji: String
    @State private var translation: String

    let fragmentID: UUID
    let onSave: (ReadingFragment) -> Void

    init(fragment: ReadingFragment, onSave: @escaping (ReadingFragment) -> Void) {
        _surface = State(initialValue: fragment.surface)
        _furigana = State(initialValue: fragment.furigana ?? "")
        _romaji = State(initialValue: fragment.romaji ?? "")
        _translation = State(initialValue: fragment.translation ?? "")
        self.fragmentID = fragment.id
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("原文") {
                    TextField("词条", text: $surface)
                }
                Section("假名 / 罗马音") {
                    TextField("假名", text: $furigana)
                    TextField("罗马音", text: $romaji)
                }
                Section("释义") {
                    TextField("释义", text: $translation, axis: .vertical)
                        .lineLimit(1...4)
                }
            }
            .navigationTitle("编辑词条")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        let updated = ReadingFragment(
                            id: fragmentID,
                            surface: surface.trimmingCharacters(in: .whitespacesAndNewlines),
                            furigana: furigana.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : furigana,
                            romaji: romaji.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : romaji,
                            translation: translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : translation
                        )
                        onSave(updated)
                        dismiss()
                    }
                    .disabled(surface.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

