import SwiftUI
import UIKit

struct CameraCaptureView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @State private var isShowingCamera = false
    @State private var isShowingLibrary = false
    @State private var isShowingLayoutSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                capturePreview
                    .frame(maxWidth: .infinity)
                    .frame(height: 320)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                Text("拍照或导入相册图片，自动识别并注音")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                VStack(spacing: 12) {
                    Menu {
                        Picker("选择排版模式", selection: $viewModel.textLayoutMode) {
                            ForEach(TextLayoutMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                    } label: {
                        HStack {
                            Image(systemName: "textformat")
                            Text("排版模式：\(viewModel.textLayoutMode.title)")
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption)
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .foregroundStyle(.primary)

                    HStack(spacing: 16) {
                        Button {
                            isShowingCamera = true
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "camera.fill")
                                    .font(.title2)
                                Text("拍照")
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                        
                        Button {
                            isShowingLibrary = true
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "photo.on.rectangle")
                                    .font(.title2)
                                Text("相册")
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if viewModel.readingSession != nil {
                    Button {
                        viewModel.selectedTab = .reader
                    } label: {
                        Label("查看最近识别结果", systemImage: "text.book.closed")
                    }
                    .padding(.top, 12)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("読み相机")
        }
        .sheet(isPresented: $isShowingCamera) {
            ImagePicker(sourceType: .camera) { image in
                viewModel.handlePickedImage(image)
            }
        }
        .sheet(isPresented: $isShowingLibrary) {
            ImagePicker(sourceType: .photoLibrary) { image in
                viewModel.handlePickedImage(image)
            }
        }
        .overlay {
            if viewModel.isProcessingCapture {
                processingOverlay(text: "正在识别文字…")
            }
        }
    }


    @ViewBuilder
    private var capturePreview: some View {
        if let image = viewModel.lastCapturedImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .clipped()
        } else {
            VStack(spacing: 12) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
                Text("尚未拍摄照片")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func processingOverlay(text: String) -> some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                Text(text)
                    .font(.body)
                    .foregroundStyle(.white)
            }
            .padding()
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

private struct LayoutModeSheet: View {
    @Environment(\.dismiss) private var dismiss
    let selectedMode: TextLayoutMode
    let onSelect: (TextLayoutMode) -> Void
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            List(TextLayoutMode.allCases) { mode in
                Button {
                    onSelect(mode)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(mode.title)
                                .font(.body)
                            Text(mode.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        if mode == selectedMode {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.blue)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("排版模式")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        onClose()
                        dismiss()
                    }
                }
            }
        }
    }
}

