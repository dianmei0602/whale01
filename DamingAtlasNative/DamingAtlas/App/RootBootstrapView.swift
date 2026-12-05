import SwiftUI

struct RootBootstrapView: View {
    @State private var repository: ContentRepository?
    @State private var loadError: String?
    @State private var loadAttempt = 0

    var body: some View {
        ZStack {
            DamingTheme.ground.ignoresSafeArea()
            if let repository {
                AppShellView()
                    .environment(repository)
            } else if let loadError {
                LoadFailureView(message: loadError) {
                    self.loadError = nil
                    loadAttempt += 1
                }
            } else {
                LoadingView()
            }
        }
        .task(id: loadAttempt) {
            await load()
        }
    }

    private func load() async {
        do {
            repository = try await ContentRepository.loadBundledAsync()
        } catch {
            loadError = error.localizedDescription
        }
    }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(DamingTheme.accent)
            Text("正在装订二十集")
                .font(.system(.headline, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
        }
    }
}

private struct LoadFailureView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("内容未能载入")
                .font(.system(size: 24, weight: .semibold, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            Text(message)
                .font(.body)
                .foregroundStyle(DamingTheme.secondary)
            Button("重试", action: retry)
                .buttonStyle(.borderedProminent)
                .tint(DamingTheme.accent)
        }
        .padding(24)
    }
}
