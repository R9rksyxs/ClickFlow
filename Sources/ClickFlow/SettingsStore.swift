import AppKit
import ClickFlowCore
import ServiceManagement

final class SettingsStore: ObservableObject {
    private static let key = "settings.v1"

    @Published var settings: Settings { didSet { save() } }
    /// Last extra button seen, so people can identify the buttons of their mouse.
    @Published var lastButton: Int?
    @Published var trusted = false
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled

    private let persist: Bool

    init(persist: Bool = true) {
        self.persist = persist
        if persist, let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(Settings.self, from: data) {
            settings = saved
        } else {
            settings = Settings()
        }
    }

    private func save() {
        guard persist, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("ClickFlow: no se pudo cambiar el arranque automático: \(error)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
