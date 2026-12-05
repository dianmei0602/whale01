import SwiftUI

enum MasonryBalancer {
    static func split<Item>(
        _ items: [Item],
        weight: (Item) -> Int
    ) -> (left: [(index: Int, item: Item)], right: [(index: Int, item: Item)]) {
        var left: [(index: Int, item: Item)] = []
        var right: [(index: Int, item: Item)] = []
        var leftWeight = 0
        var rightWeight = 0

        for (index, item) in items.enumerated() {
            let cost = max(1, weight(item))
            if leftWeight <= rightWeight {
                left.append((index, item))
                leftWeight += cost
            } else {
                right.append((index, item))
                rightWeight += cost
            }
        }

        return (left, right)
    }
}

struct MasonryGrid<Item: Identifiable, Content: View>: View {
    let items: [Item]
    var spacing: CGFloat = Space.m
    let weight: (Item) -> Int
    @ViewBuilder let content: (Int, Item) -> Content

    var body: some View {
        let columns = MasonryBalancer.split(items, weight: weight)

        HStack(alignment: .top, spacing: spacing) {
            LazyVStack(spacing: spacing) {
                ForEach(columns.left, id: \.item.id) { entry in
                    content(entry.index, entry.item)
                }
            }
            .frame(maxWidth: .infinity)

            LazyVStack(spacing: spacing) {
                ForEach(columns.right, id: \.item.id) { entry in
                    content(entry.index, entry.item)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}
