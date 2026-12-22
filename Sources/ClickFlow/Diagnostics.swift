import AppKit
import ClickFlowCore
import SwiftUI

/// Command line checks used by the build pipeline.
@MainActor
enum Diagnostics {
    static func selfTest() -> Int32 {
        var failures = 0
        for motion in [Int64(1), 2] {
            for phase in [Int64(1), 2, 4] {
                if DockSwipe.makeEvent(phase: phase, motion: motion, progress: 0.5, velocity: phase == 4 ? 4 : 0) == nil {
                    print("FAIL dock swipe motion \(motion) phase \(phase)")
                    failures += 1
                }
            }
        }
        print("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        print(failures == 0 ? "selftest OK" : "selftest FAILED")
        return failures == 0 ? 0 : 1
    }

    static func snapshot(into directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = SettingsStore(persist: false)
        store.trusted = true
        for section in Pane.allCases {
            let view = NSHostingView(rootView: RootView(store: store, section: section)
                .background(Color(nsColor: .windowBackgroundColor)))
            view.frame = NSRect(x: 0, y: 0, width: 820, height: 760)
            let window = NSWindow(contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = view
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
            guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: image)
            try? image.representation(using: .png, properties: [:])?
                .write(to: directory.appendingPathComponent("\(section.rawValue).png"))
            window.orderOut(nil)
        }
    }
}
