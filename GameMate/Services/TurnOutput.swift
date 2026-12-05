import Foundation

/// 一次助手回合产生的卡片、地点和来源；不同回合之间互不共享。
@MainActor
final class TurnOutput {
    private(set) var cards: [ChatCard] = []
    private(set) var places: [ChatPlace] = []
    private(set) var sources: [ChatSource] = []

    private let cardLimit: Int

    init(cardLimit: Int = 3) {
        self.cardLimit = max(0, cardLimit)
    }

    func addCard(_ card: ChatCard) {
        guard cards.count < cardLimit else { return }
        cards.append(card)
    }

    func addPlace(_ place: ChatPlace) {
        guard !places.contains(where: { $0.id == place.id }) else { return }
        places.append(place)
    }

    func addSource(title: String, url: URL) {
        guard !sources.contains(where: { $0.url == url }) else { return }
        sources.append(ChatSource(
            title: title.isEmpty ? (url.host ?? url.absoluteString) : title,
            url: url
        ))
    }
}
