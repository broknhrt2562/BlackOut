import CoreGraphics
import Foundation

class PDFImageSpotter {
    // Stores the locations (matrices) where images are drawn
    private var imageTransforms: [CGAffineTransform] = []
    
    // We pass this context to the C callbacks. Needs to be internal/public for Unmanaged usage in callbacks.
    class Context {
        var currentCTM: CGAffineTransform = .identity
        var stack: [CGAffineTransform] = []
        var imageTransforms: [CGAffineTransform] = []
        var page: CGPDFPage?
    }
    
    func scan(_ page: CGPDFPage) -> [CGAffineTransform] {
        let context = Context()
        context.page = page
        
        // Create the content stream from the page
        let contentStream = CGPDFContentStreamCreateWithPage(page)
        
        // Create operator table
        guard let operatorTable = CGPDFOperatorTableCreate() else {
            CGPDFContentStreamRelease(contentStream)
            return []
        }
        
        // Define callbacks
        // Note: These must be top-level or static functions to map to @convention(c)
        CGPDFOperatorTableSetCallback(operatorTable, "cm", cmCallback)
        CGPDFOperatorTableSetCallback(operatorTable, "q", qCallback)
        CGPDFOperatorTableSetCallback(operatorTable, "Q", QCallback)
        CGPDFOperatorTableSetCallback(operatorTable, "Do", DoCallback)
        
        // Create scanner
        let scanner = CGPDFScannerCreate(contentStream, operatorTable, Unmanaged.passUnretained(context).toOpaque())
        
        // Scan
        CGPDFScannerScan(scanner)
        
        // Cleanup
        CGPDFScannerRelease(scanner)
        CGPDFOperatorTableRelease(operatorTable)
        CGPDFContentStreamRelease(contentStream)
        
        return context.imageTransforms
    }
}

// MARK: - C Callbacks

private func cmCallback(scanner: CGPDFScannerRef, info: UnsafeMutableRawPointer?) {
    guard let info = info else { return }
    let context = Unmanaged<PDFImageSpotter.Context>.fromOpaque(info).takeUnretainedValue()
    
    var a: CGPDFReal = 0, b: CGPDFReal = 0, c: CGPDFReal = 0, d: CGPDFReal = 0, tx: CGPDFReal = 0, ty: CGPDFReal = 0
    if CGPDFScannerPopNumber(scanner, &ty),
       CGPDFScannerPopNumber(scanner, &tx),
       CGPDFScannerPopNumber(scanner, &d),
       CGPDFScannerPopNumber(scanner, &c),
       CGPDFScannerPopNumber(scanner, &b),
       CGPDFScannerPopNumber(scanner, &a) {
        
        let transform = CGAffineTransform(a: CGFloat(a), b: CGFloat(b), c: CGFloat(c), d: CGFloat(d), tx: CGFloat(tx), ty: CGFloat(ty))
        context.currentCTM = transform.concatenating(context.currentCTM)
    }
}

private func qCallback(scanner: CGPDFScannerRef, info: UnsafeMutableRawPointer?) {
    guard let info = info else { return }
    let context = Unmanaged<PDFImageSpotter.Context>.fromOpaque(info).takeUnretainedValue()
    context.stack.append(context.currentCTM)
}

private func QCallback(scanner: CGPDFScannerRef, info: UnsafeMutableRawPointer?) {
    guard let info = info else { return }
    let context = Unmanaged<PDFImageSpotter.Context>.fromOpaque(info).takeUnretainedValue()
    if let last = context.stack.popLast() {
        context.currentCTM = last
    }
}

private func DoCallback(scanner: CGPDFScannerRef, info: UnsafeMutableRawPointer?) {
    guard let info = info else { return }
    let context = Unmanaged<PDFImageSpotter.Context>.fromOpaque(info).takeUnretainedValue()
    
    var name: UnsafePointer<Int8>? = nil
    if CGPDFScannerPopName(scanner, &name), let name = name {
        let nameString = String(cString: name)
        
        // Access Resources -> XObject -> [name] -> Subtype
        guard let page = context.page,
              let dictionary = page.dictionary else { return }
        
        var resources: CGPDFDictionaryRef?
        if CGPDFDictionaryGetDictionary(dictionary, "Resources", &resources), let resources = resources {
            
            var xObjects: CGPDFDictionaryRef?
            if CGPDFDictionaryGetDictionary(resources, "XObject", &xObjects), let xObjects = xObjects {
                
                var stream: CGPDFStreamRef?
                if CGPDFDictionaryGetStream(xObjects, nameString, &stream), let stream = stream {
                    
                    let streamDict: CGPDFDictionaryRef? = CGPDFStreamGetDictionary(stream)
                    if let streamDict = streamDict {
                        var subtype: UnsafePointer<Int8>? = nil
                        if CGPDFDictionaryGetName(streamDict, "Subtype", &subtype), let subtype = subtype {
                            let subtypeString = String(cString: subtype)
                            
                            if subtypeString == "Image" {
                                context.imageTransforms.append(context.currentCTM)
                            }
                        }
                    }
                }
            }
        }
    }
}
