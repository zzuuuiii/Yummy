import AppKit
import CryptoKit
import Security

// MARK: Updates
//
// Yummy runs in the background all the time, so updates install themselves without anyone opening the app:
// once a day the system wakes the check, a newer release is downloaded quietly, checked, and swapped in
// the next time Yummy is idle (no capture running, settings closed). Yummy then starts again in the background.
//
// A download is only installed if it is the same app signed with the same certificate as the running one.
// That keeps the Screen Recording permission across updates, and nobody else can pass a file off as an update.
// Where Yummy can't replace itself (a disk image, a folder that isn't the user's), it offers the release page.

enum Updater {
    static let repo = "zzuuuiii/Yummy"
    static let latest = URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!
    /// betas included: someone running a beta gets the next beta or the final version, everyone else only final ones
    static let all = URL(string: "https://api.github.com/repos/\(repo)/releases?per_page=20")!
    static var current: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    static var isBeta: Bool { current.contains("-") }

    private static let lastCheckKey = "lastUpdateCheck", skippedKey = "skippedVersion"
    private static var scheduler: NSBackgroundActivityScheduler?
    private static var idleTimer: Timer?
    private static var running = false
    /// "Check for Updates" was chosen while a check ran: that one gets an answer too
    private static var answer = false
    /// set by the app: nothing is being captured or recognized and no window is open
    @MainActor static var idle: () -> Bool = { true }
    /// set by the app: the settings window is open, so the new version opens it again (behind other windows)
    @MainActor static var windowOpen: () -> Bool = { false }

    private static var stage: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        // .noindex: macOS must not register the waiting copy (it would show up twice in "Open With")
        return caches.appendingPathComponent("\(Bundle.main.bundleIdentifier ?? appName)/Update.noindex", isDirectory: true)
    }
    /// where 1.0 and 1.0.1 kept the waiting copy
    private static var oldStage: URL { stage.deletingLastPathComponent().appendingPathComponent("Update", isDirectory: true) }
    private static var staged: URL { stage.appendingPathComponent("\(appName).app") }

    /// version waiting in `stage` to be swapped in, nil if none
    static var ready: String? {
        guard let info = NSDictionary(contentsOf: staged.appendingPathComponent("Contents/Info.plist")),
              let v = info["CFBundleShortVersionString"] as? String, newer(v, than: current) else { return nil }
        return v
    }

    /// Not on a disk image, not translocated, and the folder is the user's to write
    static var canReplaceItself: Bool {
        let app = Bundle.main.bundleURL, fm = FileManager.default
        if app.path.hasPrefix("/Volumes/") || app.path.contains("/AppTranslocation/") { return false }
        return fm.isWritableFile(atPath: app.deletingLastPathComponent().path)
            && fm.isWritableFile(atPath: app.appendingPathComponent("Contents").path)
    }

    // MARK: Schedule

    /// Daily check woken by the system (energy efficient, also after sleep). Also right after launch if one is due.
    @MainActor static func scheduleAutomaticChecks() {
        scheduler?.invalidate(); scheduler = nil
        try? FileManager.default.removeItem(at: oldStage)
        // Turned off: a version that is already loaded is not put in place either
        guard UserDefaults.standard.bool(forKey: Key.autoUpdate) else { idleTimer?.invalidate(); idleTimer = nil; return }
        if ready != nil { installWhenIdle() }
        checkIfDue()
        let s = NSBackgroundActivityScheduler(identifier: (Bundle.main.bundleIdentifier ?? appName) + ".update")
        s.repeats = true
        s.interval = 6 * 60 * 60
        s.tolerance = 60 * 60
        s.qualityOfService = .utility
        s.schedule { done in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { checkIfDue() }
                done(.finished)
            }
        }
        scheduler = s
    }

    @MainActor static func checkIfDue() {
        guard UserDefaults.standard.bool(forKey: Key.autoUpdate) else { return }
        let last = UserDefaults.standard.double(forKey: lastCheckKey)
        guard Date().timeIntervalSince1970 - last > 23 * 60 * 60 else { return }
        check(manual: false)
    }

    // MARK: Check

    /// manual: chosen from the menu, every outcome gets an answer. Automatic checks stay silent.
    @MainActor static func check(manual: Bool) {
        if manual { answer = true }
        guard !running else { return }
        running = true
        var request = URLRequest(url: isBeta ? all : latest, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        Task { @MainActor in
            let release = await fetch(request)
            let asked = answer
            guard let release else {
                finish()
                if asked { tell(L("Keine Verbindung zu GitHub.", "Couldn’t reach GitHub."), L("Versuch es später noch einmal.", "Try again later.")) }
                return
            }
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastCheckKey)
            guard newer(release.version, than: current) else {
                finish()
                if asked { tell(L("\(appName) ist aktuell.", "\(appName) is up to date."), L("Version \(current) ist die neueste.", "Version \(current) is the latest.")) }
                return
            }
            if ready == release.version {
                finish()
                if asked { offerRestart(release.version) } else { installWhenIdle() }
                return
            }
            guard canReplaceItself, let dmg = release.dmg else {
                finish()
                if !asked, UserDefaults.standard.string(forKey: skippedKey) == release.version { return }
                // found quietly while Yummy is in use: asked again at the next check instead of interrupting
                if !asked, !idle() { return }
                offerDownloadPage(release.version, release.page, manual: asked)
                return
            }
            let error = await Task.detached { await download(dmg, version: release.version, digest: release.digest) }.value
            let askedNow = answer
            finish()
            if let error {
                if askedNow { tell(L("Update nicht geladen.", "Couldn’t download the update."), error) }
            } else if askedNow {
                offerRestart(release.version)
            } else {
                installWhenIdle()
            }
        }
    }

    @MainActor private static func finish() { running = false; answer = false }

    struct Release { let version: String; let dmg: URL?; let digest: String?; let page: URL? }

    private static func fetch(_ request: URLRequest) async -> Release? {
        guard let (data, response) = try? await Net.session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let parsed = try? JSONSerialization.jsonObject(with: data)
        let json = (parsed as? [String: Any]) ?? ((parsed as? [[String: Any]]) ?? [])
            .filter { $0["draft"] as? Bool != true }
            .max { newer(tagVersion($1), than: tagVersion($0)) }
        guard let json, json["tag_name"] is String else { return nil }
        let asset = (json["assets"] as? [[String: Any]] ?? []).first { ($0["name"] as? String) == "\(appName).dmg" }
        let digest = (asset?["digest"] as? String).flatMap { $0.hasPrefix("sha256:") ? String($0.dropFirst(7)).lowercased() : nil }
        // only from GitHub itself
        let dmg = (asset?["browser_download_url"] as? String).flatMap(URL.init(string:))
            .flatMap { $0.scheme == "https" && $0.host == "github.com" ? $0 : nil }
        return Release(version: tagVersion(json),
                       dmg: dmg,
                       digest: digest,
                       page: (json["html_url"] as? String).flatMap(URL.init(string:)))
    }

    private static func tagVersion(_ release: [String: Any]) -> String {
        (release["tag_name"] as? String ?? "0").trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
    }

    // MARK: Download and check

    /// nil when the new app waits in `stage`, otherwise an error text
    private static func download(_ url: URL, version: String, digest: String?) async -> String? {
        let damaged = L("Die geladene Datei ist beschädigt.", "The downloaded file is damaged.")
        guard let (file, response) = try? await Net.session.download(for: URLRequest(url: url, timeoutInterval: 120)),
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return L("Der Download ist abgebrochen.", "The download stopped.") }
        defer { try? FileManager.default.removeItem(at: file) }
        // GitHub publishes a SHA-256 for every file: the download must match it (without one, there is no telling
        // whether the file is complete)
        guard let digest, sha256(file) == digest else { return damaged }

        let fm = FileManager.default
        let mount = fm.temporaryDirectory.appendingPathComponent("\(appName)-Update-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: mount, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: mount) }
        guard tool("/usr/bin/hdiutil", ["attach", file.path, "-nobrowse", "-readonly", "-noautoopen", "-noverify", "-mountpoint", mount.path])
        else { return damaged }
        defer { tool("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }

        let app = mount.appendingPathComponent("\(appName).app")
        guard let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              info["CFBundleShortVersionString"] as? String == version
        else { return damaged }
        try? fm.removeItem(at: stage)
        try? fm.createDirectory(at: stage, withIntermediateDirectories: true)
        // Copied and checked under another name first: if Yummy quits halfway, no half-copied app is installed
        let part = stage.appendingPathComponent("\(appName)-part.app")
        guard tool("/usr/bin/ditto", [app.path, part.path]),
              tool("/usr/bin/codesign", ["--verify", "--deep", "--strict", part.path])
        else { try? fm.removeItem(at: stage); return damaged }
        guard sameSigner(part) else {
            try? fm.removeItem(at: stage)
            return L("Die geladene Version ist nicht richtig signiert und wurde nicht installiert.",
                     "The downloaded version is not signed correctly and was not installed.")
        }
        tool("/usr/bin/xattr", ["-dr", "com.apple.quarantine", part.path])
        guard (try? fm.moveItem(at: part, to: staged)) != nil else { try? fm.removeItem(at: stage); return damaged }
        return nil
    }

    private static func sha256(_ url: URL) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        var hash = SHA256()
        while let d = try? h.read(upToCount: 1 << 20), !d.isEmpty { hash.update(data: d) }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// The new app meets the running app's designated requirement (same identifier and signing certificate)
    static func sameSigner(_ app: URL) -> Bool {
        var me: SecCode?, mine: SecStaticCode?, requirement: SecRequirement?, code: SecStaticCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me,
              SecCodeCopyStaticCode(me, [], &mine) == errSecSuccess, let mine,
              SecCodeCopyDesignatedRequirement(mine, [], &requirement) == errSecSuccess, let requirement,
              SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code
        else { return false }
        let ok = SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), requirement) == errSecSuccess
        // An ad-hoc signature's requirement is only its own hash, which a different build never meets anyway
        return ok && certificate(app) != nil && certificate(app) == certificate(Bundle.main.bundleURL)
    }

    private static func certificate(_ app: URL) -> Data? {
        var code: SecStaticCode?, info: CFDictionary?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let cert = ((info as? [String: Any])?[kSecCodeInfoCertificates as String] as? [SecCertificate])?.first
        else { return nil }
        return SecCertificateCopyData(cert) as Data
    }

    @discardableResult
    private static func tool(_ path: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    // MARK: Install

    /// Swaps the new version in as soon as Yummy has nothing to do, checked once a minute
    @MainActor static func installWhenIdle() {
        guard idleTimer == nil, ready != nil else { return }
        let t = Timer(timeInterval: 60, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard idle() else { return }
                idleTimer?.invalidate(); idleTimer = nil
                install(relaunch: true)
            }
        }
        t.tolerance = 20
        RunLoop.main.add(t, forMode: .common)
        idleTimer = t
        if idle() { t.fire() }
    }

    /// When Yummy quits, a waiting version is put in place for the next start: with automatic updates,
    /// or if it was asked for by hand
    @MainActor static func installAtQuit() {
        if UserDefaults.standard.bool(forKey: Key.autoUpdate) || idleTimer != nil { install(relaunch: false) }
    }

    @MainActor static func install(relaunch: Bool) {
        guard ready != nil, canReplaceItself else { return }
        let fm = FileManager.default, app = Bundle.main.bundleURL
        // Checked again right before: the waiting copy must still be whole and signed like this one
        guard sameSigner(staged) else { try? fm.removeItem(at: stage); return }
        // in one step, the old version removed directly (not through the Trash)
        guard (try? fm.replaceItemAt(app, withItemAt: staged, backupItemName: nil, options: [])) != nil else { return }
        try? fm.removeItem(at: stage)
        tool("/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister", ["-f", app.path])
        guard relaunch else { return }
        // waits until this process has quit, then opens the new version in the background.
        // --updated: the new version stays hidden instead of showing its settings like a start by hand.
        // --window: the settings were open and left alone; they come back where they were, behind other windows.
        let args = windowOpen() ? "--updated --window" : "--updated"
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done; /usr/bin/open -g \"$0\" --args \(args)", app.path]
        try? p.run()
        NSApp.terminate(nil)
    }

    // MARK: Alerts

    /// Alerts run from the run loop, not from a task: one waiting there would hold back the shortcut and every result
    @MainActor private static func ask(_ alert: @escaping @MainActor () -> Void) {
        RunLoop.main.perform { MainActor.assumeIsolated(alert) }
    }

    @MainActor private static func tell(_ title: String, _ text: String) { ask {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert(); a.messageText = title; a.informativeText = text
        a.runModal()
    } }

    /// Asked for by hand: the new version is ready
    @MainActor private static func offerRestart(_ version: String) { ask {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = L("\(appName) \(version) ist bereit.", "\(appName) \(version) is ready.")
        a.informativeText = L("Die neue Version wird installiert, sobald \(appName) gerade nichts zu tun hat.",
                              "The new version installs as soon as \(appName) isn’t busy.")
        a.addButton(withTitle: L("Jetzt installieren", "Install Now"))
        a.addButton(withTitle: L("Später", "Later"))
        if a.runModal() == .alertFirstButtonReturn { install(relaunch: true) } else { installWhenIdle() }
    } }

    /// Only where Yummy can't replace itself: the release page in the browser
    @MainActor private static func offerDownloadPage(_ version: String, _ page: URL?, manual: Bool) { ask {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = L("\(appName) \(version) ist da.", "\(appName) \(version) is available.")
        a.informativeText = L("Du hast Version \(current). \(appName) kann sich hier nicht selbst ersetzen, weil es nicht im Ordner „Programme“ liegt oder dir der Ordner nicht gehört.",
                              "You have version \(current). \(appName) can’t replace itself here because it isn’t in Applications or the folder isn’t yours.")
        a.addButton(withTitle: L("Auf GitHub laden", "Download on GitHub"))
        a.addButton(withTitle: L("Später", "Later"))
        if !manual { a.addButton(withTitle: L("Diese Version überspringen", "Skip This Version")) }
        switch a.runModal() {
        case .alertFirstButtonReturn: if let page { NSWorkspace.shared.open(page) }
        case .alertThirdButtonReturn: UserDefaults.standard.set(version, forKey: skippedKey)
        default: break
        }
    } }

    /// "1.10" > "1.9", "1.9" > "1.9-beta.3", "1.9-beta.3" > "1.9-beta.2"
    static func newer(_ a: String, than b: String) -> Bool {
        func parts(_ v: String) -> (release: [Int], beta: Int?) {
            let halves = v.split(separator: "-", maxSplits: 1)
            let release = halves.first.map { $0.split(separator: ".").map { Int($0) ?? 0 } } ?? [0]
            let beta = halves.count > 1 ? Int(halves[1].split(separator: ".").last ?? "") ?? 0 : nil
            return (release, beta)
        }
        let (x, xb) = parts(a), (y, yb) = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        switch (xb, yb) {
        case (nil, nil): return false
        case (nil, _): return true
        case (_, nil): return false
        case let (p?, q?): return p > q
        }
    }
}
