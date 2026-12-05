import SwiftUI

struct PresentationHost<Content: View>: View {
    let navigation: AppNavigationModel
    private let content: Content

    init(
        navigation: AppNavigationModel,
        @ViewBuilder content: () -> Content
    ) {
        self.navigation = navigation
        self.content = content()
    }

    var body: some View {
        content
            .sheet(item: sheetRoute) { route in
                sheetContent(route)
            }
            .fullScreenCover(item: fullScreenRoute) { route in
                if case .call = route {
                    VoiceCallView()
                        .interactiveDismissDisabled()
                }
            }
    }

    private var sheetRoute: Binding<AppRoute?> {
        Binding(
            get: {
                guard let route = navigation.route, route.isSheet else { return nil }
                return route
            },
            set: { value in
                if value == nil {
                    navigation.dismissCurrentRoute()
                }
            }
        )
    }

    private var fullScreenRoute: Binding<AppRoute?> {
        Binding(
            get: {
                guard let route = navigation.route, route.isFullScreen else { return nil }
                return route
            },
            set: { value in
                if value == nil {
                    navigation.dismissCurrentRoute()
                }
            }
        )
    }

    @ViewBuilder
    private func sheetContent(_ route: AppRoute) -> some View {
        switch route {
        case .stock(let code):
            NavigationStack {
                ScrollView {
                    StockView(initialCode: code)
                        .padding(.horizontal, Space.l)
                        .padding(.top, Space.s)
                        .padding(.bottom, Space.xl)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    NotificationCenter.default.post(
                        name: .stockRefreshRequested,
                        object: nil
                    )
                }
                .background(AppBackground())
                .navigationTitle("股票")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            NotificationCenter.default.post(
                                name: .stockRefreshRequested,
                                object: nil
                            )
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .accessibilityLabel("刷新行情")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") {
                            navigation.dismissCurrentRoute()
                        }
                    }
                }
            }
            .presentationDetents([.large])

        case .proactive:
            ProactiveCenterView()

        case .settings:
            SettingsView()

        case .call:
            EmptyView()
        }
    }
}
