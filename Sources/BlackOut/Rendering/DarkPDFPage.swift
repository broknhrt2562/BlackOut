import PDFKit
import CoreGraphics

public class DarkPDFPage: PDFPage {
    private let engine = ColorTransformEngine()
    public var theme: AppTheme = .pureBlack
    
    public override func draw(with box: PDFDisplayBox, to context: CGContext) {
        context.saveGState()
        
        let bounds = self.bounds(for: box)
        
        // Ensure white background first
        context.setFillColor(CGColor.white)
        context.fill(bounds)
        
        super.draw(with: box, to: context) // Draw original content using super
        
        // Apply the theme inversion
        engine.apply(theme: theme, to: context, rect: bounds)
        
        // Restore images by inverting them AGAIN
        guard let pageRef = self.pageRef else { 
            context.restoreGState()
            return 
        }
        
        let spotter = PDFImageSpotter()
        let imageTransforms = spotter.scan(pageRef)
        
        for transform in imageTransforms {
            context.saveGState()
            context.concatenate(transform)
            engine.apply(theme: theme, to: context, rect: CGRect(x: 0, y: 0, width: 1, height: 1))
            context.restoreGState()
        }
        
        context.restoreGState()
    }
}
