import SwiftUI
import PDFKit

enum SidebarTab {
    case outline
    case bookmarks
    case highlights
}

struct HighlightItem: Identifiable, Equatable {
    let id = UUID()
    var pageIndex: Int
    var text: String
    var color: NSColor
    var bounds: CGRect
}

struct PDFContainerView: View {
    let url: URL
    var onClose: () -> Void
    
    @State private var document: PDFDocument?
    @State private var originalDocument: PDFDocument? // Keep reference to resolve outlines
    @State private var documentDelegate: DarkPDFDocumentDelegate? // Hold strong ref
    @State private var errorMessage: String?
    @State private var viewState = PDFViewState()
    
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @State private var sidebarTab: SidebarTab = .outline
    
    // Reading Time
    @State private var readingStartTime: Date?
    @State private var accumulatedTime: TimeInterval = 0
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    @State private var bookmarks: [Bookmark] = []
    
    @State private var highlights: [HighlightItem] = []
    @State private var isLoadingHighlights = false
    
    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            PDFSidebarView(
                sidebarTab: $sidebarTab,
                document: document,
                bookmarks: bookmarks,
                highlights: highlights,
                isLoadingHighlights: isLoadingHighlights,
                currentTheme: viewState.theme,
                onSelectOutline: { dest in navigateToDestination(dest) },
                onSelectPage: { pageIndex in viewState.pageIndex = pageIndex },
                onDeleteBookmark: { bookmark in 
                    if let idx = bookmarks.firstIndex(of: bookmark) {
                       bookmarks.remove(at: idx)
                       saveState()
                    }
                },
                onRenameBookmark: { bookmark, newName in
                     if let idx = bookmarks.firstIndex(where: { $0.id == bookmark.id }) {
                         bookmarks[idx].label = newName
                         saveState() // Fix persistence
                     }
                },
                onSelectHighlight: { highlight in
                    viewState.pageIndex = highlight.pageIndex
                },
                onEditHighlight: { highlight, newNote in
                    // Need to find annotation and update contents
                    guard let doc = document, 
                          let page = doc.page(at: highlight.pageIndex) else { return }
                    
                    let annotations = page.annotations
                    if let annotation = annotations.first(where: { 
                        $0.bounds.equalTo(highlight.bounds) && $0.type == "Highlight"
                    }) {
                        annotation.contents = newNote
                        if let popup = annotation.popup {
                            popup.contents = newNote
                        }
                        
                        // Instant UI Update
                        if let idx = highlights.firstIndex(where: { $0.id == highlight.id }) {
                            highlights[idx].text = newNote
                        }
                        
                        saveState() // Save with new text
                    }
                }
            )
            .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
        } detail: {
            VStack(spacing: 0) {
                if let document = document {
                    PDFPreviewView(document: document, 
                                 currentPageIndex: $viewState.pageIndex,
                                 scaleFactor: $viewState.scaleFactor)
                        .id(url)
                        .id(viewState.theme) 
                } else if let errorMessage = errorMessage {
                   Text("Error: \(errorMessage)")
                       .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                   ProgressView("Loading...")
                       .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                // Sidebar Toggle
                // Sidebar Toggle handled by built-in button, but we can custom?
                // Actually NavigationSplitView auto-adds it? Sometimes.
                // Let's keep a button just in case but flip columnVisibility.
                Button(action: {
                     withAnimation {
                         columnVisibility = (columnVisibility == .all) ? .detailOnly : .all
                     }
                }) {
                    Label("Sidebar", systemImage: "sidebar.left")
                }
                .help("Toggle Sidebar")

                // Highlight Button
                Menu {
                    Button("Yellow") { highlightSelection(color: .yellow) }
                    Button("Green") { highlightSelection(color: .green) }
                    Button("Blue") { highlightSelection(color: .cyan) }
                    Button("Pink") { highlightSelection(color: .magenta) }
                    Button("Purple") { highlightSelection(color: .systemPurple) }
                } label: {
                    Label("Highlight", systemImage: "highlighter")
                } primaryAction: {
                     highlightSelection(color: .yellow)
                }
                .help("Highlight Selection (Cmd+H)")

                // Zoom Controls
                Button(action: { viewState.scaleFactor /= 1.2 }) {
                    Label("Zoom Out", systemImage: "minus.magnifyingglass")
                }
                
                Button(action: { viewState.scaleFactor *= 1.2 }) {
                    Label("Zoom In", systemImage: "plus.magnifyingglass")
                }

                // Theme Toggle
                Button(action: {
                    toggleTheme()
                }) {
                    Label("Theme", systemImage: viewState.theme == .pureBlack ? "moon.fill" : (viewState.theme == .darkGray ? "moon.circle" : (viewState.theme == .sepia ? "sun.max" : "sun.min")))
                }
                .keyboardShortcut("d", modifiers: .command)
                .help("Toggle Theme (Cmd+D)")
                
                // Export
                Menu {
                    Button(action: exportPDF) {
                        Label("Export PDF with Dark Mode", systemImage: "doc.text.fill")
                    }
                    Button(action: exportNotes) {
                         Label("Export Notes (Markdown)", systemImage: "note.text")
                    }
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .help("Export Options")

                // Add Bookmark
                Button(action: toggleBookmark) {
                     Label("Bookmark", systemImage: isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                }
                .help("Bookmark Current Page")
            }
            
            ToolbarItem(placement: .navigation) {
                Button(action: {
                    saveState()
                    onClose()
                }) {
                    Label("Library", systemImage: "chevron.left")
                }
                .keyboardShortcut("[", modifiers: .command)
            }
        }
        .navigationTitle(url.lastPathComponent)
        .toolbarBackground(viewState.theme == .pureBlack ? .black : (viewState.theme == .darkGray ? Color(white: 0.15) : .brown.opacity(0.1)), for: .windowToolbar)
        .onAppear {
            loadPDF()
            loadHighlights()
            readingStartTime = Date() // Start Timer
        }
        .onDisappear {
            saveState()
        }
        .onReceive(timer) { _ in
            accumulatedTime += 1
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("HighlightsChanged"))) { _ in
            loadHighlights()
        }
    }
    
    private func loadPDF() {
        if let savedState = PersistenceManager.shared.getViewState(for: url) {
            self.viewState = savedState
            if self.viewState.scaleFactor < 0.1 { self.viewState.scaleFactor = 1.0 }
        }
        
        self.bookmarks = PersistenceManager.shared.getBookmarks(for: url)
        
        // OPTIMIZATION: Load highlights from disk first to show them immediately
        let savedHighlights = PersistenceManager.shared.getHighlights(for: url)
        self.highlights = savedHighlights.map { item in
            HighlightItem(pageIndex: item.pageIndex, text: item.text, color: item.color, bounds: item.bounds)
        }
        
        // Use Delegate to instantiate DarkPDFPage
        let delegate = DarkPDFDocumentDelegate()
        self.documentDelegate = delegate
        
        if let doc = PDFDocument(url: url) {
            doc.delegate = delegate
            self.document = doc
            self.originalDocument = doc
            
            // Iterate pages and set theme
            let pageCount = doc.pageCount
            for i in 0..<pageCount {
                if let page = doc.page(at: i) as? DarkPDFPage {
                    page.theme = viewState.theme
                }
            }
        } else {
            self.errorMessage = "Could not load PDF at \(url.path)"
        }
    }

    
    private func loadHighlights() {
        guard let doc = document else { return }
        // Optimization: Do NOT clear highlights immediately to prevent vanishing.
        if highlights.isEmpty {
            isLoadingHighlights = true
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            var items: [HighlightItem] = []
            let pageCount = doc.pageCount
            
            for i in 0..<pageCount {
                guard let page = doc.page(at: i) else { continue }
                let annotations = page.annotations
                for annotation in annotations {
                    if annotation.type == "Highlight" || annotation.type == "StrikeOut" || annotation.type == "Underline" {
                        let bounds = annotation.bounds
                        
                        // Use note contents if available as the primary text, otherwise selected text
                        var text = annotation.contents
                        if text == nil || text?.isEmpty == true {
                             text = page.selection(for: bounds)?.string
                        }
                        
                        let displayText = text ?? "Highlight"
                        let color = annotation.color
                        
                        let item = HighlightItem(pageIndex: i, text: displayText, color: color, bounds: bounds)
                        items.append(item)
                    }
                }
            }
            
            DispatchQueue.main.async {
                // PART 1 FIX: Disabling Auto-Cleanup During Navigation
                // Only update if we found items.
                // If items is empty, it might mean the page hasn't rendered annotations yet.
                // We should NEVER delete existing highlights based on a background scan during navigation.
                // The source of truth for "deletion" should be explicit user action.
                
                if !items.isEmpty {
                    // Merge logic: Preserve IDs
                    var newHighlights: [HighlightItem] = []
                    for item in items {
                         if let existing = self.highlights.first(where: { 
                            $0.pageIndex == item.pageIndex && $0.bounds.equalTo(item.bounds)
                        }) {
                             var preserved = existing
                             preserved.color = item.color // Update color if changed in PDF
                             newHighlights.append(preserved)
                         } else {
                             newHighlights.append(item)
                         }
                    }
                    self.highlights = newHighlights
                }
                 // If items IS empty, do NOTHING. 
                 // This effectively disables "sync delete" but fixes the "auto delete bug".
                 // User can manually delete via UI.
                
                self.isLoadingHighlights = false
            }
        }
    }
    

    
    private func toggleTheme() {
        switch viewState.theme {
        case .pureBlack: viewState.theme = .darkGray
        case .darkGray: viewState.theme = .sepia
        case .sepia: viewState.theme = .original
        case .original: viewState.theme = .pureBlack
        }
        applyTheme()
    }
    
    private func applyTheme() {
        guard let doc = document else { return }
        let pageCount = doc.pageCount
        for i in 0..<pageCount {
            if let page = doc.page(at: i) as? DarkPDFPage {
                page.theme = viewState.theme
            }
        }
    }
    
    private func saveState() {
        print("Saving state for \(url.lastPathComponent)")
        var thumb: NSImage? = nil
        if let doc = document, let page = doc.page(at: 0) {
             thumb = page.thumbnail(of: CGSize(width: 300, height: 400), for: .mediaBox)
        }
        
        // Calculate session duration
        let sessionDuration = accumulatedTime
        let now = Date()
        
        // Convert highlights to CodableHighlight
        let codableHighlights = highlights.map { item in
            CodableHighlight(pageIndex: item.pageIndex, text: item.text, color: item.color, bounds: item.bounds)
        }
        
        PersistenceManager.shared.addOrUpdateRecent(
            url: url, 
            viewState: viewState, 
            thumbnail: thumb, 
            bookmarks: bookmarks,
            highlights: codableHighlights,
            readingLogUpdate: (now, sessionDuration)
        )
        // Reset accumulated so we don't double count if onDisappear called multiple times?
        // Actually onDisappear called once usually.
    }
    
    private func exportPDF() {
        guard let doc = document else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = url.deletingPathExtension().lastPathComponent + "_dark.pdf"
        
        panel.begin { response in
            if response == .OK, let exportUrl = panel.url {
                 do {
                    let exporter = PDFDarkExporter()
                    try exporter.export(document: doc, to: exportUrl)
                } catch {
                    print("Export Error: \(error)")
                }
            }
        }
    }

    private func exportNotes() {
        guard let doc = document else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.utf8PlainText] // Markdown mostly text
        panel.nameFieldStringValue = url.deletingPathExtension().lastPathComponent + "_notes.md"
        
        panel.begin { response in
            if response == .OK, let exportUrl = panel.url {
                let exporter = NotesExporter()
                let content = exporter.exportNotes(from: doc, format: .markdown)
                do {
                    try content.write(to: exportUrl, atomically: true, encoding: .utf8)
                } catch {
                     print("Notes Export Error: \(error)")
                }
            }
        }
    }

    
    private var isCurrentPageBookmarked: Bool {
        bookmarks.contains(where: { $0.pageIndex == viewState.pageIndex })
    }
    
    private func toggleBookmark() {
        if let existing = bookmarks.first(where: { $0.pageIndex == viewState.pageIndex }) {
            bookmarks.removeAll(where: { $0.id == existing.id })
        } else {
            let label = "Page \(viewState.pageIndex + 1)"
            let newBookmark = Bookmark(pageIndex: viewState.pageIndex, label: label, date: Date())
            bookmarks.append(newBookmark)
            // Auto open bookmarks tab?
            if columnVisibility != .all { columnVisibility = .all; sidebarTab = .bookmarks }
        }
    }
    
    private func highlightSelection(color: NSColor) {
        // Send notification to CustomPDFView?
        // Or access via key window responder chain?
        // Since PDFView is NSView, we can use NotificationCenter or similar.
        // Let's use a simpler Notification for now.
        NotificationCenter.default.post(name: NSNotification.Name("TriggerHighlight"), object: color)
    }
    
    private func navigateToDestination(_ dest: PDFDestination) {
        if let page = dest.page {
            // 1. Try page's own document (reliable if alive)
            if let owner = page.document {
                let index = owner.index(for: page)
                if index != NSNotFound {
                    viewState.pageIndex = index
                    return
                }
            }
            // 2. Try original document (fallback)
            if let original = originalDocument {
                let index = original.index(for: page)
                if index != NSNotFound {
                    viewState.pageIndex = index
                    return
                }
            }
        }
    }
    
    private func promptForText(title: String, defaultValue: String, completion: @escaping (String) -> Void) {
        let alert = NSAlert()
        alert.messageText = title
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        
        let inputField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        inputField.stringValue = defaultValue
        alert.accessoryView = inputField
        
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            completion(inputField.stringValue)
        }
    }
}


// Simple Recursive Outline View
struct OutlineView: View {
    let outline: PDFOutline
    var onSelect: (PDFDestination) -> Void
    
    var body: some View {
        List {
            OutlineRow(outline: outline, onSelect: onSelect)
        }
        .listStyle(.sidebar)
    }
}

struct OutlineRow: View {
    let outline: PDFOutline
    var onSelect: (PDFDestination) -> Void
    
    var children: [PDFOutline] {
        var items = [PDFOutline]()
        for i in 0..<outline.numberOfChildren {
            if let child = outline.child(at: i) {
                items.append(child)
            }
        }
        return items
    }
    
    var body: some View {
        if let label = outline.label {
            if children.isEmpty {
                Button(label) {
                    if let dest = outline.destination { 
                        onSelect(dest) 
                    } else if let action = outline.action as? PDFActionGoTo {
                        onSelect(action.destination)
                    }
                }
                .buttonStyle(.plain)
            } else {
                DisclosureGroup(label) {
                    ForEach(children, id: \.label) { child in
                        OutlineRow(outline: child, onSelect: onSelect)
                    }
                }
            }
        } else {
            // Root (often empty label) - Show children directly
             ForEach(children, id: \.label) { child in
                OutlineRow(outline: child, onSelect: onSelect)
            }
        }
    }
}
