import Foundation

public enum ActionKind: String, Codable, CaseIterable, Identifiable {
    case passthrough, none
    case back, forward, middleClick
    case missionControl, appExpose, showDesktop, previousSpace, nextSpace
    case copy, paste, cut, undo, redo
    case newTab, closeTab, reopenTab, previousTab, nextTab
    case playPause, previousTrack, nextTrack, volumeUp, volumeDown, mute
    case spotlight, screenshotArea, lockScreen
    case shortcut, shellCommand, openApp, openURL

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .passthrough: return "Comportamiento original"
        case .none: return "No hacer nada"
        case .back: return "Atrás"
        case .forward: return "Adelante"
        case .middleClick: return "Clic central"
        case .missionControl: return "Mission Control"
        case .appExpose: return "Ventanas de la app (Exposé)"
        case .showDesktop: return "Mostrar escritorio"
        case .previousSpace: return "Escritorio anterior"
        case .nextSpace: return "Escritorio siguiente"
        case .copy: return "Copiar"
        case .paste: return "Pegar"
        case .cut: return "Cortar"
        case .undo: return "Deshacer"
        case .redo: return "Rehacer"
        case .newTab: return "Nueva pestaña"
        case .closeTab: return "Cerrar pestaña"
        case .reopenTab: return "Reabrir pestaña cerrada"
        case .previousTab: return "Pestaña anterior"
        case .nextTab: return "Pestaña siguiente"
        case .playPause: return "Reproducir / Pausa"
        case .previousTrack: return "Canción anterior"
        case .nextTrack: return "Canción siguiente"
        case .volumeUp: return "Subir volumen"
        case .volumeDown: return "Bajar volumen"
        case .mute: return "Silenciar"
        case .spotlight: return "Spotlight"
        case .screenshotArea: return "Captura de una zona"
        case .lockScreen: return "Bloquear pantalla"
        case .shortcut: return "Atajo de teclado…"
        case .shellCommand: return "Comando de Terminal…"
        case .openApp: return "Abrir aplicación…"
        case .openURL: return "Abrir web…"
        }
    }
}

public struct Action: Codable, Equatable {
    public var kind: ActionKind
    /// Command, application path or URL, depending on `kind`.
    public var value: String
    public var keyCode: UInt16
    public var modifiers: UInt64
    public var keyLabel: String

    public init(_ kind: ActionKind, value: String = "", keyCode: UInt16 = 0,
                modifiers: UInt64 = 0, keyLabel: String = "") {
        self.kind = kind
        self.value = value
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }
}

public enum DragMode: String, Codable, CaseIterable, Identifiable {
    case none, trackpad, directions, scroll
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .none: return "Nada"
        case .trackpad: return "Gesto de trackpad (3 dedos)"
        case .directions: return "Una acción por dirección"
        case .scroll: return "Desplazar la página (mano)"
        }
    }
}

public enum WheelMode: String, Codable, CaseIterable, Identifiable {
    case normal, volume, horizontal, zoom, tabs, spaces
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .normal: return "Desplazamiento normal"
        case .volume: return "Volumen"
        case .horizontal: return "Desplazamiento horizontal"
        case .zoom: return "Zoom"
        case .tabs: return "Cambiar de pestaña"
        case .spaces: return "Cambiar de escritorio"
        }
    }
}

public struct ButtonConfig: Codable, Equatable {
    public var click: Action
    public var doubleClick: Action
    public var hold: Action
    public var drag: DragMode
    public var dragUp: Action
    public var dragDown: Action
    public var dragLeft: Action
    public var dragRight: Action
    public var wheel: WheelMode

    public init(click: Action = Action(.passthrough),
                doubleClick: Action = Action(.none),
                hold: Action = Action(.none),
                drag: DragMode = .none,
                dragUp: Action = Action(.missionControl),
                dragDown: Action = Action(.showDesktop),
                dragLeft: Action = Action(.nextSpace),
                dragRight: Action = Action(.previousSpace),
                wheel: WheelMode = .normal) {
        self.click = click
        self.doubleClick = doubleClick
        self.hold = hold
        self.drag = drag
        self.dragUp = dragUp
        self.dragDown = dragDown
        self.dragLeft = dragLeft
        self.dragRight = dragRight
        self.wheel = wheel
    }

    /// True when ClickFlow does not need to touch this button at all.
    public var isUntouched: Bool {
        click.kind == .passthrough && doubleClick.kind == .none && hold.kind == .none
            && drag == .none && wheel == .normal
    }
}

/// Buttons as numbered by macOS: 2 middle, 3 back (side), 4 forward (side).
public struct ButtonSlot: Codable, Equatable, Identifiable {
    public var number: Int
    public var config: ButtonConfig
    public var id: Int { number }

    public init(number: Int, config: ButtonConfig) {
        self.number = number
        self.config = config
    }

    public var title: String { ButtonSlot.title(for: number) }

    public static func title(for number: Int) -> String {
        switch number {
        case 2: return "Botón central (rueda)"
        case 3: return "Lateral trasero"
        case 4: return "Lateral delantero"
        default: return "Botón \(number + 1)"
        }
    }

    public static var defaults: [ButtonSlot] {
        [
            ButtonSlot(number: 3, config: ButtonConfig(click: Action(.back), drag: .trackpad, wheel: .volume)),
            ButtonSlot(number: 4, config: ButtonConfig(click: Action(.forward), drag: .scroll, wheel: .zoom)),
            ButtonSlot(number: 2, config: ButtonConfig()),
        ]
    }
}

public struct AppProfile: Codable, Equatable, Identifiable {
    public var bundleID: String
    public var name: String
    /// When true ClickFlow stays completely out of the way in this app.
    public var disabled: Bool
    public var buttons: [ButtonSlot]
    public var id: String { bundleID }

    public init(bundleID: String, name: String, disabled: Bool, buttons: [ButtonSlot]) {
        self.bundleID = bundleID
        self.name = name
        self.disabled = disabled
        self.buttons = buttons
    }
}

public struct ScrollSettings: Codable, Equatable {
    public var reverse = false
    public var smooth = true
    public var speed = 1.0
    public var optionBoost = true
    public var commandZoom = false
    public init() {}
}

public struct GestureSettings: Codable, Equatable {
    public var fluid = true
    public var sensitivity = 1.0
    public var invertHorizontal = false
    public var invertVertical = false
    public var holdDelay = 0.35
    public var doubleClickInterval = 0.28
    public var dragThreshold = 8.0
    public var keepPointer = true
    public init() {}
}

public struct Settings: Codable, Equatable {
    public var enabled = true
    public var buttons = ButtonSlot.defaults
    public var profiles: [AppProfile] = []
    public var scroll = ScrollSettings()
    public var gestures = GestureSettings()
    public init() {}

    /// Configuration to apply for a button in the given app, or nil to leave the event alone.
    public func config(forButton number: Int, bundleID: String?) -> ButtonConfig? {
        guard enabled else { return nil }
        var slots = buttons
        if let id = bundleID, let profile = profiles.first(where: { $0.bundleID == id }) {
            if profile.disabled { return nil }
            slots = profile.buttons
        }
        guard let slot = slots.first(where: { $0.number == number }), !slot.config.isUntouched else { return nil }
        return slot.config
    }

    public func isDisabled(in bundleID: String?) -> Bool {
        if !enabled { return true }
        return profiles.contains { $0.bundleID == bundleID && $0.disabled }
    }
}
