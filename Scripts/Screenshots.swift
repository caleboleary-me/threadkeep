import SwiftUI
import AppKit

@main struct Screenshots {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let model = ExportModel(preview: true)
        model.access = true
        model.contactAccess = true
        let first = Date(timeIntervalSince1970: 1704067200)
        let last = Date(timeIntervalSince1970: 1767225600)
        model.people = [
            Conversation(id: "1", name: "Alex Example", addresses: ["alex@example.invalid"], chatIDs: [1], count: 12480, first: first, last: last, knownContact: true),
            Conversation(id: "2", name: "Jordan Sample", addresses: ["jordan@example.invalid"], chatIDs: [2], count: 2417, first: first, last: last, knownContact: true),
            Conversation(id: "3", name: "Taylor Demo", addresses: ["taylor@example.invalid"], chatIDs: [3], count: 582, first: first, last: last, knownContact: true)
        ]
        model.selection = "1"
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        for (name, screen, scheme) in [("welcome", ExportModel.Screen.welcome, ColorScheme.light), ("conversations", .contacts, .light), ("export-options", .options, .light), ("dark-mode", .options, .dark)] {
            model.screen = screen
            let root = ExportRoot(model: model).frame(width: 720, height: 400).environment(\.colorScheme, scheme)
            let view = NSHostingView(rootView: root)
            let rect = NSRect(x: 0, y: 0, width: 720, height: 400)
            let window = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            window.contentView = view
            view.frame = rect
            view.layoutSubtreeIfNeeded()
            window.display()
            RunLoop.main.run(until: Date().addingTimeInterval(2))
            view.layoutSubtreeIfNeeded()
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
                throw ExportFailure("Screenshot render failed")
            }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            guard let png = bitmap.representation(using: .png, properties: [:]) else {
                throw ExportFailure("Screenshot encoding failed")
            }
            try png.write(to: folder.appendingPathComponent(name + ".png"))
        }
    }
}
