import AppKit
import Carbon.HIToolbox

/// Marker written into every event ClickFlow posts, so the tap ignores its own output.
let clickFlowMarker: Int64 = 0x434C4B464C

enum Keyboard {
    /// Key code that produces `character` in the active layout (Spanish, US…).
    static func keyCode(for character: String, fallback: UInt16) -> UInt16 {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return fallback }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return data.withUnsafeBytes { raw -> UInt16 in
            guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return fallback }
            for code in UInt16(0)..<128 {
                var deadKeys: UInt32 = 0
                var length = 0
                var chars = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), 0,
                                            UInt32(LMGetKbdType()),
                                            OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                            &deadKeys, chars.count, &length, &chars)
                if status == noErr, length > 0,
                   String(utf16CodeUnits: chars, count: length).lowercased() == character {
                    return code
                }
            }
            return fallback
        }
    }

    static func press(_ code: UInt16, flags: CGEventFlags = []) {
        var allFlags = flags
        // Arrow keys carry these flags on real keyboards; system shortcuts require them.
        if (123...126).contains(code) { allFlags.insert([.maskSecondaryFn, .maskNumericPad]) }
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)
            event?.flags = allFlags
            event?.setIntegerValueField(.eventSourceUserData, value: clickFlowMarker)
            event?.post(tap: .cghidEventTap)
        }
    }

    static func press(_ character: String, _ fallback: UInt16, _ flags: CGEventFlags) {
        press(keyCode(for: character, fallback: fallback), flags: flags)
    }

    /// Media keys (volume, playback) travel as system-defined events.
    static func media(_ key: Int) {
        for down in [true, false] {
            let state = down ? 0xA : 0xB
            let event = NSEvent.otherEvent(with: .systemDefined, location: .zero,
                                           modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                                           timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                                           data1: (key << 16) | (state << 8), data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
