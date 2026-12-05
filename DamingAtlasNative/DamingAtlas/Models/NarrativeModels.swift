import Foundation

struct NarrativeData: Codable {
    let meta: NarrativeMeta
    let totals: NarrativeTotals
    let episodes: [NarrativeEpisode]
}

struct NarrativeMeta: Codable {
    let schemaVersion: String
    let generatedAt: String
}

struct NarrativeTotals: Codable {
    let episodes: Int
    let scenes: Int
    let beats: Int
    let events: Int
    let cast: Int
    let places: Int
    let sourceRefs: Int
    let years: NarrativeYearRange
    let scenesPerEpisode: NarrativeRange
    let beatsPerEvent: NarrativeAverageRange
}

struct NarrativeYearRange: Codable {
    let start: Int
    let end: Int
}

struct NarrativeRange: Codable {
    let min: Int
    let max: Int
    let average: Double
}

struct NarrativeAverageRange: Codable {
    let min: Int
    let max: Int
    let average: Double
}

struct NarrativeEpisode: Codable, Identifiable, Hashable {
    let id: String
    let no: Int
    let volume: String
    let title: String
    let years: String
    let yearStart: Int
    let yearEnd: Int
    let primaryThread: String
    let intro: String
    let hook: String
    let eventIds: [String]
    let stats: NarrativeEpisodeStats
    let castIds: [String]
    let placeIds: [String]
    let uncertaintyCount: Int
    let threadIntensity: [String: ThreadIntensity]
    let dominantThread: String
    let actionScore: Int
    let scenes: [NarrativeScene]

    var act: Int {
        switch no {
        case 1...6: 1
        case 7...8: 2
        case 9: 3
        case 10...15: 4
        default: 5
        }
    }
}

struct NarrativeEpisodeStats: Codable, Hashable {
    let events: Int
    let scenes: Int
    let beats: Int
    let cast: Int
    let places: Int
    let uncertainty: Int
}

struct ThreadIntensity: Codable, Hashable {
    let id: String
    let score: Int
    let raw: Double?
    let eventTags: Int?
    let keywordHits: Int?
    let chapterBaseline: Bool?
}

struct NarrativeScene: Codable, Identifiable, Hashable {
    let id: String
    let no: Int
    let title: String
    let titleSource: String
    let eventIds: [String]
    let eventCount: Int
    let beatCount: Int
    let time: NarrativeTime
    let castIds: [String]
    let castCount: Int
    let placeIds: [String]
    let placeCount: Int
    let uncertaintyCount: Int
    let threadIntensity: [String: ThreadIntensity]
    let dominantThread: String
    let actionScore: Int
    let events: [NarrativeEvent]
}

struct NarrativeTime: Codable, Hashable {
    let startYear: Int
    let endYear: Int
    let startDate: String
    let endDate: String
    let startSortValue: Int
    let endSortValue: Int
    let display: String
}

struct NarrativeEvent: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let year: Int
    let date: String
    let era: String
    let cat: String
    let place: String
    let threads: [String]
    let cost: String
    let hook: String
    let time: HistoricalTime
    let peopleIds: [String]
    let placeRefs: [PlaceRef]
    let uncertaintyFlags: [String]
    let sourceRefs: [SourceRef]
    let textLength: Int
    let textSha256: String
    let beats: [NarrativeBeat]
}

struct NarrativeBeat: Codable, Identifiable, Hashable {
    let id: String
    let eventId: String
    let eventIndex: Int
    let beatIndex: Int
    let beatCount: Int
    let text: String
    let charStart: Int
    let charEnd: Int
    let charLength: Int
    let cutAfter: String?
}
