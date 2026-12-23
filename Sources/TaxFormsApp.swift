import SwiftUI

@main
struct TaxFormsApp: App {
    @StateObject private var store = FormStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Brand.teal)
        }
    }
}

enum AppTab: Hashable { case forms, saved, about }
enum Route: Hashable { case form(UUID), done(UUID) }

struct RootView: View {
    @EnvironmentObject private var store: FormStore
    @State private var tab: AppTab = Launch.tab
    @State private var formsPath: [Route] = []
    @State private var savedPath: [Route] = []

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack(path: $formsPath) { HomeView(path: $formsPath).navigationDestination(for: Route.self) { screen($0, $formsPath) } }
                .tabItem { Label("Forms", systemImage: "doc.text") }
                .tag(AppTab.forms)
            NavigationStack(path: $savedPath) { SavedView(path: $savedPath).navigationDestination(for: Route.self) { screen($0, $savedPath) } }
                .tabItem { Label("Saved", systemImage: "folder") }
                .tag(AppTab.saved)
            NavigationStack { AboutView() }
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(AppTab.about)
        }
        .onAppear { if formsPath.isEmpty { formsPath = Launch.path(in: store) } }
    }

    @ViewBuilder private func screen(_ route: Route, _ path: Binding<[Route]>) -> some View {
        switch route {
        case .form(let id): if let entry = store.entry(id) { FormView(entry: entry, path: path).id(id) }
        case .done(let id): if store.entry(id) != nil { DoneView(id: id, path: path).id(id) }
        }
    }
}

enum Brand {
    /// The brand teal (#0E7490), used for buttons and the selected tab only; every word stays in the system's own ink.
    static let teal = Color(red: 0x0E / 255, green: 0x74 / 255, blue: 0x90 / 255)
    static let site = URL(string: "https://llcformation.cc")!

    /// An address on llcformation.cc, marked as opened from this app.
    static func page(_ path: String, from place: String) -> URL {
        guard var parts = URLComponents(string: "https://llcformation.cc" + path) else { return site }
        parts.queryItems = (parts.queryItems ?? []) + [
            URLQueryItem(name: "utm_source", value: "ios_forms_app"),
            URLQueryItem(name: "utm_medium", value: "app"),
            URLQueryItem(name: "utm_campaign", value: place),
        ]
        return parts.url ?? site
    }
}
