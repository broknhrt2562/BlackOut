import Foundation

class ArchiveHelper {
    static func unzip(source: URL, destination: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-o", "-q", source.path, "-d", destination.path]
        
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        
        try process.run()
        process.waitUntilExit()
        
        if process.terminationStatus != 0 {
            throw NSError(domain: "ArchiveHelper", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "Unzip failed"])
        }
    }
}
