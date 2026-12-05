import SwiftUI

struct SettingsSectionLabel: View {
    let title: String
    let icon: String
    let summary: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(width: 22)

            Text(title)

            Spacer(minLength: Space.s)

            Text(summary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

struct SettingsFieldRow: View {
    let label: String
    @Binding var text: String
    let secure: Bool
    let placeholder: String

    var body: some View {
        HStack(spacing: Space.s) {
            Text(label)
            Spacer(minLength: Space.s)
            Group {
                if secure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .multilineTextAlignment(.trailing)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
        }
    }
}
