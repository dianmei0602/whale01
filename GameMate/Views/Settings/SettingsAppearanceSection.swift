import SwiftUI
import PhotosUI
import UIKit

struct SettingsAppearanceSection: View {
    @Environment(SettingsStore.self) private var settings

    @State private var showAppearance = true
    @State private var chatPhotoItem: PhotosPickerItem?

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $showAppearance) {
                Picker("外观", selection: settings.binding(\.appearance)) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                ChatThemeSwatches()

                PhotosPicker(selection: $chatPhotoItem, matching: .images) {
                    Label(
                        ChatBackground.shared.image == nil ? "用相册图片作聊天背景" : "换一张聊天背景",
                        systemImage: "photo"
                    )
                }

                if ChatBackground.shared.image != nil {
                    Button("移除背景图", role: .destructive) {
                        ChatBackground.shared.remove()
                    }
                }
            } label: {
                SettingsSectionLabel(
                    title: "外观",
                    icon: "paintbrush",
                    summary: settings.appearance.title
                )
            }
        }
        .onChange(of: chatPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    ChatBackground.shared.save(image)
                }
                chatPhotoItem = nil
            }
        }
    }
}
