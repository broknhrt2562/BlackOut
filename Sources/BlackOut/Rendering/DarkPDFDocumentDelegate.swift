import PDFKit

public class DarkPDFDocumentDelegate: NSObject, PDFDocumentDelegate {
    public func classForPage() -> AnyClass {
        return DarkPDFPage.self
    }
}
