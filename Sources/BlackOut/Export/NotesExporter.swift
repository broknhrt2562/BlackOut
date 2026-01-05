import Foundation
import PDFKit

public class NotesExporter {
    public enum ExportFormat {
        case markdown
        case text
    }
    
    public init() {}
    
    public func exportNotes(from document: PDFDocument, format: ExportFormat = .markdown) -> String {
        var output = ""
        
        // Metadata
        if let title = document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String {
             output += format == .markdown ? "# \(title)\n\n" : "Title: \(title)\n\n"
        }
        
        let pageCount = document.pageCount
        for i in 0..<pageCount {
            guard let page = document.page(at: i) else { continue }
            
            let annotations = page.annotations
            let highlightAnnotations = annotations.filter { $0.type == "Highlight" || $0.type == "StrikeOut" || $0.type == "Underline" }
            let textAnnotations = annotations.filter { $0.type == "Text" || $0.type == "FreeText" } // Notes / Sticky Notes
            
            if highlightAnnotations.isEmpty && textAnnotations.isEmpty { continue }
            
            output += format == .markdown ? "## Page \(i + 1)\n\n" : "--- Page \(i + 1) ---\n\n"
            
            // Process Highlights
            // Note: In standard PDFKit, retrieving the "highlighted text" isn't direct property of annotation.
            // We have to use the bounds of annotation to extract text from page.
            
            for annotation in highlightAnnotations {
                let bounds = annotation.bounds
                if let highlightedText = page.selection(for: bounds)?.string {
                     if format == .markdown {
                         output += "> \(highlightedText)\n"
                     } else {
                         output += "\"\(highlightedText)\"\n"
                     }
                }
                
                // Check for popup backing (note attached to highlight)
                if let popup = annotation.popup {
                     if let content = popup.contents, !content.isEmpty {
                         output += format == .markdown ? "**Note**: \(content)\n\n" : "Note: \(content)\n\n"
                     }
                } else if let content = annotation.contents, !content.isEmpty {
                     // Sometimes contents is directly on annotation
                      output += format == .markdown ? "**Note**: \(content)\n\n" : "Note: \(content)\n\n"
                } else {
                    output += "\n"
                }
            }
            
            // Process Free Floating Notes
            for annotation in textAnnotations {
                 if let content = annotation.contents, !content.isEmpty {
                      output += format == .markdown ? "*Note*: \(content)\n\n" : "Note: \(content)\n\n"
                 }
            }
        }
        
        return output
    }
}
