import XCTest
@testable import GameMate

@MainActor
final class DiaryStoreTests: XCTestCase {
    private func makeStore() -> (store: DiaryStore, fileURL: URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("diary-store-test-\(UUID().uuidString)", isDirectory: true)
        let fileURL = root.appendingPathComponent("diary.json")
        addTeardownBlock {
            try? FileManager.default.removeItem(at: root)
        }
        return (DiaryStore(fileURL: fileURL), fileURL)
    }

    func testImageOnlyEntryIsSaved() {
        let (store, fileURL) = makeStore()
        var entry = DiaryEntry()
        entry.images = ["photo.jpg"]

        store.add(entry)

        let reloaded = DiaryStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.entries.count, 1)
        XCTAssertEqual(reloaded.entries.first?.images, ["photo.jpg"])
        XCTAssertEqual(reloaded.entries.first?.text, "")
    }

    func testImageOnlyEntryCanBeUpdated() {
        let (store, _) = makeStore()
        var entry = DiaryEntry()
        entry.images = ["before.jpg"]
        store.add(entry)

        entry.images = ["after.jpg"]
        store.update(entry)

        XCTAssertEqual(store.entries.first?.images, ["after.jpg"])
    }

    func testUpdateWithNoContentDoesNotDeleteEntry() {
        let (store, _) = makeStore()
        var entry = DiaryEntry()
        entry.text = "今天去散步了"
        store.add(entry)

        entry.text = "   \n"
        entry.images = []
        store.update(entry)

        XCTAssertEqual(store.entries.count, 1)
        XCTAssertEqual(store.entries.first?.text, "今天去散步了")
    }

    func testEntryWithNoTextOrImagesIsNotSaved() {
        let (store, _) = makeStore()

        store.add(DiaryEntry(text: "   ", images: []))

        XCTAssertTrue(store.entries.isEmpty)
    }
}
