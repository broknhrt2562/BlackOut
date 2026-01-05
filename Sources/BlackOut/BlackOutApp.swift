import SwiftUI

@main
struct BlackOutApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    // Navigation State
    enum AppState {
        case bookshelf
        case reading(URL)
    }
    
    @State private var appState: AppState = .bookshelf
    
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                switch appState {
                case .bookshelf:
                    BookshelfView(onOpen: { url in
                        openPDF(url)
                    })
                    .navigationTitle("Library")
                case .reading(let url):
                    PDFContainerView(url: url, onClose: {
                        appState = .bookshelf
                    })
                    .navigationTitle(url.lastPathComponent)
                }
            }
            .frame(minWidth: 900, minHeight: 600)
            .onOpenURL { url in
                openPDF(url)
            }
            .onReceive(NotificationCenter.default.publisher(for: .openPDFRequested)) { notification in
                if let url = notification.object as? URL {
                    openPDF(url)
                }
            }
        }
        .commands {
            SidebarCommands()
            HighlightCommands()
        }
    }
    
    private func openPDF(_ url: URL) {
        if url.startAccessingSecurityScopedResource() {
             // Keep accessibility
        }
        withAnimation {
            appState = .reading(url)
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        print("AppDelegate: Application Did Finish Launching")
        // Ensure the app activates and brings window to front
        NSApp.activate(ignoringOtherApps: true)
        print("AppDelegate: Activated App")
    }
    
    func application(_ application: NSApplication, open urls: [URL]) {
        if let url = urls.first {
            NotificationCenter.default.post(name: .openPDFRequested, object: url)
        }
    }
}

extension Notification.Name {
    static let openPDFRequested = Notification.Name("openPDFRequested")
    static let highlightSelection = Notification.Name("highlightSelection")
}
