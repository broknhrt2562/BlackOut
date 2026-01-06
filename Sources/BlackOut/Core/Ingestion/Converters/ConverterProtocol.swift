import Foundation
import PDFKit

protocol DocumentConverter {
    /// Converts the source document to a PDF at the destination URL.
    /// - Parameters:
    ///   - sourceURL: The `epub`, `txt`, `cbz`, etc file.
    ///   - outputURL: The destination `pdf` path.
    ///   - progress: Closure to report progress (0.0 to 1.0).
    func convert(sourceURL: URL, outputURL: URL, progress: @escaping (Float) -> Void) throws
}

enum ConversionError: Error {
    case fileNotFound
    case unreadableContent
    case outputCreationFailed
    case conversionFailed(String)
}
