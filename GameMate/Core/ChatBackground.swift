import SwiftUI
import UIKit
import Observation

enum ChatTheme: String, CaseIterable, Identifiable {
    case system
    case mist
    case sage
    case sand
    case ink

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "默认"
        case .mist: return "雾蓝"
        case .sage: return "豆绿"
        case .sand: return "暖沙"
        case .ink: return "夜墨"
        }
    }

    /// 默认那档交给 AppBackground，其余是两色渐变
    var colors: [Color]? {
        switch self {
        case .system:
            return nil
        case .mist:
            return [Color(red: 0.86, green: 0.91, blue: 0.97), Color(red: 0.96, green: 0.97, blue: 0.99)]
        case .sage:
            return [Color(red: 0.86, green: 0.93, blue: 0.88), Color(red: 0.95, green: 0.97, blue: 0.94)]
        case .sand:
            return [Color(red: 0.95, green: 0.90, blue: 0.82), Color(red: 0.99, green: 0.96, blue: 0.91)]
        case .ink:
            return [Color(red: 0.09, green: 0.10, blue: 0.13), Color(red: 0.16, green: 0.18, blue: 0.22)]
        }
    }
}

/// 用户自己选的聊天背景图。做成可观察对象，选完立刻在助手页生效，
/// 不用等页面重建。
@MainActor
@Observable
final class ChatBackground {
    static let shared = ChatBackground()

    private(set) var image: UIImage?

    private init() {
        image = Self.loadFromDisk()
    }

    func save(_ newImage: UIImage) {
        guard let data = newImage.jpegData(compressionQuality: 0.85) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
        image = newImage
    }

    func remove() {
        try? FileManager.default.removeItem(at: Self.fileURL)
        image = nil
    }

    private static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("chat_background.jpg")
    }

    private static func loadFromDisk() -> UIImage? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return UIImage(data: data)
    }
}

/// 聊天页背景：优先用户选的图片，其次是主题渐变
struct ChatBackgroundView: View {
    @Environment(SettingsStore.self) private var settings

    var body: some View {
        if let image = ChatBackground.shared.image {
            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                Color.black.opacity(0.12)
                    .ignoresSafeArea()
            }
        } else if let colors = settings.chatTheme.colors {
            LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        } else {
            AppBackground()
        }
    }
}

/// 一排可选的主题色块，设置页和聊天页的背景面板共用
struct ChatThemeSwatches: View {
    @Environment(SettingsStore.self) private var settings

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.m) {
                ForEach(ChatTheme.allCases) { theme in
                    Button {
                        settings.chatTheme = theme
                        settings.save()
                        ChatBackground.shared.remove()
                    } label: {
                        VStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: theme.colors ?? [Theme.cardHigh, Theme.card],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: 54, height: 54)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(
                                            settings.chatTheme == theme && ChatBackground.shared.image == nil
                                                ? Theme.accent
                                                : Theme.stroke,
                                            lineWidth: settings.chatTheme == theme ? 2 : 1
                                        )
                                )
                            Text(theme.title)
                                .font(.caption2)
                                .foregroundStyle(
                                    settings.chatTheme == theme ? Theme.accent : Theme.secondaryText
                                )
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
    }
}