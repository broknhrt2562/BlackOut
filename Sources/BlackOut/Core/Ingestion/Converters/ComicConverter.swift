import Foundation
import PDFKit
import AppKit

class ComicConverter: DocumentConverter {
    func convert(sourceURL: URL, outputURL: URL, progress: @escaping (Float) -> Void) throws {
        // 1. Unzip
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        
        // Handle CBZ (ZIP)
        // Check extension -> if cbz use ArchiveHelper
        // if cbr -> need unrar. 
        // For now, assume ArchiveHelper handles zip-based
        try ArchiveHelper.unzip(source: sourceURL, destination: tempDir)
        
        // 2. Find Images
        let enumerator = FileManager.default.enumerator(at: tempDir, includingPropertiesForKeys: nil)
        var imageFiles: [URL] = []
        
        while let file = enumerator?.nextObject() as? URL {
            let ext = file.pathExtension.lowercased()
            if ["jpg", "jpeg", "png", "webp", "gif"].contains(ext) {
                // Ignore hidden files / __MACOSX
                if !file.lastPathComponent.hasPrefix(".") && !file.path.contains("__MACOSX") {
                    imageFiles.append(file)
                }
            }
        }
        
        guard !imageFiles.isEmpty else {
            throw ConversionError.unreadableContent
        }
        
        // 3. Sort
        imageFiles.sort { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        
        // 4. Render PDF
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw ConversionError.outputCreationFailed
        }
        
        // Iterate images
        for (index, imgURL) in imageFiles.enumerated() {
             if let image = NSImage(contentsOf: imgURL),
                let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                 
                 let width = CGFloat(cgImage.width)
                 let height = CGFloat(cgImage.height)
                 var box = CGRect(x: 0, y: 0, width: width, height: height)
                 
                 context.beginPDFPage([kCGPDFContextMediaBox: box] as CFDictionary)
                 context.draw(cgImage, in: box)
                 context.endPDFPage()
                 
                 // Progress
                 let p = Float(index) / Float(imageFiles.count)
                 progress(p)
             }
        }
        
        context.closePDF()
        
        // Cleanup
        try? FileManager.default.removeItem(at: tempDir)
        
        // Write
        try pdfData.write(to: outputURL, options: .atomic)
        progress(1.0)
    }
}
