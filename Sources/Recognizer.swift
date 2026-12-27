import AppKit
import Vision

/// What was found in an image
struct Recognition {
    enum Kind { case text, code, nothing }
    var kind: Kind
    var string: String
}

/// On-device text and barcode recognition (Vision) plus layout reconstruction:
/// rows, table cells (tab separated), paragraphs, list items and hyphenation.
enum Recognizer {

    /// Languages for the text request: the user's preferred languages that Vision supports, plus English.
    /// Fixed languages are several times faster than automatic detection and just as accurate.
    static let languages: [String] = {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        let supported = (try? request.supportedRecognitionLanguages()) ?? ["en-US"]
        var result: [String] = []
        for preferred in Locale.preferredLanguages {
            let code = String(preferred.prefix(while: { $0 != "-" && $0 != "_" }))
            let match = supported.first(where: { $0 == preferred })
                ?? supported.first(where: { $0.hasPrefix(code + "-") || $0 == code })
            if let match, !result.contains(match) { result.append(match) }
        }
        if !result.contains(where: { $0.hasPrefix("en") }) { result.append("en-US") }
        return result
    }()

    /// Fast path: Vision text, codes and a scene classification in one pass (about 0.1 s).
    /// Handwriting, formulas, symbols, garbled or unsure text go to Apple's on-device model where available.
    /// garbled: most words of the Vision text are not words (checked by the caller on the main thread).
    static func recognize(_ image: CGImage, keepLineBreaks: Bool, first: Pass, garbled: Bool) async -> Recognition {
        if first.recognition.kind == .code { return first.recognition }
        let vision = first.recognition.string
        let empty = vision.isEmpty
        // Vision reads a formula but loses ∫, π, superscripts and arrows
        let formula = looksLikeFormula(vision)
        let handwriting = first.handwriting >= 0.25
        // A table keeps its columns only with Vision's layout, so unsure table text stays with Vision
        let unsure = !empty && first.confidence < 0.8 && !vision.contains("\t")
        // Where Vision found nothing, only clear handwriting goes to the model. An empty selection, lines or
        // icons would otherwise come back as invented characters.
        // Vision read nothing although it sees at least three character shapes: script fonts, symbols, emoji.
        // The model may read them, held to the number of shapes (below).
        let shapesOnly = empty && first.characters >= 3
        let needsModel = (handwriting && (!empty || first.handwriting >= 0.5)) || unsure || formula || garbled || shapesOnly
            || ProcessInfo.processInfo.environment["YUMMY_FORCE_MODEL"] != nil
        if ProcessInfo.processInfo.environment["YUMMY_DEBUG"] != nil {
            FileHandle.standardError.write("handwriting \(first.handwriting) confidence \(first.confidence) characters \(first.characters) room \(Int(first.room)) formula \(formula) garbled \(garbled) model \(needsModel)\n".data(using: .utf8)!)
        }
        // Printed text that Vision "reads" without seeing a single character shape is a line cut in half at the
        // edge of the selection: guessing it would only produce look-alike words
        if !empty && !handwriting && first.characters == 0 {
            return Recognition(kind: .nothing, string: "")
        }
        // Text in another script (Japanese, Arabic, Korean …): Vision with the user's languages reads little or
        // nothing of it, although it sees the character shapes. A second pass with language detection reads it.
        // Kept only if it is sure and not longer than the shapes allow, so icons do not turn into characters.
        if !formula, let other = otherScript(image, keepLineBreaks: keepLineBreaks, first: first) { return other }
        guard needsModel, first.characters > 0 || !empty else { return first.recognition }
        // How much of Vision's reading the model has to keep: nothing where Vision is lost, a lot where it was close
        let keep = handwriting ? 0 : garbled ? 0.4 : 0.6
        if let better = await Transcriber.transcribe(image, keepLineBreaks: keepLineBreaks, check: vision, keep: keep),
           fits(better, characters: first.characters, room: first.room, vision: vision, handwriting: handwriting) {
            // Only shapes to go by: the reply must match their number closely, in both directions
            if shapesOnly && !handwriting {
                let n = Double(better.filter { !$0.isWhitespace }.count), c = Double(first.characters)
                guard n >= c * 0.5, n <= c * 1.25 + 2 else { return first.recognition }
            }
            return Recognition(kind: .text, string: better)
        }
        // Without the model: unsure text may be in a script outside the preferred languages.
        if !empty && first.confidence < 0.8 {
            let second = visionPass(image, keepLineBreaks: keepLineBreaks, detectLanguage: true)
            if second.confidence > first.confidence { return second.recognition }
        }
        return first.recognition
    }

    /// The second pass with language detection, nil if the first one read enough or this one is not sure
    static func otherScript(_ image: CGImage, keepLineBreaks: Bool, first: Pass) -> Recognition? {
        guard first.recognition.kind != .code, first.handwriting < 0.25, first.characters >= 3 else { return nil }
        let read = first.recognition.string.filter { !$0.isWhitespace }.count
        guard Double(read) < Double(first.characters) * 0.6 else { return nil }
        let second = visionPass(image, keepLineBreaks: keepLineBreaks, detectLanguage: true)
        let found = second.recognition.string.filter { !$0.isWhitespace }.count
        guard second.confidence >= 0.6, found >= 2, found > read,
              Double(found) <= Double(first.characters) * 1.25 + 2 else { return nil }
        if ProcessInfo.processInfo.environment["YUMMY_DEBUG"] != nil {
            FileHandle.standardError.write("detected language pass: \(found) characters\n".data(using: .utf8)!)
        }
        return second.recognition
    }

    /// The model's text may not be longer than what Vision sees in the image: the character shapes it finds,
    /// the room in its text areas, or the length of its own reading. Rejects lines turned into
    /// "_____", text completed beyond a cut edge, and anything made up.
    static func fits(_ reply: String, characters: Int, room: Double, vision: String, handwriting: Bool) -> Bool {
        let visible = reply.filter { !$0.isWhitespace }
        let read = vision.filter { !$0.isWhitespace }.count
        // Vision skips whole lines of handwriting it cannot read, so there its reading counts more loosely
        let fromReading = read > 0 ? Double(read) * (handwriting ? 1.6 : 1.3) + (handwriting ? 20 : 4) : 0
        let limit = max(Double(characters) * 1.25 + 2, fromReading, room * 1.15)
        guard !visible.isEmpty, Double(visible.count) <= limit else { return false }
        // The same sign over and over is a line or a pattern, not text
        if let most = Dictionary(grouping: visible, by: { $0 }).values.map(\.count).max(),
           visible.count >= 6, Double(most) / Double(visible.count) > 0.5 { return false }
        return true
    }

    /// Short text where most words are not in the dictionary: Vision was sure but read a stylized
    /// or handwritten font wrong. Code, addresses and numbers are left out, they are rarely dictionary words.
    @MainActor static func looksGarbled(_ text: String) -> Bool {
        guard !text.isEmpty, text.count <= 300 else { return false }
        if text.contains("://") || text.contains("@") || text.contains(where: { "{};<>=_\\/".contains($0) }) { return false }
        let words = text.split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 2 }
        guard words.count >= 2 else { return false }
        // A word counts as wrong only if none of the user's languages knows it
        let checker = NSSpellChecker.shared
        let available = Set(checker.availableLanguages)
        let langs = languages.map { String($0.prefix(2)) }.filter { available.contains($0) }
        guard !langs.isEmpty else { return false }
        let wrong = words.filter { w in
            langs.allSatisfy { checker.checkSpelling(of: w, startingAt: 0, language: $0, wrap: false,
                                                     inSpellDocumentWithTag: 0, wordCount: nil).location != NSNotFound }
        }
        return Double(wrong.count) / Double(words.count) >= 0.4
    }

    /// A short line of digits and operators with "=" or "^": Vision reads the letters but loses the math signs
    static func looksLikeFormula(_ text: String) -> Bool {
        guard !text.isEmpty, text.count <= 160, text.contains("=") || text.contains("^") else { return false }
        // Links, addresses and query strings have "=" too
        if text.contains("://") || text.contains("@") || text.contains("&") || text.contains("?") { return false }
        let visible = text.filter { !$0.isWhitespace }
        let math = visible.filter { $0.isNumber || "=+-−×÷*/^<>≤≥()[]{}|".contains($0) }
        return Double(math.count) / Double(max(1, visible.count)) >= 0.3
    }

    /// For the command line helper (main thread, no async context)
    @MainActor static func recognizeWaiting(_ image: CGImage, keepLineBreaks: Bool) -> Recognition {
        let first = visionPass(image, keepLineBreaks: keepLineBreaks)
        let garbled = first.recognition.kind == .text && looksGarbled(first.recognition.string)
        nonisolated(unsafe) var result = first.recognition
        let done = DispatchSemaphore(value: 0)
        Task.detached(priority: .userInitiated) {
            result = await recognize(image, keepLineBreaks: keepLineBreaks, first: first, garbled: garbled)
            done.signal()
        }
        done.wait()
        return result
    }

    /// characters: how many character shapes Vision sees in the image, read or not. The model may never
    /// return more text than that; it is the guard against invented text.
    struct Pass { var recognition: Recognition; var handwriting: Float; var confidence: Float; var characters: Int = 0; var room: Double = 0 }

    static func visionPass(_ image: CGImage, keepLineBreaks: Bool, detectLanguage: Bool = false) -> Pass {
        let image = upscaledIfSmall(image)
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.usesLanguageCorrection = true
        // The preferred languages keep umlauts and accents exact; automatic detection is the fallback
        // for other scripts (Japanese, Cyrillic) when the result is unsure.
        text.recognitionLanguages = languages
        text.automaticallyDetectsLanguage = detectLanguage
        let codes = VNDetectBarcodesRequest()
        // 2D codes only: lines and stripes in a screenshot are sometimes taken for 1D barcodes
        codes.symbologies = [.qr, .microQR, .aztec, .dataMatrix, .pdf417]
        let scene = VNClassifyImageRequest()
        let shapes = VNDetectTextRectanglesRequest()
        shapes.reportCharacterBoxes = true

        // Reading the text takes longest, the rest runs at the same time
        let work: [[VNRequest]] = [[text], [codes, scene, shapes]]
        var done = [false, false]
        done.withUnsafeMutableBufferPointer { done in
            let done = done
            DispatchQueue.concurrentPerform(iterations: work.count) { i in
                done[i] = (try? VNImageRequestHandler(cgImage: image, options: [:]).perform(work[i])) != nil
            }
        }
        guard done.allSatisfy({ $0 }) else {
            return Pass(recognition: Recognition(kind: .nothing, string: ""), handwriting: 0, confidence: 0)
        }
        let handwriting = (scene.results ?? []).first(where: { $0.identifier == "handwriting" })?.confidence ?? 0
        // Character shapes Vision sees, and how many characters fit into its text areas (a line of height h
        // holds about one character per half h of width). Joined handwriting has few separate shapes.
        let boxes = shapes.results ?? []
        let shapeCount = boxes.reduce(0) { $0 + ($1.characterBoxes?.count ?? 0) }
        let room = boxes.reduce(0.0) { sum, b in
            let h = b.boundingBox.height * CGFloat(image.height), w = b.boundingBox.width * CGFloat(image.width)
            return sum + (h > 0 ? Double(w / (0.45 * h)) : 0)
        }

        let width = CGFloat(image.width), height = CGFloat(image.height)
        var weighted: Float = 0, characters = 0
        var lines: [Line] = (text.results ?? []).compactMap { o in
            o.topCandidates(1).first.map { Line(text: $0.string, confidence: $0.confidence, box: o.boundingBox) }
        }
        // A line cut in half at the edge can make Vision drop the whole block, including the lines that are
        // fully visible. Then read each text area Vision sees on its own; a cut line is not one of them.
        // (Not for a busy picture with dozens of shapes: each area costs a full recognition.)
        if lines.isEmpty, !boxes.isEmpty, boxes.count <= 24 {
            lines = boxes.flatMap { readArea($0.boundingBox, in: image, detectLanguage: detectLanguage) }
        }
        let pieces: [Piece] = lines.compactMap { c in
            let s = c.text.trimmingCharacters(in: .whitespaces)
            guard !s.isEmpty else { return nil }
            // Borders, separators and underlines that Vision takes for "|", "—" or "..." without being sure
            if c.confidence < 0.6, s.allSatisfy({ "|¦/\\-–—_=~·•.:,'`\"()[]".contains($0) }) { return nil }
            weighted += c.confidence * Float(s.count); characters += s.count
            let b = c.box
            // Vision: normalized, origin bottom left. Here: pixels, origin top left.
            return Piece(text: s, rect: CGRect(x: b.minX * width, y: (1 - b.maxY) * height,
                                               width: b.width * width, height: b.height * height))
        }
        var string = layout(pieces, keepLineBreaks: keepLineBreaks)
        // Code: Vision's language correction turns "->" into ">" and "greet(" into "greet (", and joining lines
        // into paragraphs loses the indentation. Read again without correction and keep lines and indentation.
        if looksLikeCode(pieces.map(\.text)) {
            let plain = VNRecognizeTextRequest()
            plain.recognitionLevel = .accurate
            plain.usesLanguageCorrection = false
            plain.recognitionLanguages = languages
            try? VNImageRequestHandler(cgImage: image, options: [:]).perform([plain])
            let raw: [Piece] = (plain.results ?? []).compactMap { o in
                guard let c = o.topCandidates(1).first else { return nil }
                let t = c.string.trimmingCharacters(in: .whitespaces)
                let b = o.boundingBox
                return t.isEmpty ? nil : Piece(text: t, rect: CGRect(x: b.minX * width, y: (1 - b.maxY) * height,
                                                                     width: b.width * width, height: b.height * height))
            }
            string = codeLayout(raw.count >= pieces.count ? raw : pieces)
        }
        // Lines Vision read (rightly or not) also show where text is; for joined handwriting this is the better measure
        let readRoom = pieces.reduce(0.0) { $0 + ($1.rect.height > 0 ? Double($1.rect.width / (0.45 * $1.rect.height)) : 0) }
        let confidence = characters > 0 ? weighted / Float(characters) : 0

        let found = (codes.results ?? []).compactMap { c -> (String, CGFloat)? in
            guard let p = c.payloadStringValue, !p.isEmpty else { return nil }
            return (p, c.boundingBox.width * c.boundingBox.height)
        }
        if !found.isEmpty {
            // A code wins if it dominates the area or there is hardly any text besides it
            let area = found.map(\.1).reduce(0, +)
            if string.count < 40 || area > 0.2 {
                var seen = Set<String>()
                let payloads = found.map(\.0).filter { seen.insert($0).inserted }
                return Pass(recognition: Recognition(kind: .code, string: payloads.joined(separator: "\n")),
                            handwriting: handwriting, confidence: 1, characters: shapeCount, room: max(room, readRoom))
            }
        }
        return Pass(recognition: Recognition(kind: string.isEmpty ? .nothing : .text, string: string),
                    handwriting: handwriting, confidence: confidence, characters: shapeCount, room: max(room, readRoom))
    }

    /// Vision text of one area of the image, with a margin, mapped back to coordinates of the whole image
    struct Line { var text: String; var confidence: Float; var box: CGRect }

    static func readArea(_ box: CGRect, in image: CGImage, detectLanguage: Bool) -> [Line] {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let pad = box.height * h * 0.35
        let px = CGRect(x: box.minX * w - pad, y: (1 - box.maxY) * h - pad,
                        width: box.width * w + 2 * pad, height: box.height * h + 2 * pad)
            .integral.intersection(CGRect(x: 0, y: 0, width: w, height: h))
        guard px.width >= 8, px.height >= 8, let crop = image.cropping(to: px) else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = languages
        request.automaticallyDetectsLanguage = detectLanguage
        try? VNImageRequestHandler(cgImage: crop, options: [:]).perform([request])
        // Only sure readings: an icon or a stray shape must not turn into characters
        return (request.results ?? []).compactMap { o in
            guard let c = o.topCandidates(1).first, c.confidence >= 0.5 else { return nil }
            let b = o.boundingBox   // normalized to the crop, origin bottom left
            let r = CGRect(x: (px.minX + b.minX * px.width) / w, y: 1 - (px.minY + (1 - b.minY) * px.height) / h,
                           width: b.width * px.width / w, height: b.height * px.height / h)
            return Line(text: c.string, confidence: c.confidence, box: r)
        }
    }

    /// Small captures (one word, a line on a non-Retina screen) are recognized more reliably when enlarged
    static func upscaledIfSmall(_ image: CGImage) -> CGImage {
        let shortSide = min(image.width, image.height)
        guard shortSide < 160, image.width * image.height < 4_000_000 else { return image }
        let scale = shortSide < 60 ? 3 : 2
        // A single line cut tight: a margin in the colour of the selection's edge helps Vision
        // read letters that touch the border (only there; around emoji and symbols it causes stray characters)
        let pad = shortSide < 60 ? 12 : 0
        let w = image.width * scale + 2 * pad, h = image.height * scale + 2 * pad
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        ctx.setFillColor(edgeColor(image)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: pad, y: pad, width: image.width * scale, height: image.height * scale))
        return ctx.makeImage() ?? image
    }

    /// Average colour of the outer ring of the image (drawn at 8 × 8)
    static func edgeColor(_ image: CGImage) -> CGColor {
        var px = [UInt8](repeating: 0, count: 8 * 8 * 4)
        guard let ctx = CGContext(data: &px, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 32,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return CGColor(gray: 1, alpha: 1) }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 8, height: 8))
        var sum = [0, 0, 0], n = 0
        for y in 0..<8 { for x in 0..<8 where x == 0 || y == 0 || x == 7 || y == 7 {
            let i = (y * 8 + x) * 4
            sum[0] += Int(px[i]); sum[1] += Int(px[i + 1]); sum[2] += Int(px[i + 2]); n += 1
        } }
        return CGColor(red: CGFloat(sum[0]) / CGFloat(n * 255), green: CGFloat(sum[1]) / CGFloat(n * 255),
                       blue: CGFloat(sum[2]) / CGFloat(n * 255), alpha: 1)
    }

    // MARK: Layout

    struct Piece { var text: String; var rect: CGRect }

    struct Row {
        var pieces: [Piece]
        var rect: CGRect
        var isTable: Bool = false
        var text: String = ""
    }

    static func layout(_ input: [Piece], keepLineBreaks: Bool) -> String {
        guard !input.isEmpty else { return "" }

        // 1. Rows: pieces that overlap vertically by at least half of the smaller height
        var rows: [Row] = []
        for p in input.sorted(by: { $0.rect.midY < $1.rect.midY }) {
            if let i = rows.indices.last(where: { overlap(rows[$0].rect, p.rect) }) {
                rows[i].pieces.append(p); rows[i].rect = rows[i].rect.union(p.rect)
            } else {
                rows.append(Row(pieces: [p], rect: p.rect))
            }
        }

        // 2. Table rows. Vision already merges normal word spacing, so separate pieces in one row
        //    are cells or columns: rows with three or more pieces or a wide gap, and their neighbours.
        func gaps(_ r: Row) -> [CGFloat] { zip(r.pieces, r.pieces.dropFirst()).map { $1.rect.minX - $0.rect.maxX } }
        func height(_ r: Row) -> CGFloat { r.pieces.map(\.rect.height).sorted()[r.pieces.count / 2] }
        for i in rows.indices {
            rows[i].pieces.sort { $0.rect.minX < $1.rect.minX }
            rows[i].isTable = rows[i].pieces.count >= 3 || (gaps(rows[i]).max() ?? 0) > height(rows[i])
        }
        var changed = true
        while changed {
            changed = false
            for i in rows.indices where !rows[i].isTable && rows[i].pieces.count >= 2 {
                if (i > 0 && rows[i - 1].isTable) || (i + 1 < rows.count && rows[i + 1].isTable) {
                    rows[i].isTable = true; changed = true
                }
            }
        }

        // 3. Text of each row: tabs between cells, so tables paste into Numbers or Excel
        for i in rows.indices {
            let r = rows[i], h = height(r)
            var s = r.pieces[0].text
            for (gap, b) in zip(gaps(r), r.pieces.dropFirst()) {
                s += r.isTable && gap > h * 0.25 ? "\t" : joiner(s, b.text)
                s += b.text
            }
            rows[i].text = s
        }

        if keepLineBreaks { return rows.map(\.text).joined(separator: "\n") }

        // 4. Paragraphs: join rows unless something indicates a new block
        var out = rows[0].text
        var blockWidth = rows[0].rect.width
        for (prev, row) in zip(rows, rows.dropFirst()) {
            let h = min(prev.rect.height, row.rect.height)
            let gap = row.rect.minY - prev.rect.maxY
            let sizeChange = abs(prev.rect.height - row.rect.height) / max(prev.rect.height, row.rect.height)
            let prevEndsEarly = prev.rect.width < blockWidth * 0.75 && endsSentence(prev.text)
            let newBlock = prev.isTable || row.isTable
                || gap > h * 0.75
                // The box follows the letters: a line without g, p or capitals is lower in the same font. A line that
                // starts in lower case goes on with the sentence and is hardly ever new text in another size.
                || sizeChange > (row.text.first!.isLowercase ? 0.5 : 0.3)
                || abs(row.rect.minX - prev.rect.minX) > h * 1.5
                || (startsListItem(row.text) && !continuesWithDate(prev, row))
                || (isLink(prev.text) && isLink(row.text))
                || prevEndsEarly
            if newBlock {
                out += "\n" + row.text
                blockWidth = row.rect.width
            } else {
                out = joinLines(out, row.text)
                blockWidth = max(blockWidth, row.rect.width)
            }
        }
        return out
    }

    /// Most lines look like source code: braces or semicolons at the end, arrows, comparisons, comments
    static func looksLikeCode(_ lines: [String]) -> Bool {
        guard lines.count >= 2 else { return false }
        let marks = ["->", "=>", "==", "!=", ":=", "//", "/*", "#include", "</", "/>", "();", "){", ") {"]
        let code = lines.filter { l in
            if let c = l.last, "{};".contains(c) { return true }
            if l == "}" || l.hasPrefix("} ") { return true }
            // A list of addresses keeps its lines too, but a link within a sentence does not make it code
            if isLink(l) { return true }
            let l = l.replacingOccurrences(of: "://", with: "")
            return marks.contains(where: { l.contains($0) })
        }
        return Double(code.count) / Double(lines.count) >= 0.5
    }

    /// Code keeps its lines, and its indentation from the left edge measured in character widths
    static func codeLayout(_ pieces: [Piece]) -> String {
        guard !pieces.isEmpty else { return "" }
        var rows: [Row] = []
        for p in pieces.sorted(by: { $0.rect.midY < $1.rect.midY }) {
            if let i = rows.indices.last(where: { overlap(rows[$0].rect, p.rect) }) {
                rows[i].pieces.append(p); rows[i].rect = rows[i].rect.union(p.rect)
            } else {
                rows.append(Row(pieces: [p], rect: p.rect))
            }
        }
        let widths = pieces.filter { $0.text.count >= 4 }.map { $0.rect.width / CGFloat($0.text.count) }.sorted()
        let charWidth = widths.isEmpty ? 0 : widths[widths.count / 2]
        let left = rows.map(\.rect.minX).min() ?? 0
        return rows.map { r in
            let text = r.pieces.sorted { $0.rect.minX < $1.rect.minX }.map(\.text).joined(separator: " ")
            let indent = charWidth > 0 ? Int(((r.rect.minX - left) / charWidth).rounded()) : 0
            return String(repeating: " ", count: min(max(indent, 0), 40)) + text
        }.joined(separator: "\n")
    }

    static func overlap(_ a: CGRect, _ b: CGRect) -> Bool {
        let shared = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        return shared > min(a.height, b.height) * 0.5
    }

    /// Space between two pieces of a row, none between CJK characters
    static func joiner(_ left: String, _ right: String) -> String {
        guard let l = left.last, let r = right.first else { return "" }
        return isCJK(l) || isCJK(r) ? "" : " "
    }

    /// Joins two lines of one paragraph and removes the hyphenation at the line end
    static func joinLines(_ text: String, _ next: String) -> String {
        var text = text
        let chars = Array(text.suffix(2))
        if chars.count == 2, chars[1] == "-" || chars[1] == "\u{00AD}", chars[0].isLetter, let first = next.first {
            // "Ein-" + "und Ausgang": the hyphen stands for the missing word
            let word = next.prefix { !$0.isWhitespace }
            if ["und", "oder", "sowie", "bzw.", "and", "or"].contains(word) { return text + " " + next }
            if first.isLowercase { text.removeLast() }   // "Schutz-" + "gebiete" → "Schutzgebiete"
            return text + next                            // "Nord-" + "Süd" → "Nord-Süd"
        }
        return text + joiner(text, next) + next
    }

    static func endsSentence(_ s: String) -> Bool {
        guard let c = s.last else { return false }
        return ".!?:;。！？".contains(c)
    }

    static func startsListItem(_ s: String) -> Bool {
        if let c = s.first, "•◦▪︎●○■□–—*·".contains(c) { return true }
        if s.hasPrefix("- ") { return true }
        // "1." "2)" "a)" at the start
        let head = s.prefix(4)
        if let end = head.firstIndex(where: { $0 == "." || $0 == ")" }), end > head.startIndex {
            let marker = head[head.startIndex..<end]
            let after = s.index(after: end)
            let spaced = after < s.endIndex && s[after] == " "
            if spaced, marker.count == 1, marker.first!.isLetter, s[end] == "." {
                // "z. B.", "d. h.", "u. a.": an abbreviation, not item z
                let rest = s[s.index(after: after)...].prefix(2)
                if rest.count == 2, rest.first!.isLetter, rest.last == "." { return false }
            }
            return spaced && (marker.allSatisfy(\.isNumber) || (marker.count == 1 && marker.first!.isLetter))
        }
        return false
    }

    /// "… am" + "3. Mai um acht": a full line in the middle of a sentence, and the number is a day
    static func continuesWithDate(_ prev: Row, _ row: Row) -> Bool {
        let words = row.text.split(separator: " ", maxSplits: 2)
        guard words.count >= 2, words[0].last == ".", words[0].dropLast().allSatisfy(\.isNumber) else { return false }
        let month = words[1].trimmingCharacters(in: .punctuationCharacters)
        return months.contains(month) && !endsSentence(prev.text) && !startsListItem(prev.text)
            && prev.rect.width >= row.rect.width * 0.9 && leadsToDate(prev.text)
    }

    /// "Wir treffen uns am", "vom 3. bis", "am Montag," lead to a date, a heading above a list of dates does not
    private static func leadsToDate(_ s: String) -> Bool {
        if s.last == "," { return true }
        let last = s.split(whereSeparator: \.isWhitespace).last.map { $0.lowercased() } ?? ""
        return ["am", "vom", "bis", "ab", "seit", "zum", "der", "den", "dem", "des", "und", "oder", "dieser", "diesem", "diesen",
                "nächsten", "kommenden", "vergangenen", "letzten"].contains(last)
    }

    private static let months: Set<String> = ["Januar", "Jänner", "Februar", "März", "April", "Mai", "Juni", "Juli", "August",
        "September", "Oktober", "November", "Dezember", "Jan", "Feb", "Apr", "Jun", "Jul", "Aug", "Sep", "Sept", "Okt", "Nov", "Dez"]

    /// The whole line is one address
    static func isLink(_ s: String) -> Bool { s.contains("://") && !s.contains(where: \.isWhitespace) }

    /// Scripts without spaces between words (Korean has them)
    static func isCJK(_ c: Character) -> Bool {
        guard let v = c.unicodeScalars.first?.value else { return false }
        return (0x3040...0x30FF).contains(v) || (0x3400...0x9FFF).contains(v)
            || (0xF900...0xFAFF).contains(v) || (0xFF00...0xFFEF).contains(v)
    }

    // MARK: Loading

    /// A page of a PDF, rendered at about 200 dpi (ImageIO would give 72 dpi, too small to read well)
    static func pdfPage(_ doc: CGPDFDocument, number n: Int) -> CGImage? {
        guard let page = doc.page(at: n) else { return nil }
        let box = page.getBoxRect(.cropBox)
        guard box.width > 0, box.height > 0 else { return nil }
        // Pages turned in the document (scans often are) are read the way they are shown
        let angle = ((Int(page.rotationAngle) % 360) + 360) % 360
        let turned = angle == 90 || angle == 270
        let pw = turned ? box.height : box.width, ph = turned ? box.width : box.height
        let scale = min(200.0 / 72.0, 4096 / max(box.width, box.height))
        let w = Int(pw * scale), h = Int(ph * scale)
        guard w > 0, h > 0, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                               space: CGColorSpaceCreateDeviceRGB(),
                                               bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: pw / 2, y: ph / 2)
        ctx.rotate(by: -CGFloat(angle) * .pi / 180)
        ctx.translateBy(x: -box.width / 2 - box.minX, y: -box.height / 2 - box.minY)
        ctx.drawPDFPage(page)
        return ctx.makeImage()
    }

    /// A very long image (screenshot of a whole page) in parts from top to bottom, nil for any other.
    /// Vision finds nothing in it as a whole. It is cut where a row of pixels is empty, so no line is cut in half.
    static func parts(of url: URL) -> [CGImage]? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let a = info[kCGImagePropertyPixelWidth] as? Int, let b = info[kCGImagePropertyPixelHeight] as? Int,
              min(a, b) > 0, max(a, b) > 4096, Double(max(a, b)) / Double(min(a, b)) >= 2.5,
              // turned by EXIF: only what is shown upright and long
              (info[kCGImagePropertyOrientation] as? Int ?? 1) > 4 ? a > b : b > a else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(Double(max(a, b)) * min(1, 1600 / Double(min(a, b)))),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let w = image.width, h = image.height
        let height = max(1600, w * 3 / 2, h / 30 + 1)
        var result: [CGImage] = [], top = 0
        while top < h {
            var end = min(top + height, h)
            if h - end < height / 4 { end = h }   // no small rest
            if end < h { end = emptyRow(in: image, from: end - height / 3, to: end) }
            guard let part = image.cropping(to: CGRect(x: 0, y: top, width: w, height: end - top)) else { return nil }
            result.append(part)
            top = end
        }
        return result
    }

    /// Middle of the highest gap without any content between two rows; without a gap, the most even row
    static func emptyRow(in image: CGImage, from: Int, to: Int) -> Int {
        let w = image.width, n = to - from
        var px = [UInt8](repeating: 0, count: w * n)
        guard let band = image.cropping(to: CGRect(x: 0, y: from, width: w, height: n)),
              let ctx = CGContext(data: &px, width: w, height: n, bitsPerComponent: 8, bytesPerRow: w,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return to }
        ctx.draw(band, in: CGRect(x: 0, y: 0, width: w, height: n))
        // Changes from pixel to pixel: a border running down the page counts little, letters count a lot
        let content = (0..<n).map { y -> Int in
            var sum = 0
            for x in 1..<w { let d = abs(Int(px[y * w + x]) - Int(px[y * w + x - 1])); if d > 12 { sum += d } }
            return sum
        }
        let limit = content.min()! * 5 / 4 + 40
        var best = (length: 0, middle: n - 1), start: Int?
        for y in 0...n {
            if y < n, content[y] <= limit { start = start ?? y; continue }
            if let s = start, y - s > best.length { best = (y - s, (s + y) / 2) }
            start = nil
        }
        return from + max(best.middle, 1)
    }

    /// Image file to CGImage, large files downsampled (Vision gains nothing above about 4000 px)
    static func image(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4096,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        // The thumbnail path also applies the EXIF orientation of photos
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            ?? NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}
