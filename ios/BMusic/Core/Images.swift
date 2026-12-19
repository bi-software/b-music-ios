import SwiftUI
import UIKit

enum Covers {
    static func url(_ raw: String, size: Int) -> URL? {
        guard !raw.isEmpty else {
            return nil
        }
        var text = raw
        if text.hasPrefix("http://") {
            text = "https://" + text.dropFirst("http://".count)
        }
        guard text.hasPrefix("https://") else {
            return nil
        }
        if size > 0 && !text.contains("?") {
            text += "?param=\(size)y\(size)"
        }
        return URL(string: text)
    }
}

@MainActor
final class ImageLoader {
    static let shared = ImageLoader()

    private let memory = NSCache<NSURL, UIImage>()
    private var running: [URL: Task<UIImage?, Never>] = [:]
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 16 << 20, diskCapacity: 256 << 20)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: configuration)
    }()

    private init() {
        memory.totalCostLimit = 96 << 20
    }

    func cached(_ url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    func load(_ url: URL) async -> UIImage? {
        if let image = cached(url) {
            return image
        }
        if let task = running[url] {
            return await task.value
        }
        let session = self.session
        let task = Task.detached(priority: .utility) { () -> UIImage? in
            guard let (data, _) = try? await session.data(from: url), let image = UIImage(data: data) else {
                return nil
            }
            return await image.byPreparingForDisplay() ?? image
        }
        running[url] = task
        let image = await task.value
        running[url] = nil
        if let image {
            let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
            memory.setObject(image, forKey: url as NSURL, cost: cost)
        }
        return image
    }
}

struct CoverImage: View {
    let url: String
    var size: Int = 200
    var corner: CGFloat = 8
    var placeholder: Lucide = .music

    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.12))
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                } else {
                    Icon(placeholder, size: 20)
                        .font(.title3)
                        .foregroundStyle(.tertiary)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .task(id: url) {
                guard let address = Covers.url(url, size: size) else {
                    image = nil
                    return
                }
                if let hit = ImageLoader.shared.cached(address) {
                    image = hit
                    return
                }
                image = nil
                let loaded = await ImageLoader.shared.load(address)
                withAnimation(.easeOut(duration: 0.2)) {
                    image = loaded
                }
            }
            .accessibilityHidden(true)
    }
}
