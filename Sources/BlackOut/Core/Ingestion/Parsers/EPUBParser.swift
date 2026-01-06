import Foundation

class EPUBParser: NSObject, XMLParserDelegate {
    private var rootPath: URL
    private var currentElement = ""
    private var opfPath: String?
    private var manifest: [String: String] = [:] // id -> href
    private var spine: [String] = [] // idrefs
    
    init(rootPath: URL) {
        self.rootPath = rootPath
    }
    
    func parse() throws -> [URL] {
        // 1. Parse container.xml to find OPF
        let containerURL = rootPath.appendingPathComponent("META-INF/container.xml")
        if let data = try? Data(contentsOf: containerURL) {
            let parser = XMLParser(data: data)
            parser.delegate = self
            parser.parse()
        }
        
        guard let opfRelativePath = opfPath else {
            throw NSError(domain: "EPUBParser", code: 1, userInfo: [NSLocalizedDescriptionKey: "OPF file not found"])
        }
        
        let opfURL = rootPath.appendingPathComponent(opfRelativePath)
        let opfBaseURL = opfURL.deletingLastPathComponent()
        
        // Reset state for OPF parsing
        manifest = [:]
        spine = []
        
        // 2. Parse OPF
        if let data = try? Data(contentsOf: opfURL) {
            let parser = XMLParser(data: data)
            parser.delegate = self
            parser.parse()
        }
        
        // 3. Resolve URLs
        return spine.compactMap { id in
            guard let href = manifest[id] else { return nil }
            return opfBaseURL.appendingPathComponent(href)
        }
    }
    
    // XML Delegate
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        currentElement = elementName
        
        if elementName == "rootfile", let path = attributeDict["full-path"] {
            opfPath = path
        }
        
        if elementName == "item", let id = attributeDict["id"], let href = attributeDict["href"] {
            manifest[id] = href
        }
        
        if elementName == "itemref", let idref = attributeDict["idref"] {
            spine.append(idref)
        }
    }
}
