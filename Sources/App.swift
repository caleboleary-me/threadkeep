import SwiftUI

#if !SCREENSHOTS
@main struct ThreadkeepApp: App {
    @StateObject private var model=ExportModel()
    var body: some Scene {
        Window("Threadkeep",id:"main") { ExportRoot(model:model) }
            .defaultSize(width:720,height:400)
            .windowResizability(.contentMinSize)
            .commands {
                CommandGroup(replacing:.newItem){Button("New Export",action:model.newExport).keyboardShortcut("n").disabled(model.screen == .exporting || !model.access)}
                CommandGroup(replacing:.appSettings){Button("Settings…",action:model.openSettings).keyboardShortcut(",").disabled(model.screen == .exporting)}
                CommandGroup(after:.appInfo){Button("Show Onboarding"){model.screen = .welcome}.disabled(model.screen == .exporting)}
            }
    }
}
#endif
