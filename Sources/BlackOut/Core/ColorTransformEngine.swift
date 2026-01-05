import CoreGraphics

import CoreGraphics
import AppKit

public struct ColorTransformEngine {
    public init() {}
    
    /// Applies the theme transformation to the given context and rect.
    /// - Parameters:
    ///   - context: The graphics context.
    ///   - rect: The drawing bounds.
    ///   - theme: The selected application theme.
    public func apply(theme: AppTheme, to context: CGContext, rect: CGRect) {
        context.saveGState()
        
        switch theme {
        case .pureBlack:
            // Standard Inversion: Difference Mode with White
            // White - Color = Inverted
            context.setBlendMode(.difference)
            context.setFillColor(CGColor.white)
            context.fill(rect)
            
        case .darkGray:
            // Soft Inversion: Difference Mode with Light Gray
            // LightGray - Color = Dark Grayish result
            // This preserves the inversion logic but softens the contrast.
            context.setBlendMode(.difference)
            context.setFillColor(CGColor(gray: 0.85, alpha: 1.0))
            context.fill(rect)
            
        case .sepia:
            // Sepia Night:
            // 1. Invert first (Difference with White) -> Black background
            // 2. Apply Sepia Tint overlay
            
            // Step 1: Invert
            context.setBlendMode(.difference)
            context.setFillColor(CGColor.white)
            context.fill(rect)
            
            // Step 2: Tint
            // Sepia is reddish-brown. Since we are now in dark mode (white text on black),
            // we want to tint the white text to be sepia, and the black background to be slightly warm.
            // Using .multiply or .screen?
            // Let's try .sourceAtop or just an overlay with .multiply?
            // Actually, usually "Sepia Dark Mode" means:
            // Background: Very dark brown/black
            // Text: Warm low-intensity white
            
            // Simple approach: Overlay a transparent orange/brown color with .screen or .overlay
            context.setBlendMode(.overlay)
            context.setFillColor(CGColor(red: 0.4, green: 0.25, blue: 0.1, alpha: 0.3))
            context.fill(rect)
            
        case .original:
            // Do nothing. Use original PDF colors (White background usually).
            break
        }
        
        context.restoreGState()
    }
    
    /// Used for specific color transformation logic if needed outside of context drawing.
    public func invert(_ color: CGColor) -> CGColor {
        guard let comps = color.components else { return color }
        let alpha = color.alpha
        let count = color.numberOfComponents - 1
        var newComps = [CGFloat]()
        for i in 0..<count {
            newComps.append(1.0 - comps[i])
        }
        newComps.append(alpha)
        return CGColor(colorSpace: color.colorSpace ?? CGColorSpaceCreateDeviceRGB(), components: newComps) ?? color
    }
}
