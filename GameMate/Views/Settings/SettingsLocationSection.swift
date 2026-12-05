import SwiftUI
import UIKit
import UserNotifications

struct SettingsNotificationSection: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(TodoStore.self) private var todos
    @Environment(DiaryStore.self) private var diary
    @Environment(\.scenePhase) private var scenePhase

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var scheduled = ScheduledTaskStore.shared

    var body: some View {
        Section {
            HStack {
                Text("通知权限")
                Spacer()
                Text(notificationStatusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if notificationStatus == .notDetermined {
                Button("开启通知", action: requestNotifications)
            } else if notificationStatus == .denied {
                Button("去系统设置开启通知", action: openSystemSettings)
            }
        } header: {
            Text("通知")
        } footer: {
            Text("早晚简报和定时任务到点会发通知；任务结果在打开 App 后生成。")
                .font(.caption2)
        }
        .task { await refreshNotificationStatus() }
        .onChange(of: scenePhase) { _, phase in
            // 从系统设置返回时刷新通知权限状态
            if phase == .active {
                Task { await refreshNotificationStatus() }
            }
        }
    }

    private var notificationStatusText: String {
        switch notificationStatus {
        case .authorized: return "已允许"
        case .provisional: return "静默允许"
        case .denied: return "已拒绝"
        case .notDetermined: return "未设置"
        default: return "受限"
        }
    }

    private func requestNotifications() {
        Task {
            _ = await DailyBriefs.requestAuthorizationIfNeeded()
            // 刚拿到权限时，把已开启的简报和已有定时任务立刻排上
            await DailyBriefs.sync(todos: todos, diary: diary, settings: settings)
            await scheduled.resyncNotifications()
            await refreshNotificationStatus()
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func refreshNotificationStatus() async {
        let status = await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
        notificationStatus = status
    }
}

struct SettingsLocationSection: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var location = LocationProvider()
    @State private var showPlace = false
    @State private var query = ""
    @State private var results: [GeocodeSuggestion] = []
    @State private var searching = false
    @State private var searchError: String?

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $showPlace) {
                Picker("定位方式", selection: locationModeBinding) {
                    Text("实时定位").tag(true)
                    Text("搜索定位").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if settings.useCurrentLocation {
                    currentLocationContent
                } else {
                    manualLocationContent
                }
            } label: {
                SettingsSectionLabel(
                    title: "位置",
                    icon: "location",
                    summary: placeSummary
                )
            }
        }
        .task {
            requestLocationIfEnabled()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                requestLocationIfEnabled()
            }
        }
    }

    private func requestLocationIfEnabled() {
        guard settings.useCurrentLocation else { return }
        location.request()
    }

    @ViewBuilder
    private var currentLocationContent: some View {
        HStack {
            Text("定位权限")
            Spacer()
            Text(locationStatusText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        HStack {
            Text("当前位置")
            Spacer()
            Text(location.location == nil ? "获取中…" : "已获取")
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        if let error = location.errorMessage {
            Text(error)
                .font(.caption)
                .foregroundStyle(Theme.warning)
        }

        if location.authorizationStatus == .denied
            || location.authorizationStatus == .restricted {
            Button("去系统设置开启定位", action: openSystemSettings)
        } else if location.authorizationStatus == .notDetermined {
            Button("请求定位授权") {
                location.request()
            }
        }

        Text("使用设备实时定位；未授权时会退回搜索定位里选择的城市。")
            .font(.caption2)
            .foregroundStyle(Theme.tertiaryText)
    }

    @ViewBuilder
    private var manualLocationContent: some View {
        HStack(spacing: Space.s) {
            TextField("搜索城市，如 上海 / Tokyo", text: $query)
                .autocorrectionDisabled()
                .onSubmit { Task { await searchCity() } }
            Button("搜索") { Task { await searchCity() } }
        }

        if searching {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("搜索中…").font(.caption).foregroundStyle(.secondary)
            }
        }

        if let searchError {
            Text(searchError)
                .font(.caption)
                .foregroundStyle(Theme.warning)
        }

        ForEach(results) { hit in
            Button {
                settings.place = hit.place
                results = []
                query = ""
                hideKeyboard()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(hit.place.name)
                        if !hit.subtitle.isEmpty {
                            Text(hit.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if hit.place == settings.place {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Theme.accentAlt)
                    }
                }
            }
        }

        HStack {
            Text("当前城市")
            Spacer()
            Text(settings.place.isSet ? settings.place.name : "未选择")
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        Text("搜索城市后，天气和附近地点都会使用这个位置。")
            .font(.caption2)
            .foregroundStyle(Theme.tertiaryText)
    }

    private var locationModeBinding: Binding<Bool> {
        Binding(
            get: { settings.useCurrentLocation },
            set: { realtime in
                settings.useCurrentLocation = realtime
                if realtime { location.request() }
            }
        )
    }

    private var placeSummary: String {
        guard settings.useCurrentLocation else {
            return settings.place.isSet ? settings.place.name : "搜索定位"
        }
        switch location.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            return location.location == nil ? "实时定位（获取中）" : "实时定位"
        case .denied, .restricted:
            return "实时定位（未授权）"
        case .notDetermined:
            return "实时定位（待授权）"
        @unknown default:
            return "实时定位"
        }
    }

    private var locationStatusText: String {
        switch location.authorizationStatus {
        case .notDetermined: return "未请求"
        case .authorizedWhenInUse: return "使用 App 期间"
        case .authorizedAlways: return "始终"
        case .denied: return "已拒绝"
        case .restricted: return "受限制"
        @unknown default: return "未知"
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func searchCity() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        hideKeyboard()
        searching = true
        searchError = nil
        do {
            let hits = try await WeatherService.geocode(query: text)
            results = hits
            if hits.isEmpty {
                searchError = "没有找到「\(text)」，换个写法再试"
            }
        } catch {
            results = []
            searchError = FriendlyError.text(error)
        }
        searching = false
    }
}
