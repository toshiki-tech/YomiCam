import SwiftUI
import UIKit

struct HistoryView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @State private var showClearConfirmation = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.readingHistory.isEmpty {
                    ContentUnavailableView(
                        "暂无历史记录",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("完成拍照识别后，结果会自动保存到历史，方便回顾和复习。")
                    )
                } else {
                    List {
                        ForEach(viewModel.readingHistory) { session in
                            Button {
                                viewModel.openHistorySession(session)
                            } label: {
                                HistoryRow(session: session)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete(perform: viewModel.deleteHistory)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("历史")
            .toolbar {
                if !viewModel.readingHistory.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("清空") {
                            showClearConfirmation = true
                        }
                    }
                }
            }
        }
        .alert("确认清空历史？", isPresented: $showClearConfirmation) {
            Button("清空", role: .destructive) {
                viewModel.clearHistory()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("清空后将无法恢复。")
        }
    }
}

private struct HistoryRow: View {
    let session: ReadingSession

    var body: some View {
        HStack(spacing: 12) {
            if let data = session.imagePreviewData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.primary.opacity(0.1))
                    }
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
                    .frame(width: 72, height: 72)
                    .overlay {
                        Image(systemName: "text.viewfinder")
                            .foregroundStyle(.secondary)
                    }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(session.createdAt, format: .dateTime.year().month().day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(session.lines.first?.fragments.map(\.surface).joined() ?? session.rawText)
                    .font(.body)
                    .lineLimit(2)
                if let translation = session.lines.first?.translation, !translation.isEmpty {
                    Text(translation)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 6)
    }
}

