import Foundation
import Observation
import SwiftUI

struct Place: Codable, Hashable, Identifiable {
    var name: String
    var latitude: Double
    var longitude: Double

    var id: String { "\(name)|\(latitude)|\(longitude)" }

    static let shanghai = Place(name: "上海", latitude: 31.2304, longitude: 121.4737)
}

struct RegionOption: Identifiable, Hashable {
    let code: String
    let name: String

    var id: String { code }

    static let appStore: [RegionOption] = [
        RegionOption(code: "cn", name: "中国区"),
        RegionOption(code: "hk", name: "香港"),
        RegionOption(code: "tw", name: "台湾"),
        RegionOption(code: "us", name: "美国"),
        RegionOption(code: "jp", name: "日本"),
        RegionOption(code: "kr", name: "韩国")
    ]

    static let steam: [RegionOption] = [
        RegionOption(code: "cn", name: "中国"),
        RegionOption(code: "us", name: "美国"),
        RegionOption(code: "jp", name: "日本"),
        RegionOption(code: "hk", name: "香港")
    ]
}

@MainActor
@Observable
final class SettingsStore {
    private enum Keys {
        static let place = "gm.place.v1"
        static let useLocation = "gm.useLocation.v1"
        static let appStoreRegion = "gm.appStoreRegion.v1"
        static let steamRegion = "gm.steamRegion.v1"
        static let aiKeywords = "gm.aiKeywords.v1"
        static let githubSince = "gm.githubSince.v1"
        static let speakReplies = "gm.speakReplies.v1"
        static let appearance = "gm.appearance.v1"
    }

    var place: Place
    var useCurrentLocation: Bool
    var appStoreRegion: String
    var steamRegion: String
    var aiKeywords: String
    var githubSince: String
    var speakReplies: Bool
    var appearance: AppearanceMode

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Keys.place),
           let decoded = try? JSONDecoder().decode(Place.self, from: data) {
            place = decoded
        } else {
            place = .shanghai
        }
        useCurrentLocation = defaults.bool(forKey: Keys.useLocation)
        appStoreRegion = defaults.string(forKey: Keys.appStoreRegion) ?? "cn"
        steamRegion = defaults.string(forKey: Keys.steamRegion) ?? "cn"
        aiKeywords = defaults.string(forKey: Keys.aiKeywords) ?? "LLM"
        githubSince = defaults.string(forKey: Keys.githubSince) ?? "daily"
        speakReplies = defaults.object(forKey: Keys.speakReplies) as? Bool ?? true
        appearance = AppearanceMode(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(try? JSONEncoder().encode(place), forKey: Keys.place)
        defaults.set(useCurrentLocation, forKey: Keys.useLocation)
        defaults.set(appStoreRegion, forKey: Keys.appStoreRegion)
        defaults.set(steamRegion, forKey: Keys.steamRegion)
        defaults.set(aiKeywords, forKey: Keys.aiKeywords)
        defaults.set(githubSince, forKey: Keys.githubSince)
        defaults.set(speakReplies, forKey: Keys.speakReplies)
        defaults.set(appearance.rawValue, forKey: Keys.appearance)
    }

    func binding<T>(_ keyPath: ReferenceWritableKeyPath<SettingsStore, T>) -> Binding<T> {
        Binding(
            get: { self[keyPath: keyPath] },
            set: { newValue in
                self[keyPath: keyPath] = newValue
                self.save()
            }
        )
    }
}