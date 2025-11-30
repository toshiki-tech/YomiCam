//
//  ContentView.swift
//  YomiCam
//
//  Created by 杜标棋 on 2025/11/30.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var viewModel: AppViewModel

    var body: some View {
        TabView(selection: $viewModel.selectedTab) {
            CameraCaptureView()
                .tabItem {
                    Label("相机", systemImage: "camera")
                }
                .tag(AppTab.camera)

            ReadingSessionView()
                .tabItem {
                    Label("阅读", systemImage: "text.book.closed")
                }
                .tag(AppTab.reader)

            HistoryView()
                .tabItem {
                    Label("历史", systemImage: "clock.arrow.circlepath")
                }
                .tag(AppTab.history)

            WordbookView()
                .tabItem {
                    Label("单词本", systemImage: "book")
                }
                .tag(AppTab.wordbook)

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "gearshape")
                }
                .tag(AppTab.settings)
        }
        .alert(
            "提示",
            isPresented: $viewModel.showAlert,
            presenting: viewModel.alertMessage
        ) { _ in
            Button("好的", role: .cancel) { viewModel.showAlert = false }
        } message: { message in
            Text(message)
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AppViewModel())
}
