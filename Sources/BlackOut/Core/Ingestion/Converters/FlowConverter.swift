import Foundation
import PDFKit
import AppKit

class FlowConverter: DocumentConverter {
    func convert(sourceURL: URL, outputURL: URL, progress: @escaping (Float) -> Void) throws {
        // 1. Determine Input Type
        let ext = sourceURL.pathExtension.lowercased()
        
        let stringContent = NSMutableAttributedString()
        
        // simple text loading
        if ["txt", "md", "json", "xml"].contains(ext) {
             if let raw = try? String(contentsOf: sourceURL, encoding: .utf8) {
                 stringContent.append(NSAttributedString(string: raw))
             }
        }
        else if ["docx", "doc", "rtf", "html", "htm"].contains(ext) {
            // Native NSAttributedString support
            // Provide baseURL so embedded images can be resolved
            let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                .baseURL: sourceURL.deletingLastPathComponent()
            ]
            
            if let attrStr = try? NSAttributedString(url: sourceURL, options: options, documentAttributes: nil) {
                stringContent.append(attrStr)
            }
        }
        else if ext == "epub" {
            // EPUB Handling
            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            
            // Unzip
            try ArchiveHelper.unzip(source: sourceURL, destination: tempDir)
            
            // Parse
            let parser = EPUBParser(rootPath: tempDir)
            let chapters = try parser.parse()
            
            // Load Chapters
            for chapterURL in chapters {
                if let data = try? Data(contentsOf: chapterURL) {
                    // Provide baseURL so images can be resolved
                    let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                        .documentType: NSAttributedString.DocumentType.html,
                        .baseURL: chapterURL.deletingLastPathComponent()
                    ]
                    
                    if let attrStr = try? NSAttributedString(data: data, 
                                                             options: options, 
                                                             documentAttributes: nil) {
                        stringContent.append(attrStr)
                        stringContent.append(NSAttributedString(string: "\n\n")) // Chapter break
                    }
                }
            }
            
            // Cleanup
            try? FileManager.default.removeItem(at: tempDir)
        }
        
        guard stringContent.length > 0 else {
            throw ConversionError.unreadableContent
        }
        
        // 2. Create Attributed String
        // If content came from simple text, style it. If from HTML, keep styles but maybe normalize font?
        // For consistency in "BlackOut", we might want to override font color to ensure it works with Inversion?
        // Actually, if HTML has "Color: black", inversion makes it White.
        // If HTML has "Color: white", inversion makes it Black (bad for dark mode).
        // Let's force foreground color to Black (so inversion makes it White).
        
        let fullLength = stringContent.length
        
        // If simple text, apply default style. If Rich Text from DOCX/RTF/EPUB, respect it mostly, 
        // but ensure text color is distinct?
        // Actually, Inversion Engine needs White Background / Black Text to work best.
        // DOCX usually has black text.
        // Let's NOT force black color for Rich Text unless it's missing?
        // Safe bet: For TXT/MD, force font. For others, trust the import.
        
        if ["txt", "md", "json", "xml"].contains(ext) {
             let font = NSFont.systemFont(ofSize: 12.0)
             stringContent.addAttribute(.font, value: font, range: NSRange(location: 0, length: fullLength))
             stringContent.addAttribute(.foregroundColor, value: NSColor.black, range: NSRange(location: 0, length: fullLength))
        }
        
        let attributedString = stringContent
        
        // 3. Render to PDF using NSPrintOperation which properly handles images
        let pageSize = CGSize(width: 612, height: 792) // US Letter
        let margins = NSEdgeInsets(top: 40, left: 40, bottom: 40, right: 40)
        let contentWidth = pageSize.width - margins.left - margins.right
        
        // Create a text container with proper sizing
        let textContainer = NSTextContainer(containerSize: CGSize(
            width: contentWidth,
            height: CGFloat.greatestFiniteMagnitude
        ))
        textContainer.widthTracksTextView = false
        
        let layoutManager = NSLayoutManager()
        layoutManager.addTextContainer(textContainer)
        
        let textStorage = NSTextStorage(attributedString: attributedString)
        textStorage.addLayoutManager(layoutManager)
        
        // Force layout to calculate the actual content height
        layoutManager.glyphRange(for: textContainer)
        let usedRect = layoutManager.usedRect(for: textContainer)
        
        // Create text view with the actual content size
        let textView = NSTextView(frame: CGRect(
            x: 0,
            y: 0,
            width: contentWidth,
            height: usedRect.height
        ), textContainer: textContainer)
        textView.textContainerInset = NSSize(width: 0, height: 0)
        
        // Configure print info for proper pagination
        let printInfo = NSPrintInfo()
        printInfo.paperSize = pageSize
        printInfo.topMargin = margins.top
        printInfo.leftMargin = margins.left
        printInfo.rightMargin = margins.right
        printInfo.bottomMargin = margins.bottom
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .automatic
        printInfo.isHorizontallyCentered = false
        printInfo.isVerticallyCentered = false
        
        // Use print operation to generate PDF with proper pagination
        let printOperation = NSPrintOperation(view: textView, printInfo: printInfo)
        printOperation.showsPrintPanel = false
        printOperation.showsProgressPanel = false
        
        // Generate PDF data directly from the entire text view content
        let pdfData = textView.dataWithPDF(inside: CGRect(x: 0, y: 0, width: contentWidth, height: usedRect.height))
        
        // Write to disk
        try pdfData.write(to: outputURL)
        progress(1.0)
    }
}
