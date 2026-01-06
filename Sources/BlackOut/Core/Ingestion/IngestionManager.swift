import Foundation
import PDFKit

class IngestionManager: ObservableObject {
    static let shared = IngestionManager()
    
    // Cache directory in Application Support
    private var cacheDirectory: URL {
        let paths = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        let appSupport = paths[0].appendingPathComponent("BlackOut/DocumentCache")
        try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
        return appSupport
    }
    
    func ingest(url: URL, completion: @escaping (Result<URL, Error>) -> Void) {
        let format = FormatDetector.detect(url: url)
        
        // Native Support
        if format == .pdf {
            completion(.success(url))
            return
        }
        
        // Unsupported
        if case .unsupported = format {
            completion(.failure(ConversionError.conversionFailed("Unsupported file format")))
            return
        }
        
        // Conversion Needed
        // 1. Check Cache
        let cacheFile = self.cacheURL(for: url)
        if FileManager.default.fileExists(atPath: cacheFile.path) {
            print("IngestionManager: Cache hit for \(url.lastPathComponent)")
            completion(.success(cacheFile))
            return
        }
        
        // 2. Route to Converter
        if format == .flowText || format == .epub {
             let converter = FlowConverter()
             DispatchQueue.global(qos: .userInitiated).async {
                 do {
                     try converter.convert(sourceURL: url, outputURL: cacheFile) { progress in
                         // TODO: Broadcast progress?
                         print("Converting... \(progress)")
                     }
                     DispatchQueue.main.async {
                         completion(.success(cacheFile))
                     }
                 } catch {
                     DispatchQueue.main.async {
                         completion(.failure(error))
                     }
                 }
             }
             return
        }
        
        // Comic Support
        if case .comic = format {
             let converter = ComicConverter()
             DispatchQueue.global(qos: .userInitiated).async {
                 do {
                     try converter.convert(sourceURL: url, outputURL: cacheFile) { progress in
                         print("Converting Comic... \(progress)")
                     }
                     DispatchQueue.main.async {
                         completion(.success(cacheFile))
                     }
                 } catch {
                      DispatchQueue.main.async {
                         completion(.failure(error))
                     }
                 }
             }
             return
        }
        
        // NOTE: Other Converters (EPUB, Comic) to be added.
        completion(.failure(ConversionError.conversionFailed("Converter not yet implemented for \(format)")))
    }
    
    private func cacheURL(for fileURL: URL) -> URL {
        // Generate stable hash for filename + modification date
        let name = fileURL.lastPathComponent
        let attr = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        let modDate = attr?[.modificationDate] as? Date ?? Date.distantPast
        // Use a simple hash string
        let hashString = "\(name)_\(modDate.timeIntervalSince1970)".data(using: .utf8)?.base64EncodedString() ?? name
        // Clean filename
        let safeHash = hashString.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "+", with: "-")
        return cacheDirectory.appendingPathComponent("\(safeHash).pdf")
    }
}
