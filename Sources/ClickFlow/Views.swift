import AppKit
import ClickFlowCore
import SwiftUI
import UniformTypeIdentifiers

enum Pane: String, CaseIterable, Identifiable {
    case buttons, scroll, gestures, apps, general
    var id: String { rawValue }
    var title: String {
        switch self {
        case .buttons: return "Botones"
        case .scroll: return "Desplazamiento"
        case .gestures: return "Gestos"
        case .apps: return "Por aplicación"
        case .general: return "General"
        }
    }
    var icon: String {
        switch self {
        case .buttons: return "computermouse.fill"
        case .scroll: return "arrow.up.and.down"
        case .gestures: return "hand.draw.fill"
        case .apps: return "square.grid.2x2.fill"
        case .general: return "gearshape.fill"
        }
    }
}

struct RootView: View {
    @ObservedObject var store: SettingsStore
    @State var section: Pane = .buttons

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ClickFlow")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .padding(.horizontal, 10)
                    .padding(.bottom, 12)
                ForEach(Pane.allCases) { item in
                    Button { section = item } label: {
                        Label(item.title, systemImage: item.icon)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(section == item ? Color.accentColor.opacity(0.18) : .clear,
                                        in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Toggle("Activado", isOn: $store.settings.enabled)
                    .toggleStyle(.switch)
                    .padding(.horizontal, 10)
            }
            .padding(12)
            .padding(.top, 8)
            .frame(width: 190)
            .background(Color.primary.opacity(0.04))

            Divider()

            VStack(spacing: 0) {
                if !store.trusted { PermissionBanner() }
                ScrollView {
                    Group {
                        switch section {
                        case .buttons: ButtonsView(store: store)
                        case .scroll: ScrollSettingsView(store: store)
                        case .gestures: GesturesView(store: store)
                        case .apps: AppsView(store: store)
                        case .general: GeneralView(store: store)
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(minWidth: 780, minHeight: 600)
    }
}

struct PermissionBanner: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.shield.fill").font(.title2).foregroundStyle(.orange)
            VStack(alignment: .leading) {
                Text("Falta el permiso de Accesibilidad").bold()
                Text("Sin él ClickFlow no puede leer los botones del ratón.").font(.callout)
            }
            Spacer()
            Button("Abrir Ajustes") {
                let url = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
                NSWorkspace.shared.open(URL(string: url)!)
            }
        }
        .padding(14)
        .background(Color.orange.opacity(0.14))
    }
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ActionRow: View {
    let label: String
    @Binding var action: Action

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label).frame(width: 150, alignment: .leading)
                Picker(label, selection: $action.kind) {
                    ForEach(ActionKind.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .frame(width: 250)
            }
            detail.padding(.leading, 158)
        }
    }

    @ViewBuilder private var detail: some View {
        switch action.kind {
        case .shortcut:
            ShortcutRecorder(action: $action)
        case .shellCommand:
            TextField("p. ej. open -a Notes", text: $action.value)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
        case .openURL:
            TextField("apple.com", text: $action.value).textFieldStyle(.roundedBorder)
        case .openApp:
            HStack {
                Button("Elegir app…") {
                    if let url = chooseApplication() { action.value = url.path }
                }
                Text((action.value as NSString).lastPathComponent).foregroundStyle(.secondary)
            }
        default:
            EmptyView()
        }
    }
}

@MainActor
func chooseApplication() -> URL? {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.application]
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    return panel.runModal() == .OK ? panel.url : nil
}

struct ShortcutRecorder: View {
    @Binding var action: Action
    @State private var monitor: Any?

    var body: some View {
        Button(monitor != nil ? "Pulsa las teclas… (Esc cancela)"
               : action.keyLabel.isEmpty ? "Grabar atajo" : action.keyLabel) {
            monitor == nil ? start() : stop()
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let mods = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if event.keyCode == 53 && mods.isEmpty {
                stop()
                return nil
            }
            var flags = CGEventFlags()
            var label = ""
            if mods.contains(.control) { flags.insert(.maskControl); label += "⌃" }
            if mods.contains(.option) { flags.insert(.maskAlternate); label += "⌥" }
            if mods.contains(.shift) { flags.insert(.maskShift); label += "⇧" }
            if mods.contains(.command) { flags.insert(.maskCommand); label += "⌘" }
            let names: [UInt16: String] = [36: "↩", 48: "⇥", 49: "Espacio", 51: "⌫", 53: "⎋",
                                           123: "←", 124: "→", 125: "↓", 126: "↑"]
            label += names[event.keyCode] ?? (event.charactersIgnoringModifiers ?? "?").uppercased()
            var updated = action
            updated.keyCode = event.keyCode
            updated.modifiers = flags.rawValue
            updated.keyLabel = label
            action = updated
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

struct ButtonCard: View {
    @Binding var slot: ButtonSlot
    var remove: (() -> Void)?

    var body: some View {
        Card(title: slot.title) {
            ActionRow(label: "Clic", action: $slot.config.click)
            ActionRow(label: "Doble clic", action: $slot.config.doubleClick)
            ActionRow(label: "Mantener pulsado", action: $slot.config.hold)
            HStack {
                Text("Mantener + arrastrar").frame(width: 150, alignment: .leading)
                Picker("Arrastrar", selection: $slot.config.drag) {
                    ForEach(DragMode.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .frame(width: 250)
            }
            if slot.config.drag == .trackpad {
                Text("← → cambiar de escritorio · ↑ Mission Control · ↓ ventanas de la app")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if slot.config.drag == .directions {
                ActionRow(label: "   ↑ Arriba", action: $slot.config.dragUp)
                ActionRow(label: "   ↓ Abajo", action: $slot.config.dragDown)
                ActionRow(label: "   ← Izquierda", action: $slot.config.dragLeft)
                ActionRow(label: "   → Derecha", action: $slot.config.dragRight)
            }
            HStack {
                Text("Mantener + rueda").frame(width: 150, alignment: .leading)
                Picker("Rueda", selection: $slot.config.wheel) {
                    ForEach(WheelMode.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .frame(width: 250)
            }
            if let remove {
                Button("Quitar botón", role: .destructive, action: remove).font(.caption)
            }
        }
    }
}

struct ButtonList: View {
    @Binding var buttons: [ButtonSlot]
    var lastButton: Int?

    var body: some View {
        VStack(spacing: 14) {
            ForEach($buttons) { $slot in
                ButtonCard(slot: $slot, remove: slot.number > 4 ? { buttons.removeAll { $0.number == slot.number } } : nil)
            }
            if let number = lastButton, number >= 2, !buttons.contains(where: { $0.number == number }) {
                Button("Añadir \(ButtonSlot.title(for: number))") {
                    buttons.append(ButtonSlot(number: number, config: ButtonConfig()))
                }
            }
        }
    }
}

struct ButtonsView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(store.lastButton.map { "Último botón detectado: \(ButtonSlot.title(for: $0))" }
                  ?? "Pulsa un botón de tu ratón para identificarlo",
                  systemImage: "dot.radiowaves.left.and.right")
                .foregroundStyle(.secondary)
            ButtonList(buttons: $store.settings.buttons, lastButton: store.lastButton)
        }
    }
}

struct ScrollSettingsView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(spacing: 14) {
            Card(title: "Rueda del ratón (el trackpad no cambia)") {
                Toggle("Invertir la dirección solo en el ratón", isOn: $store.settings.scroll.reverse)
                Toggle("Desplazamiento suave", isOn: $store.settings.scroll.smooth)
                HStack {
                    Text("Velocidad")
                    Slider(value: $store.settings.scroll.speed, in: 0.5...3).frame(width: 260)
                    Text(String(format: "%.1f×", store.settings.scroll.speed)).monospacedDigit()
                }
            }
            Card(title: "Teclas + rueda") {
                Toggle("⌥ Option + rueda: avanzar 4 veces más rápido", isOn: $store.settings.scroll.optionBoost)
                Toggle("⌘ Command + rueda: zoom", isOn: $store.settings.scroll.commandZoom)
                Text("⇧ Shift + rueda: desplazamiento horizontal").font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

struct GesturesView: View {
    @ObservedObject var store: SettingsStore

    private func slider(_ label: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, _ format: String) -> some View {
        HStack {
            Text(label).frame(width: 190, alignment: .leading)
            Slider(value: value, in: range).frame(width: 220)
            Text(String(format: format, value.wrappedValue)).monospacedDigit()
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            Card(title: "Gesto de trackpad") {
                Toggle("Animación fluida que sigue al ratón", isOn: $store.settings.gestures.fluid)
                Text("Si una versión de macOS no responde al gesto fluido, desactívalo: se usarán atajos del sistema.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Invertir izquierda / derecha", isOn: $store.settings.gestures.invertHorizontal)
                Toggle("Invertir arriba / abajo", isOn: $store.settings.gestures.invertVertical)
                Toggle("Devolver el puntero a su sitio al soltar", isOn: $store.settings.gestures.keepPointer)
                slider("Sensibilidad", $store.settings.gestures.sensitivity, 0.4...2.5, "%.1f×")
            }
            Card(title: "Tiempos") {
                slider("Mantener pulsado", $store.settings.gestures.holdDelay, 0.2...1, "%.2f s")
                slider("Intervalo de doble clic", $store.settings.gestures.doubleClickInterval, 0.15...0.6, "%.2f s")
                slider("Movimiento para arrastrar", $store.settings.gestures.dragThreshold, 3...30, "%.0f px")
            }
        }
    }
}

struct AppsView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Cambia los botones en una app concreta, o desactiva ClickFlow en juegos y programas 3D.")
                .foregroundStyle(.secondary)
            ForEach($store.settings.profiles) { $profile in
                Card(title: profile.name) {
                    Toggle("Desactivar ClickFlow en esta app", isOn: $profile.disabled)
                    if !profile.disabled {
                        DisclosureGroup("Botones en \(profile.name)") {
                            ButtonList(buttons: $profile.buttons, lastButton: store.lastButton)
                        }
                    }
                    Button("Eliminar perfil", role: .destructive) {
                        let id = profile.bundleID
                        store.settings.profiles.removeAll { $0.bundleID == id }
                    }
                }
            }
            Button("Añadir aplicación…") {
                guard let url = chooseApplication(), let id = Bundle(url: url)?.bundleIdentifier,
                      !store.settings.profiles.contains(where: { $0.bundleID == id }) else { return }
                store.settings.profiles.append(AppProfile(
                    bundleID: id, name: url.deletingPathExtension().lastPathComponent,
                    disabled: false, buttons: store.settings.buttons))
            }
        }
    }
}

struct GeneralView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(spacing: 14) {
            Card(title: "Sistema") {
                Toggle("Abrir ClickFlow al iniciar sesión", isOn: Binding(
                    get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) }))
                Button("Ajustes de ratón de macOS (velocidad y aceleración)") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Mouse-Settings.extension")!)
                }
                Button("Restaurar ajustes de ClickFlow") { store.settings = Settings() }
            }
            Card(title: "Acerca de") {
                Text("ClickFlow \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                Text("No recopila datos ni se conecta a internet. Los comandos de Terminal se ejecutan con tu usuario.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}
