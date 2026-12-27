import AppKit
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Handwriting, formulas, symbols and difficult text: Apple's on-device language model reads the image
/// (macOS 27, Apple silicon, Apple Intelligence turned on). Runs entirely on the Mac.
/// Without the model, or when it is slow or unsure, the Vision result stays.
enum Transcriber {
    /// Longest wait for the model. Warm, it answers in one to three seconds.
    static let timeout: Double = 8

    /// Loads the model in the background (called when the area selection starts)
    static func prewarm() {
        #if canImport(FoundationModels) && arch(arm64)
        if #available(macOS 27.0, *) {
            let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
            guard model.availability == .available else { return }
            LanguageModelSession(model: model).prewarm()
        }
        #endif
    }

    /// keep: share of Vision's letters and digits the reply must contain (0 = Vision is no guide)
    static func transcribe(_ image: CGImage, keepLineBreaks: Bool, check vision: String, keep: Double) async -> String? {
        #if canImport(FoundationModels) && arch(arm64)
        if #available(macOS 27.0, *) {
            // Race the model against the clock; whichever comes first wins, the other is ignored
            let reply: String? = await withCheckedContinuation { continuation in
                let once = Once(continuation)
                let work = Task { once.resume(await model(image, keepLineBreaks: keepLineBreaks)) }
                Task {
                    try? await Task.sleep(for: .seconds(timeout))
                    work.cancel()
                    once.resume(nil)
                }
            }
            return reply.flatMap { plausible($0, vision: vision, keep: keep) }
        }
        #endif
        return nil
    }

    /// Resumes a continuation exactly once
    private final class Once: @unchecked Sendable {
        private var continuation: CheckedContinuation<String?, Never>?
        private let lock = NSLock()
        init(_ c: CheckedContinuation<String?, Never>) { continuation = c }
        func resume(_ value: String?) {
            lock.lock(); let c = continuation; continuation = nil; lock.unlock()
            c?.resume(returning: value)
        }
    }

    #if canImport(FoundationModels) && arch(arm64)
    @available(macOS 27.0, *)
    static func model(_ image: CGImage, keepLineBreaks: Bool) async -> String? {
        // Transcription only repeats what is already on the screen, so the guardrails for transforming content apply
        let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
        guard model.availability == .available, model.capabilities.contains(.vision) else { return nil }
        let layout = keepLineBreaks
            ? "Keep every line break exactly as in the image."
            : "Join the lines of a paragraph into one line, put each paragraph, heading and list item on its own line."
        let session = LanguageModelSession(model: model, instructions: """
            You transcribe the text in an image exactly as written, in its original language and script, \
            including symbols, math notation and emoji. Do not translate, correct, complete, summarize, \
            describe or explain anything. Output only the text. If there is no text, output nothing. \(layout)
            """)
        do {
            let reply = try await session.respond(options: GenerationOptions(temperature: 0), prompt: {
                Attachment(image)
                "Transcribe all text in this image."
            }).content
            if ProcessInfo.processInfo.environment["YUMMY_DEBUG"] != nil {
                FileHandle.standardError.write("model: \(reply)\n".data(using: .utf8)!)
            }
            return reply
        } catch {
            if ProcessInfo.processInfo.environment["YUMMY_DEBUG"] != nil {
                FileHandle.standardError.write("model error: \(error)\n".data(using: .utf8)!)
            }
            return nil
        }
    }
    #endif

    /// Rejects answers that are not a transcription: explanations, refusals, descriptions in brackets,
    /// far more text than the image holds, and anything that keeps less of Vision's reading than asked
    static func plausible(_ reply: String, vision: String, keep: Double) -> String? {
        var text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = text.split(separator: "\n", omittingEmptySubsequences: false).dropFirst()
                .filter { !$0.hasPrefix("```") }.joined(separator: "\n")
        }
        // Blank lines between paragraphs become single line breaks, as in the Vision layout
        text = text.split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
        guard !text.isEmpty else { return nil }

        // Openings that only an answer about the image has, never a transcription. Kept narrow, so handwriting
        // like "Ich kann morgen nicht" or "Sorry, ich komme später" still counts.
        let lower = text.lowercased(), visionLower = vision.lowercased()
        let meta = ["the image shows", "the image contains", "this image shows", "this image contains", "image of ",
                    "an image of", "a screenshot of", "i'm sorry, but", "i am sorry, but", "i can't read", "i cannot read",
                    "i can't transcribe", "i cannot transcribe", "there is no text", "there is no visible text",
                    "das bild zeigt", "auf dem bild ist", "ich kann den text", "ich kann das bild", "es gibt keinen text",
                    "kein text"]
        if let m = meta.first(where: { lower.hasPrefix($0) }), !visionLower.contains(m) { return nil }
        // "[Image of icons]", "(no text)": a description in brackets. "(Lachen)" or "[1]" stay.
        if let f = text.first, let l = text.last, "[(".contains(f), "])".contains(l),
           !text.dropFirst().contains(where: { "[(".contains($0) }),
           ["image", "text", "icon", "picture", "bild", "symbol", "screenshot"].contains(where: { lower.contains($0) }) { return nil }
        if text.count > vision.count * 3 + 80 { return nil }

        if keep > 0 {
            // The model may restore signs and letters Vision lost, but must keep enough of its reading
            if text.count < vision.count / 2 { return nil }
            if overlap(vision, text) < keep { return nil }
        }
        return text
    }

    /// Share of Vision's letters and digits that also appear in the reply (as a multiset)
    static func overlap(_ vision: String, _ reply: String) -> Double {
        func bag(_ s: String) -> [Character: Int] {
            var b: [Character: Int] = [:]
            for c in s.lowercased() where c.isLetter || c.isNumber { b[c, default: 0] += 1 }
            return b
        }
        let a = bag(vision), b = bag(reply)
        let total = a.values.reduce(0, +)
        guard total > 0 else { return 1 }
        let shared = a.reduce(0) { $0 + min($1.value, b[$1.key] ?? 0) }
        return Double(shared) / Double(total)
    }
}
