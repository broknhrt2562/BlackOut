import SwiftUI

struct HighlightCommands: Commands {
    var body: some Commands {
        CommandMenu("Reading") {
            Button("Highlight Selection") {
                NotificationCenter.default.post(name: .highlightSelection, object: nil)
            }
            .keyboardShortcut("k", modifiers: .command)
        }
    }
}
