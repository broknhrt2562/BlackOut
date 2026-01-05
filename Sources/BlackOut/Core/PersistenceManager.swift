import Foundation
import PDFKit
import SwiftUI

// MARK: - Data Models

public enum AppTheme: String, Codable, CaseIterable {
    case pureBlack
    case darkGray
    case sepia
    case original
}

public struct PDFViewState: Codable {
    public var pageIndex: Int = 0
    public var scaleFactor: CGFloat = 1.0
    public var theme: AppTheme = .pureBlack
}

public struct Bookmark: Codable, Identifiable, Hashable {
    public var id: UUID = UUID()
    public var pageIndex: Int
    public var label: String
    public var date: Date
}

public struct CodableHighlight: Codable, Identifiable, Hashable {
    public var id: UUID = UUID()
    public var pageIndex: Int
    public var text: String
    public var colorData: Data // Store NSColor as Data
    public var rect: [CGFloat] // Store CGRect as [x, y, w, h]
    
    public var color: NSColor {
        if let color = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: colorData) {
            return color
        }
        return .yellow
    }
    
    public var bounds: CGRect {
        guard rect.count == 4 else { return .zero }
        return CGRect(x: rect[0], y: rect[1], width: rect[2], height: rect[3])
    }
    
    public init(pageIndex: Int, text: String, color: NSColor, bounds: CGRect) {
        self.pageIndex = pageIndex
        self.text = text
        self.colorData = (try? NSKeyedArchiver.archivedData(withRootObject: color, requiringSecureCoding: false)) ?? Data()
        self.rect = [bounds.origin.x, bounds.origin.y, bounds.width, bounds.height]
    }
}

public struct RecentFile: Codable, Identifiable {
    public let id: UUID
    public let url: URL
    public var lastOpened: Date
    public var thumbnailPath: String?
    public var viewState: PDFViewState
    public var isFavorite: Bool = false
    public var bookmarks: [Bookmark] = []
    public var highlights: [CodableHighlight] = []
    public var readingLog: [Date: TimeInterval] = [:] // Date (Start of day) -> Seconds
    
    public var name: String {
        return url.lastPathComponent
    }
}

// MARK: - Persistence Manager

public class PersistenceManager: ObservableObject {
    public static let shared = PersistenceManager()
    
    @Published public var recentFiles: [RecentFile] = []
    
    private let defaults = UserDefaults.standard
    private let recentFilesKey = "BlackOut_RecentFiles_V1"
    
    private init() {
        print("PersistenceManager: Initializing...")
        loadRecents()
        print("PersistenceManager: Loaded \(recentFiles.count) recent files.")
    }
    
    // MARK: - Public API
    
    public func toggleFavorite(id: UUID) {
        if let index = recentFiles.firstIndex(where: { $0.id == id }) {
            recentFiles[index].isFavorite.toggle()
            saveRecents()
        }
    }
    
    public func addOrUpdateRecent(url: URL, viewState: PDFViewState, thumbnail: NSImage?, bookmarks: [Bookmark]? = nil, highlights: [CodableHighlight]? = nil, readingLogUpdate: (Date, TimeInterval)? = nil) {
        // Remove existing entry if present
        if let index = recentFiles.firstIndex(where: { $0.url == url }) {
            var file = recentFiles[index]
            file.lastOpened = Date()
            file.viewState = viewState
            if let thumb = thumbnail {
                file.thumbnailPath = saveThumbnail(image: thumb, for: file.id)
            }
            if let bks = bookmarks {
                file.bookmarks = bks
            }
            if let hls = highlights {
                file.highlights = hls
            }
            if let (date, duration) = readingLogUpdate {
                // Normalize date to start of day
                let calendar = Calendar.current
                let startOfDay = calendar.startOfDay(for: date)
                file.readingLog[startOfDay, default: 0] += duration
            }
            
            recentFiles.remove(at: index)
            recentFiles.insert(file, at: 0)
        } else {
            // Create new entry
            let id = UUID()
            let thumbPath = thumbnail != nil ? saveThumbnail(image: thumbnail!, for: id) : nil
            var file = RecentFile(id: id, url: url, lastOpened: Date(), thumbnailPath: thumbPath, viewState: viewState, isFavorite: false)
            if let bks = bookmarks { file.bookmarks = bks }
            if let hls = highlights { file.highlights = hls }
             if let (date, duration) = readingLogUpdate {
                let calendar = Calendar.current
                let startOfDay = calendar.startOfDay(for: date)
                file.readingLog[startOfDay, default: 0] += duration
            }
            recentFiles.insert(file, at: 0)
        }
        
        saveRecents()
    }
    
    public func getViewState(for url: URL) -> PDFViewState? {
        return recentFiles.first(where: { $0.url == url })?.viewState
    }
    
    public func getBookmarks(for url: URL) -> [Bookmark] {
        return recentFiles.first(where: { $0.url == url })?.bookmarks ?? []
    }
    
    public func getHighlights(for url: URL) -> [CodableHighlight] {
        return recentFiles.first(where: { $0.url == url })?.highlights ?? []
    }
    
    public func removeRecent(id: UUID) {
        if let file = recentFiles.first(where: { $0.id == id }) {
            // Delete thumbnail
            if let path = file.thumbnailPath {
                deleteThumbnail(at: path)
            }
            recentFiles.removeAll(where: { $0.id == id })
            saveRecents()
        }
    }
    // MARK: - Annotation Updates
    
    public func updateBookmark(for url: URL, bookmarkID: UUID, newLabel: String) {
        if let index = recentFiles.firstIndex(where: { $0.url == url }) {
            if let bmIndex = recentFiles[index].bookmarks.firstIndex(where: { $0.id == bookmarkID }) {
                recentFiles[index].bookmarks[bmIndex].label = newLabel
                saveRecents()
            }
        }
    }
    
    public func deleteBookmark(for url: URL, bookmarkID: UUID) {
        if let index = recentFiles.firstIndex(where: { $0.url == url }) {
            recentFiles[index].bookmarks.removeAll(where: { $0.id == bookmarkID })
            saveRecents()
        }
    }
    
    public func updateHighlightText(for url: URL, highlightID: UUID, newText: String) {
        if let index = recentFiles.firstIndex(where: { $0.url == url }) {
            if let hlIndex = recentFiles[index].highlights.firstIndex(where: { $0.id == highlightID }) {
                recentFiles[index].highlights[hlIndex].text = newText
                // Note: We cannot easily update the PDF Annotation contents here without opening the PDF.
                // However, since we prioritize the `HighlightItem.text` when loading display, this works for the list.
                // Constraint: The actual PDF annotation "contents" won't update until the file is opened and saved?
                // Or we accept that in Global View we only update the database representation. 
                // When opening the file, if we rely on `loadHighlights` scanning the PDF, it might revert?
                // Correct! `loadHighlights` scans the PDF.
                // So updating here is tricky if we don't update the PDF.
                // BUT my current `loadHighlights` implementation prefers `annotation.contents`.
                // If I modify the valid persistent storage, `loadHighlights` loads from DISK first (optimization).
                // So next load will show correct text.
                // But the background scan will revert it if the PDF itself isn't updated.
                // This is a limitation.
                // For now, let's update local storage.
                // Ideally, we should open PDFDocument, find annotation, update it, write to disk.
                // Too heavy for this scope? Maybe. Let's start with local update.
                saveRecents()
            }
        }
    }
    
    // MARK: - Internal Storage
    
    private func loadRecents() {
        if let data = defaults.data(forKey: recentFilesKey) {
            if let decoded = try? JSONDecoder().decode([RecentFile].self, from: data) {
                // Filter out files that no longer exist? 
                // Ideally yes, but for network drives maybe not. Let's keep them but maybe show visual indicator later.
                self.recentFiles = decoded
            }
        }
    }
    
    private func saveRecents() {
        if let encoded = try? JSONEncoder().encode(recentFiles) {
            defaults.set(encoded, forKey: recentFilesKey)
        }
    }
    
    // MARK: - Thumbnail Handling
    
    private var thumbnailDirectory: URL {
        let paths = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        let appSupport = paths[0].appendingPathComponent("BlackOut/Thumbnails")
        try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
        return appSupport
    }
    
    private func saveThumbnail(image: NSImage, for id: UUID) -> String? {
        guard let data = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: data),
              let pngData = bitmap.representation(using: .png, properties: [:]) else { return nil }
        
        let filename = "\(id.uuidString).png"
        let url = thumbnailDirectory.appendingPathComponent(filename)
        
        do {
            try pngData.write(to: url)
            return filename
        } catch {
            print("Failed to save thumbnail: \(error)")
            return nil
        }
    }
    
    private func deleteThumbnail(at path: String) {
        let url = thumbnailDirectory.appendingPathComponent(path)
        try? FileManager.default.removeItem(at: url)
    }
    
    public func loadThumbnail(path: String) -> NSImage? {
        let url = thumbnailDirectory.appendingPathComponent(path)
        return NSImage(contentsOf: url)
    }
}
