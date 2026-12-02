import SwiftUI
import UIKit
import ImageIO

/// 远程图片的缩略图加载：先查内存缓存，再下载并按目标像素降采样，
/// 避免列表里用 AsyncImage 把原图整张解码进内存。
@MainActor
final class RemoteImageCache {
    static let shared = RemoteImageCache()
    private let cache = NSCache<NSURL, UIImage>()

    private init() {
        cache.countLimit = 200
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func insert(_ image: UIImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL)
    }
}

enum ImageLoading {
    @MainActor
    static func thumbnail(url: URL, maxPixel: Int) async -> UIImage? {
        if let hit = RemoteImageCache.shared.image(for: url) {
            return hit
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            guard status < 400 else { return nil }
            guard !Task.isCancelled else { return nil }

            let image = await Task.detached(priority: .userInitiated) {
                downsample(data, maxPixel: maxPixel)
            }.value

            guard let image, !Task.isCancelled else { return nil }
            RemoteImageCache.shared.insert(image, for: url)
            return image
        } catch {
            return nil
        }
    }

    nonisolated private static func downsample(_ data: Data, maxPixel: Int) -> UIImage? {
        guard maxPixel > 0,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}