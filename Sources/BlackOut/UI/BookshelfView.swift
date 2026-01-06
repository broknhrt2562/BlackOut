import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct BookshelfView: View {
    @ObservedObject var persistence = PersistenceManager.shared
    var onOpen: (URL) -> Void
    
    // UI State
    @State private var searchText = ""
    @State private var selectedCategory: String? = "All"
    @State private var sortOption: SortOption = .recent
    
    enum SortOption: String, CaseIterable, Identifiable {
        case recent = "Recent"
        case title = "Title"
        case dateAdded = "Date Added"
        
        var id: String { self.rawValue }
    }
    
    let columns = [
        GridItem(.adaptive(minimum: 180, maximum: 240), spacing: 24)
    ]
    
    var filteredFiles: [RecentFile] {
        var files = persistence.recentFiles
        
        // Filter by Category
        if selectedCategory == "Favorites" {
            files = files.filter { $0.isFavorite }
        }
        
        // Filter by Search
        if !searchText.isEmpty {
            files = files.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }
        
        // Sort
        switch sortOption {
        case .recent:
            files.sort { $0.lastOpened > $1.lastOpened }
        case .title:
            files.sort { $0.name < $1.name }
        case .dateAdded:
            // Using lastOpened as proxy for date added since we don't track creation date
            files.sort { $0.lastOpened > $1.lastOpened } 
        }
        
        return files
    }
    
    var body: some View {
        NavigationSplitView {
            List(selection: $selectedCategory) {
                Section("Library") {
                    Label("All Books", systemImage: "books.vertical")
                        .tag("All")
                    Label("Favorites", systemImage: "star.fill")
                        .tag("Favorites")
                }
                
                Section("Annotations") {
                    Label("Bookmarks", systemImage: "bookmark.fill")
                        .tag("Bookmarks")
                    Label("Highlights", systemImage: "highlighter")
                        .tag("Highlights")
                }
            }
            .navigationTitle("BlackOut")
            .listStyle(.sidebar)
            .dropDestination(for: URL.self) { items, location in
                for url in items {
                    onOpen(url)
                }
                return true
            }
        } detail: {
            if selectedCategory == "Bookmarks" {
                GlobalBookmarksList(files: persistence.recentFiles, onOpen: onOpen)
            } else if selectedCategory == "Highlights" {
                GlobalHighlightsList(files: persistence.recentFiles, onOpen: onOpen)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        
                        if filteredFiles.isEmpty {
                            EmptyStateView(
                                searchText: searchText,
                                category: selectedCategory ?? "All",
                                action: openFilePanel
                            )
                        } else {
                            LazyVGrid(columns: columns, spacing: 24) {
                                ForEach(filteredFiles) { file in
                                    RecentFileCard(file: file, onToggleFavorite: {
                                        persistence.toggleFavorite(id: file.id)
                                    })
                                    .onTapGesture {
                                        onOpen(file.url)
                                    }
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            persistence.removeRecent(id: file.id)
                                        } label: {
                                            Label("Remove from Bookshelf", systemImage: "trash")
                                        }
                                        
                                        Button {
                                            persistence.toggleFavorite(id: file.id)
                                        } label: {
                                            Label(file.isFavorite ? "Unfavorite" : "Favorite", 
                                                  systemImage: file.isFavorite ? "star.slash" : "star")
                                        }
                                    }
                                }
                            }
                            .padding()
                        }
                    }
                    .dropDestination(for: URL.self) { items, location in
                        for url in items {
                            onOpen(url)
                        }
                        return true
                    }
                }
                .navigationTitle(selectedCategory ?? "Library")
                .searchable(text: $searchText, placement: .toolbar, prompt: "Search Library")
            }
        }
        .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: openFilePanel) {
                        Label("Open PDF", systemImage: "plus")
                    }
                }
                
                ToolbarItem(placement: .cancellationAction) {
                    Menu {
                        Picker("Sort By", selection: $sortOption) {
                            ForEach(SortOption.allCases) { option in
                                Text(option.rawValue).tag(option)
                            }
                        }
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                }
            }
        }

    
    private func openFilePanel() {
        let panel = NSOpenPanel()
        // Allow all supported ingestion types
        panel.allowedContentTypes = [
            .pdf, 
            .epub, 
            .plainText, 
            .rtf, 
            .html, 
            UTType(filenameExtension: "docx")!,
            UTType(filenameExtension: "doc")!,
            UTType(filenameExtension: "cbz")!,
            UTType(filenameExtension: "cbr")!,
            UTType(filenameExtension: "md")!
        ]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        
        if panel.runModal() == .OK {
            for url in panel.urls {
                onOpen(url)
            }
        }
    }
    
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { (urlData, error) in
                    if let urlData = urlData as? Data, let url = URL(dataRepresentation: urlData, relativeTo: nil) {
                         DispatchQueue.main.async {
                             onOpen(url)
                         }
                    }
                }
            }
        }
        return true
    }
}

struct RecentFileCard: View {
    let file: RecentFile
    var onToggleFavorite: () -> Void
    @State private var thumbnail: NSImage?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Thumbnail Area
            ZStack(alignment: .topTrailing) {
                Color.black.opacity(0.8)
                
                if let nsImage = thumbnail {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.gray)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                
                // Favorite Indicator
                if file.isFavorite {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                        .padding(8)
                        .shadow(radius: 2)
                }
            }
            .frame(height: 240)
            .clipped()
            
            // Metadata Area
            VStack(alignment: .leading, spacing: 6) {
                Text(file.name)
                    .font(.headline)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .foregroundStyle(.white)
                    .frame(height: 40, alignment: .topLeading)
                
                HStack {
                    Text(file.lastOpened.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(NSColor.controlBackgroundColor))
        }
        .cornerRadius(10)
        .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
        .onAppear {
            if let path = file.thumbnailPath {
                self.thumbnail = PersistenceManager.shared.loadThumbnail(path: path)
            }
        }
    }
}

struct GlobalBookmarksList: View {
    let files: [RecentFile]
    var onOpen: (URL) -> Void
    
    var body: some View {
        List {
            ForEach(files.filter { !$0.bookmarks.isEmpty }) { file in
                Section(header: Text(file.name).font(.headline)) {
                    ForEach(file.bookmarks) { bookmark in
                        GlobalBookmarkRow(file: file, bookmark: bookmark, onOpen: onOpen)
                    }
                }
            }
        }
    }
}

struct GlobalBookmarkRow: View {
    let file: RecentFile
    let bookmark: Bookmark
    var onOpen: (URL) -> Void
    
    @State private var isRenaming = false
    @State private var tempName = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack {
            Image(systemName: "bookmark.fill").foregroundStyle(.blue)
            VStack(alignment: .leading) {
                if isRenaming {
                    TextField("Name", text: $tempName)
                        .textFieldStyle(.squareBorder)
                        .focused($isFocused)
                        .onSubmit {
                            PersistenceManager.shared.updateBookmark(for: file.url, bookmarkID: bookmark.id, newLabel: tempName)
                            isRenaming = false
                        }
                        .onAppear {
                            DispatchQueue.main.async {
                                isFocused = true
                            }
                        }
                } else {
                    Text(bookmark.label).font(.body)
                }
                Text(bookmark.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text("Page \(bookmark.pageIndex + 1)").font(.callout).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isRenaming {
                var updatedState = file.viewState
                updatedState.pageIndex = bookmark.pageIndex
                PersistenceManager.shared.addOrUpdateRecent(url: file.url, viewState: updatedState, thumbnail: nil)
                onOpen(file.url)
            }
        }
        .contextMenu {
            Button("Rename") {
                tempName = bookmark.label
                isRenaming = true
            }
            Button("Delete", role: .destructive) {
                PersistenceManager.shared.deleteBookmark(for: file.url, bookmarkID: bookmark.id)
            }
        }
    }
}


struct GlobalHighlightsList: View {
    let files: [RecentFile]
    var onOpen: (URL) -> Void
    
    var body: some View {
         List {
            ForEach(files.filter { !$0.highlights.isEmpty }) { file in
                Section(header: Text(file.name).font(.headline)) {
                    ForEach(file.highlights) { highlight in
                         GlobalHighlightRow(file: file, highlight: highlight, onOpen: onOpen)
                    }
                }
            }
        }
    }
}

struct GlobalHighlightRow: View {
    let file: RecentFile
    let highlight: CodableHighlight
    var onOpen: (URL) -> Void
    
    @State private var isRenaming = false
    @State private var tempText = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack(alignment: .top) {
            Circle()
                .fill(Color(nsColor: highlight.color))
                .frame(width: 8, height: 8)
                .padding(.top, 6)
            VStack(alignment: .leading) {
                if isRenaming {
                    TextField("Note", text: $tempText)
                        .textFieldStyle(.squareBorder)
                        .focused($isFocused)
                        .onSubmit {
                            PersistenceManager.shared.updateHighlightText(for: file.url, highlightID: highlight.id, newText: tempText)
                            isRenaming = false
                        }
                        .onAppear {
                            DispatchQueue.main.async {
                                isFocused = true
                            }
                        }
                } else {
                    Text(highlight.text)
                        .font(.body)
                        .lineLimit(3)
                }
                Text("Page \(highlight.pageIndex + 1)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isRenaming {
                var updatedState = file.viewState
                updatedState.pageIndex = highlight.pageIndex
                PersistenceManager.shared.addOrUpdateRecent(url: file.url, viewState: updatedState, thumbnail: nil)
                onOpen(file.url)
            }
        }
        .contextMenu {
             Button("Rename") {
                 tempText = highlight.text
                 isRenaming = true
             }
        }
    }
}




struct EmptyStateView: View {
    var searchText: String
    var category: String
    var action: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            
            if !searchText.isEmpty {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 50))
                    .foregroundStyle(.secondary)
                Text("No results for '\(searchText)'")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            } else if category == "Favorites" {
                Image(systemName: "star.slash")
                    .font(.system(size: 50))
                    .foregroundStyle(.secondary)
                Text("No Favorites Yet")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text("Right-click a book to add to favorites")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
           } else if category == "Bookmarks" {
                Image(systemName: "bookmark.slash")
                    .font(.system(size: 50))
                    .foregroundStyle(.secondary)
                Text("No Bookmarks Found")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text("Bookmarks you add to PDF files will appear here.")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
             } else if category == "Highlights" {
                Image(systemName: "highlighter")
                    .font(.system(size: 50))
                    .foregroundStyle(.secondary)
                Text("No Highlights Found")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text("Highlights you add to PDF files will appear here.")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
            } else {
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.secondary)
                Text("Library Empty")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                
                Text("Drag & Drop files here or click below")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
                    .padding(.bottom, 8)
                
                Button("Open a File to Start", action: action)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            
            Spacer()
        }
        .frame(minHeight: 400)
        .frame(maxWidth: .infinity)
    }
}
