import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("识别后自动朗读", isOn: $viewModel.autoPlayEnabled)
                    VStack(alignment: .leading) {
                        Text("语速 \(String(format: "%.2f", viewModel.speechRate))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { Double(viewModel.speechRate) },
                                set: { viewModel.speechRate = Float($0) }
                            ),
                            in: 0.35...0.65
                        )
                    }
                    VStack(alignment: .leading) {
                        Text("音高 \(String(format: "%.2f", viewModel.speechPitch))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { Double(viewModel.speechPitch) },
                                set: { viewModel.speechPitch = Float($0) }
                            ),
                            in: 0.8...1.3
                        )
                    }
                    Button("试听示例") {
                        viewModel.speakSampleSentence()
                    }
                } header: {
                    Text("朗读设置")
                }

                Section {
                    LabeledContent("版本号", value: appVersion)
                    Text("YomiCam 旨在帮助学习者快速读懂街头、书籍或广告中的日文内容。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("关于")
                }
            }
            .navigationTitle("设置")
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

