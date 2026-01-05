import SwiftUI
import PDFKit

struct PDFSidebarView: View {
    @Binding var sidebarTab: SidebarTab
    let document: PDFDocument?
    let bookmarks: [Bookmark]
    let highlights: [HighlightItem]
    let isLoadingHighlights: Bool
    let currentTheme: AppTheme
    
    var onSelectOutline: (PDFDestination) -> Void
    var onSelectPage: (Int) -> Void
    var onDeleteBookmark: (Bookmark) -> Void

    var onRenameBookmark: (Bookmark, String) -> Void
    var onSelectHighlight: (HighlightItem) -> Void
    var onEditHighlight: (HighlightItem, String) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Sidebar Tabs
            HStack {
                TabButton(icon: "list.bullet", label: "Contents", tab: .outline, selection: $sidebarTab)
                TabButton(icon: "bookmark.fill", label: "Bookmarks", tab: .bookmarks, selection: $sidebarTab)
                TabButton(icon: "highlighter", label: "Highlights", tab: .highlights, selection: $sidebarTab)
            }
            .padding(8)
            
            Divider()
            
            VStack {
                switch sidebarTab {
                case .outline:
                    if let doc = document, let root = doc.outlineRoot {
                        OutlineView(outline: root, onSelect: onSelectOutline)
                    } else {
                        ContentUnavailableView("No Table of Contents", systemImage: "list.bullet.rectangle.portrait")
                    }
                case .bookmarks:
                    if bookmarks.isEmpty {
                        ContentUnavailableView("No Bookmarks", systemImage: "bookmark.slash")
                    } else {
                        List {
                            ForEach(bookmarks) { bookmark in
                                SidebarBookmarkRow(
                                    bookmark: bookmark, 
                                    onSelect: { onSelectPage(bookmark.pageIndex) },
                                    onDelete: { onDeleteBookmark(bookmark) },
                                    onRename: { newName in onRenameBookmark(bookmark, newName) }
                                )
                            }
                        }
                    }
                case .highlights:
                    if isLoadingHighlights {
                        ProgressView("Scanning...").frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if highlights.isEmpty {
                        ContentUnavailableView("No Highlights", systemImage: "highlighter")
                    } else {
                        List {
                            ForEach(highlights) { highlight in
                                SidebarHighlightRow(
                                    highlight: highlight,
                                    onSelect: { onSelectHighlight(highlight) },
                                    onRename: { newText in onEditHighlight(highlight, newText) }
                                )
                            }
                        }
                    }
                }

            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minWidth: 200, maxWidth: 300)
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct TabButton: View {
    let icon: String
    let label: String
    let tab: SidebarTab
    @Binding var selection: SidebarTab
    
    var body: some View {
        Button(action: { selection = tab }) {
            Image(systemName: icon) 
               // .help(label) // Tooltip
        }
        .buttonStyle(.plain)
        .padding(10)
        .background(selection == tab ? Color.gray.opacity(0.2) : Color.clear)
        .cornerRadius(6)
        .help(label)
    }
}




struct SidebarBookmarkRow: View {
    let bookmark: Bookmark
    var onSelect: () -> Void
    var onDelete: () -> Void
    var onRename: (String) -> Void
    
    @State private var isRenaming = false
    @State private var tempName = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack {
            if isRenaming {
                TextField("Name", text: $tempName)
                    .textFieldStyle(.squareBorder)
                    .focused($isFocused)
                    .onSubmit {
                        onRename(tempName)
                        isRenaming = false
                    }
                    .onAppear {
                        DispatchQueue.main.async {
                            self.isFocused = true
                        }
                    }
            } else {
                Text(bookmark.label).font(.body)
            }
            Spacer()
            Text("Page \(bookmark.pageIndex + 1)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isRenaming { onSelect() }
        }

        .contextMenu {
            Button("Rename") {
                tempName = bookmark.label
                isRenaming = true
            }
            Button("Delete", role: .destructive) {
                 onDelete()
            }
        }
    }
}

struct SidebarHighlightRow: View {
    let highlight: HighlightItem
    var onSelect: () -> Void
    var onRename: (String) -> Void
    
    @State private var isRenaming = false
    @State private var tempText = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack(alignment: .top) {
            Circle()
                .fill(Color(nsColor: highlight.color))
                .frame(width: 8, height: 8)
                .padding(.top, 4)
            VStack(alignment: .leading) {
                if isRenaming {
                     TextField("Note", text: $tempText)
                        .textFieldStyle(.squareBorder)
                        .focused($isFocused)
                        .onSubmit {
                            onRename(tempText)
                            isRenaming = false
                        }
                        .onAppear {
                            DispatchQueue.main.async {
                                self.isFocused = true
                            }
                        }
                } else {
                    Text(highlight.text).font(.body).lineLimit(3)
                }
                Text("Page \(highlight.pageIndex + 1)").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isRenaming { onSelect() }
        }
        .contextMenu {
            Button("Rename") {
                tempText = highlight.text
                isRenaming = true
            }
        }
    }
}
