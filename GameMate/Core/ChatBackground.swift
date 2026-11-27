import SwiftUI
import UIKit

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

/// 聊天页背景：颜色 / 渐变 / 相册图
struct ChatBackgroundView: View {
    let theme: ChatTheme

    var body: some View {
        if let colors = theme.colors {
            LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        } else {
            AppBackground()
        }
    }
}

/// 用户选的聊天背景图只存一张，放 Application Support 下
enum ChatBackgroundStore {
    private static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("chat_background.jpg")
    }

    static func image() -> UIImage? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return UIImage(data: data)
    }

    static var hasImage: Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    @discardableResult
    static func save(_ image: UIImage) -> Bool {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return false }
        do {
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    static func remove() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}