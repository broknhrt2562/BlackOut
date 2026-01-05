import SwiftUI
import PDFKit

struct PDFPreviewView: NSViewRepresentable {
    let document: PDFDocument
    @Binding var currentPageIndex: Int
    @Binding var scaleFactor: CGFloat
    
    func makeNSView(context: Context) -> PDFView {
        let pdfView = CustomPDFView()
        pdfView.document = document
        pdfView.autoScales = true
        pdfView.minScaleFactor = 0.5
        pdfView.maxScaleFactor = 5.0
        pdfView.backgroundColor = .gray
        
        // Restore initial page and scale
        if let page = document.page(at: currentPageIndex) {
             pdfView.go(to: page)
        }
        
        NotificationCenter.default.addObserver(context.coordinator,
                                               selector: #selector(Coordinator.handlePageChange(_:)),
                                               name: .PDFViewPageChanged,
                                               object: pdfView)
                                               
         NotificationCenter.default.addObserver(context.coordinator,
                                                selector: #selector(Coordinator.handleScaleChange(_:)),
                                                name: .PDFViewScaleChanged,
                                                object: pdfView)
                                                
        NotificationCenter.default.removeObserver(pdfView, name: NSNotification.Name("TriggerHighlight"), object: nil)                                        
        NotificationCenter.default.addObserver(pdfView, 
                                               selector: #selector(CustomPDFView.handleHighlightNotification(_:)), 
                                               name: NSNotification.Name("TriggerHighlight"), 
                                               object: nil)
        NotificationCenter.default.addObserver(pdfView,
                                               selector: #selector(CustomPDFView.handleHighlightCommand(_:)),
                                               name: .highlightSelection,
                                               object: nil)
                                               
        return pdfView
    }
    
    func updateNSView(_ pdfView: PDFView, context: Context) {
        if pdfView.document !== document {
            pdfView.document = document
        }
        
        // Page Sync
        if let currentPage = pdfView.currentPage,
           document.index(for: currentPage) != currentPageIndex {
            if let targetPage = document.page(at: currentPageIndex) {
                pdfView.go(to: targetPage)
            }
        }
        
        // Scale Sync (External -> Internal)
        if abs(pdfView.scaleFactor - scaleFactor) > 0.1 {
             pdfView.scaleFactor = scaleFactor
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject {
        var parent: PDFPreviewView
        
        init(_ parent: PDFPreviewView) {
            self.parent = parent
        }
        
        @objc func handlePageChange(_ notification: Notification) {
            guard let pdfView = notification.object as? PDFView,
                  let currentPage = pdfView.currentPage,
                  let document = pdfView.document else { return }
            
            let index = document.index(for: currentPage)
            if index != parent.currentPageIndex {
                DispatchQueue.main.async {
                    self.parent.currentPageIndex = index
                }
            }
        }
        
        @objc func handleScaleChange(_ notification: Notification) {
             guard let pdfView = notification.object as? PDFView else { return }
             if abs(pdfView.scaleFactor - parent.scaleFactor) > 0.05 {
                 DispatchQueue.main.async {
                     self.parent.scaleFactor = pdfView.scaleFactor
                 }
             }
        }
    }
}

class CustomPDFView: PDFView {
    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        
        // Add Highlight Options if text is selected
        if let _ = self.currentSelection {
            let userMenu = NSMenu(title: "Context Menu")
            
            // Highlight Submenu
            let highlightMenu = NSMenu(title: "Highlight")
            let colors: [(String, NSColor)] = [
                ("Yellow", .yellow),
                ("Green", .green),
                ("Blue", .cyan),
                ("Pink", .magenta),
                ("Purple", .systemPurple)
            ]
            
            for (name, color) in colors {
                let item = NSMenuItem(title: name, action: #selector(highlightSelection(_:)), keyEquivalent: "")
                item.representedObject = color
                highlightMenu.addItem(item)
            }
            
            let highlightItem = NSMenuItem(title: "Highlight", action: nil, keyEquivalent: "")
            highlightItem.submenu = highlightMenu
            userMenu.addItem(highlightItem)
            
            let noteItem = NSMenuItem(title: "Add Note to Selection", action: #selector(addNoteToSelection(_:)), keyEquivalent: "")
            userMenu.addItem(noteItem)
            
            userMenu.addItem(NSMenuItem.separator())
            
            // Append original items
            for item in menu.items {
                userMenu.addItem(item.copy() as! NSMenuItem)
            }
            return userMenu
        }
        
        return menu
    }
    
    @objc func highlightSelection(_ sender: NSMenuItem) {
        guard let color = sender.representedObject as? NSColor,
              let selection = self.currentSelection,
              let page = selection.pages.first else { return }
        
        let bounds = selection.bounds(for: page)
        let annotation = PDFAnnotation(bounds: bounds, forType: .highlight, withProperties: nil)
        annotation.color = color
        page.addAnnotation(annotation)
        
        // Notify change
        NotificationCenter.default.post(name: NSNotification.Name("HighlightsChanged"), object: nil)
        self.clearSelection() 
    }
    
    @objc func addNoteToSelection(_ sender: NSMenuItem) {
        guard let selection = self.currentSelection,
              let page = selection.pages.first else { return }
        
        let bounds = selection.bounds(for: page)
        
        // Add Highlight first
        let annotation = PDFAnnotation(bounds: bounds, forType: .highlight, withProperties: nil)
        annotation.color = .yellow
        page.addAnnotation(annotation)
        
        // Ask used for note content
        promptForNote { content in
            guard let content = content else { return }
            annotation.contents = content
            
            // Optional: Add a popup
            let popup = PDFAnnotation(bounds: CGRect(x: bounds.origin.x, y: bounds.origin.y + 20, width: 200, height: 100), forType: .popup, withProperties: nil)
            popup.contents = content
            page.addAnnotation(popup)
            annotation.popup = popup
            
            NotificationCenter.default.post(name: NSNotification.Name("HighlightsChanged"), object: nil)
        }
    }
    
    private func promptForNote(completion: @escaping (String?) -> Void) {
        let alert = NSAlert()
        alert.messageText = "Add Note"
        alert.informativeText = "Enter your note for this highlight:"
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")
        
        let inputField = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        alert.accessoryView = inputField
        
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            completion(inputField.stringValue)
        } else {
            completion(nil)
        }
    }
    
    @objc func handleHighlightNotification(_ notification: Notification) {
        guard let color = notification.object as? NSColor else { return }
        performHighlight(color: color)
    }
    
    @objc func handleHighlightCommand(_ notification: Notification) {
        // Default to yellow if triggered by shortcut without specific color
        performHighlight(color: .yellow)
    }
    
    private func performHighlight(color: NSColor) {
        if let selection = self.currentSelection, let page = selection.pages.first {
            let bounds = selection.bounds(for: page)
            let annotation = PDFAnnotation(bounds: bounds, forType: .highlight, withProperties: nil)
            annotation.color = color
            page.addAnnotation(annotation)
            
            NotificationCenter.default.post(name: NSNotification.Name("HighlightsChanged"), object: nil)
            self.clearSelection()
        }
    }
}
