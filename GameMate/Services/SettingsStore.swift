import Foundation
import Observation
import SwiftUI

struct Place: Codable, Hashable, Identifiable {
    var name: String
    var latitude: Double
    var longitude: Double

    var id: String { "\(name)|\(latitude)|\(longitude)" }

    static let shanghai = Place(name: "上海", latitude: 31.2304, longitude: 121.4737)
    static let empty = Place(name: "", latitude: 0, longitude: 0)

    var isSet: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !(latitude == 0 && longitude == 0)
    }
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

enum AssistantTone: String, CaseIterable, Identifiable {
    case concise
    case warm
    case chatty

    var id: String { rawValue }

    var title: String {
        switch self {
        case .concise: return "简洁"
        case .warm: return "温和"
        case .chatty: return "话多"
        }
    }

    var instruction: String {
        switch self {
        case .concise: return "回答尽量短，一两句说清，不客套。"
        case .warm: return "语气温和自然，像熟人聊天，有一点关心但不肉麻。"
        case .chatty: return "可以多说两句，偶尔反问一句，别写成说明书。"
        }
    }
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
        static let appearance = "gm.appearance.v1"
        static let morningBrief = "gm.morningBrief.v1"
        static let morningMinutes = "gm.morningMinutes.v1"
        static let eveningBrief = "gm.eveningBrief.v1"
        static let eveningMinutes = "gm.eveningMinutes.v1"
        static let assistantName = "gm.assistantName.v1"
        static let assistantTone = "gm.assistantTone.v1"
        static let chatTheme = "gm.chatTheme.v1"
        static let briefMorningStart = "gm.briefMorningStart.v1"
        static let briefEveningStart = "gm.briefEveningStart.v1"
    }

    private let defaults: UserDefaults

    var place: Place { didSet { save() } }
    var useCurrentLocation: Bool { didSet { save() } }
    var appStoreRegion: String { didSet { save() } }
    var steamRegion: String { didSet { save() } }
    var aiKeywords: String { didSet { save() } }
    var githubSince: String { didSet { save() } }
    var appearance: AppearanceMode { didSet { save() } }
    var morningBrief: Bool { didSet { save() } }
    var morningMinutes: Int { didSet { save() } }
    var eveningBrief: Bool { didSet { save() } }
    var eveningMinutes: Int { didSet { save() } }
    var assistantName: String { didSet { save() } }
    var assistantTone: AssistantTone { didSet { save() } }
    var chatTheme: ChatTheme { didSet { save() } }
    var briefMorningStart: Int { didSet { save() } }
    var briefEveningStart: Int { didSet { save() } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let initialPlace: Place
        if let data = defaults.data(forKey: Keys.place),
           let decoded = try? JSONDecoder().decode(Place.self, from: data) {
            // 老版本默认给的是上海；坐标完全一致说明用户没选过，按未设置处理
            if decoded.latitude == Place.shanghai.latitude,
               decoded.longitude == Place.shanghai.longitude,
               decoded.name == Place.shanghai.name {
                initialPlace = .empty
            } else {
                initialPlace = decoded
            }
        } else {
            initialPlace = .empty
        }
        place = initialPlace
        if defaults.object(forKey: Keys.useLocation) == nil {
            // 首次安装没有手动城市时直接使用实时定位；老用户已有选择则原样保留
            useCurrentLocation = !initialPlace.isSet
        } else {
            useCurrentLocation = defaults.bool(forKey: Keys.useLocation)
        }
        appStoreRegion = defaults.string(forKey: Keys.appStoreRegion) ?? "cn"
        steamRegion = defaults.string(forKey: Keys.steamRegion) ?? "cn"
        aiKeywords = defaults.string(forKey: Keys.aiKeywords) ?? "LLM"
        githubSince = defaults.string(forKey: Keys.githubSince) ?? "daily"
        appearance = AppearanceMode(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
        morningBrief = defaults.object(forKey: Keys.morningBrief) as? Bool ?? true
        morningMinutes = defaults.object(forKey: Keys.morningMinutes) as? Int ?? 8 * 60
        eveningBrief = defaults.object(forKey: Keys.eveningBrief) as? Bool ?? true
        eveningMinutes = defaults.object(forKey: Keys.eveningMinutes) as? Int ?? 21 * 60 + 30
        assistantName = defaults.string(forKey: Keys.assistantName) ?? ""
        assistantTone = AssistantTone(rawValue: defaults.string(forKey: Keys.assistantTone) ?? "") ?? .warm
        chatTheme = ChatTheme(rawValue: defaults.string(forKey: Keys.chatTheme) ?? "") ?? .system
        briefMorningStart = defaults.object(forKey: Keys.briefMorningStart) as? Int ?? 6
        briefEveningStart = defaults.object(forKey: Keys.briefEveningStart) as? Int ?? 20
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(place), forKey: Keys.place)
        defaults.set(useCurrentLocation, forKey: Keys.useLocation)
        defaults.set(appStoreRegion, forKey: Keys.appStoreRegion)
        defaults.set(steamRegion, forKey: Keys.steamRegion)
        defaults.set(aiKeywords, forKey: Keys.aiKeywords)
        defaults.set(githubSince, forKey: Keys.githubSince)
        defaults.set(appearance.rawValue, forKey: Keys.appearance)
        defaults.set(morningBrief, forKey: Keys.morningBrief)
        defaults.set(morningMinutes, forKey: Keys.morningMinutes)
        defaults.set(eveningBrief, forKey: Keys.eveningBrief)
        defaults.set(eveningMinutes, forKey: Keys.eveningMinutes)
        defaults.set(assistantName, forKey: Keys.assistantName)
        defaults.set(assistantTone.rawValue, forKey: Keys.assistantTone)
        defaults.set(chatTheme.rawValue, forKey: Keys.chatTheme)
        defaults.set(briefMorningStart, forKey: Keys.briefMorningStart)
        defaults.set(briefEveningStart, forKey: Keys.briefEveningStart)
    }

    func binding<T>(_ keyPath: ReferenceWritableKeyPath<SettingsStore, T>) -> Binding<T> {
        Binding(
            get: { self[keyPath: keyPath] },
            set: { newValue in
                self[keyPath: keyPath] = newValue
            }
        )
    }
}
