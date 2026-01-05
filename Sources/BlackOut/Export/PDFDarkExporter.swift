import PDFKit
import CoreGraphics
import Foundation

public struct PDFDarkExporter {
    public init() {}
    
    public enum ExportError: Error {
        case failedToCreateConsumer
        case failedToCreateContext
    }

    public func export(document: PDFDocument, to url: URL) throws {
        guard let dataConsumer = CGDataConsumer(url: url as CFURL) else {
            throw ExportError.failedToCreateConsumer
        }
        
        guard let context = CGContext(consumer: dataConsumer, mediaBox: nil, nil) else {
            throw ExportError.failedToCreateContext
        }
        
        let pageCount = document.pageCount
        for i in 0..<pageCount {
            guard let page = document.page(at: i) else { continue }
            
            var pageMediaBox = page.bounds(for: .mediaBox)
            
            context.beginPage(mediaBox: &pageMediaBox)
            
            // Draw the page. Since these are DarkPDFPage instances, they will draw inverted.
            // We use .mediaBox to ensure we draw everything.
            page.draw(with: .mediaBox, to: context)
            
            context.endPage()
        }
        
        context.closePDF()
    }
}
