import Foundation
import UniformTypeIdentifiers

enum SupportedFormat: Equatable {
    case pdf
    case epub
    case comic(isRar: Bool) // cbz = false, cbr = true
    case flowText // txt, md, etc
    case unsupported
}

class FormatDetector {
    static func detect(url: URL) -> SupportedFormat {
        let ext = url.pathExtension.lowercased()
        
        switch ext {
        case "pdf": return .pdf
        case "epub": return .epub
        case "cbz": return .comic(isRar: false)
        case "cbr": return .comic(isRar: true)
        case "txt", "md", "docx", "doc", "rtf", "html", "htm": return .flowText
        default: return .unsupported
        }
    }
}
