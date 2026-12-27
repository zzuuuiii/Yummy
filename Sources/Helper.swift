import AppKit

/// Runs this executable as a helper process and returns its standard output.
enum Helper {
    static func run(_ arguments: [String], qos: QualityOfService, timeout: TimeInterval) -> Data? {
        guard let executable = Bundle.main.executableURL else { return nil }
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.qualityOfService = qos
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        // A hanging helper must not block the next capture
        let watchdog = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: watchdog)
        // Read before waiting: a large result would otherwise fill the pipe and block the helper
        let data = try? out.fileHandleForReading.readToEnd()
        process.waitUntilExit()
        watchdog.cancel()
        return process.terminationStatus == 0 ? data : nil
    }
}

extension Recognition {
    var json: String {
        let kindName = kind == .text ? "text" : kind == .code ? "code" : "nothing"
        let data = try? JSONSerialization.data(withJSONObject: ["kind": kindName, "string": string])
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    init?(json data: Data) {
        guard let d = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let k = d["kind"], let s = d["string"] else { return nil }
        self.init(kind: k == "text" ? .text : k == "code" ? .code : .nothing, string: s)
    }
}

extension Recognizer {
    /// A small image with a line of text, used to prepare the recognition model in the background
    static func sample() -> CGImage {
        let size = NSSize(width: 420, height: 64)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.white.setFill(); rect.fill()
            ("Yummy 2026" as NSString).draw(at: NSPoint(x: 12, y: 14), withAttributes: [
                .font: NSFont.systemFont(ofSize: 30), .foregroundColor: NSColor.black])
            return true
        }
        var rect = NSRect(origin: .zero, size: size)
        return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)!
    }
}
