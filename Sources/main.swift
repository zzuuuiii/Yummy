import AppKit
import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

// Yummy: copy text from anywhere on the screen.
// A background app: a keyboard shortcut captures text, opening the app shows its settings window.
// A menu bar icon is optional and off by default.
//
// Command line (for testing, no UI):
//   Yummy --ocr <image> [--lines]          print the recognized text
//   Yummy --hud <out.png>                  render the thumbnail
//   Yummy --settings <out.png> [--dark]    render the settings window

let appName = "Yummy"
let german = Bundle.main.preferredLocalizations.first == "de"
func L(_ de: String, _ en: String) -> String { german ? de : en }

enum Key {
    static let keepLineBreaks = "keepLineBreaks"
    static let sound = "captureSound"           // CaptureSound raw value
    static let thumbnail = "showThumbnail"
    static let shortcut = "hotkey"              // Shortcut, empty dictionary = none
    static let autoUpdate = "checkForUpdatesAutomatically"
    static let loginSetUp = "openAtLoginSetUp"
    static let askedScreenAccess = "askedForScreenRecording"
    static let introShown = "introShown"
    static let menuBarIcon = "showMenuBarIcon"
    static let openLinks = "openCodeLinks"      // open web links from QR codes in the default browser
}

/// Short sounds made for Yummy (Sounds/synth.py), played the moment the selection ends
enum CaptureSound: String, CaseIterable {
    case paper = "Paper", glass = "Glass", shutter = "Shutter", drop = "Drop", chime = "Chime", wood = "Wood", none = ""

    var title: String {
        switch self {
        case .paper: L("Papier", "Paper")
        case .glass: L("Glas", "Glass")
        case .shutter: L("Auslöser", "Shutter")
        case .drop: L("Tropfen", "Drop")
        case .chime: L("Zweiklang", "Chime")
        case .wood: L("Holz", "Wood")
        case .none: L("Kein Ton", "None")
        }
    }

    static var current: CaptureSound {
        CaptureSound(rawValue: UserDefaults.standard.string(forKey: Key.sound) ?? "") ?? .none
    }

    @MainActor func play() {
        guard self != .none else { return }
        Self.play(file: rawValue)
    }

    /// "No text found": two low notes, unless sounds are off
    @MainActor static func playError() {
        guard current != .none else { return }
        play(file: "Error")
    }

    @MainActor private static var cache: [String: NSSound] = [:]

    /// Loads the chosen sound and the error sound, so the first capture plays without delay
    @MainActor static func preload() {
        for file in [current.rawValue, "Error"] where !file.isEmpty && cache[file] == nil {
            cache[file] = Bundle.main.url(forResource: file, withExtension: "caf").flatMap { NSSound(contentsOf: $0, byReference: false) }
        }
    }

    /// Silent when interface sound effects are turned off in System Settings, like screenshots
    @MainActor private static func play(file: String) {
        let ui = UserDefaults(suiteName: "com.apple.systemsound")?.object(forKey: "com.apple.sound.uiaudio.enabled") as? Int
        guard ui != 0 else { return }
        if cache[file] == nil {
            cache[file] = Bundle.main.url(forResource: file, withExtension: "caf")
                .flatMap { NSSound(contentsOf: $0, byReference: false) }
        }
        guard let sound = cache[file] else { return }
        sound.stop()
        sound.play()
    }
}

@MainActor
final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let defaults = UserDefaults.standard
    var statusItem: NSStatusItem?
    var hotkey: Hotkey!
    var busy = false

    var clipboardItems: [NSMenuItem] = []
    var captureItems: [NSMenuItem] = []
    var historyMenus: [NSMenu] = []
    /// Last recognized texts, newest first. Only in memory: gone when the app quits.
    var history: [String] = []
    /// The saved shortcut could not be registered (another app uses it); shown in the settings
    var shortcutTaken = false
    /// when Yummy last stopped being the active app
    var inactiveSince = Date()

    /// Before a link such as yummy://clipboard that started Yummy is opened: it writes a new file
    func applicationWillFinishLaunching(_ note: Notification) { removeLeftoverCaptures() }

    func applicationDidFinishLaunching(_ note: Notification) {
        defaults.register(defaults: [Key.keepLineBreaks: false, Key.sound: CaptureSound.paper.rawValue,
                                     Key.thumbnail: false, Key.autoUpdate: true, Key.menuBarIcon: false,
                                     Key.openLinks: true])
        NSApp.mainMenu = buildMainMenu()
        updateStatusItem()
        Net.removeOldFiles()

        hotkey = Hotkey { [weak self] in self?.capture() }
        registerShortcutAtLaunch()
        setUpLoginItemOnce()
        // Updates swap in only while nothing is being captured or recognized, no menu, dialog or open panel is
        // in use (the restart would close it under the pointer), and the settings are closed or left alone for
        // half an hour in the background (otherwise a window kept open would hold back every update)
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { self.inactiveSince = Date() }
        }
        Updater.windowOpen = { SettingsWindow.shared.isOpen }
        Updater.idle = { [weak self] in
            guard let self else { return false }
            let settingsInUse = SettingsWindow.shared.isOpen
                && (NSApp.isActive || Date().timeIntervalSince(self.inactiveSince) < 30 * 60)
            return !self.busy && self.lastDelivered >= self.lastStarted && !settingsInUse
                && NSApp.modalWindow == nil && RunLoop.current.currentMode == .default
        }
        Updater.scheduleAutomaticChecks()
        // Opened by hand (Finder, Spotlight, Launchpad) or the very first time: show the window.
        // Started at login: stay in the background.
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        let updated = CommandLine.arguments.contains("--updated")
        let byHand = event?.eventID == kAEOpenApplication && !atLogin && !updated
        if byHand || !defaults.bool(forKey: Key.introShown) {
            defaults.set(true, forKey: Key.introShown)
            SettingsWindow.shared.show()
        } else if updated && CommandLine.arguments.contains("--window") {
            SettingsWindow.shared.showBehind()
        }
        // macOS prepares the recognition model once per app (about 20 s after an install or update).
        // Doing it quietly in the background keeps the first capture fast.
        DispatchQueue.global(qos: .background).asyncAfter(deadline: .now() + 5) {
            _ = Helper.run(["--warm"], qos: .background, timeout: 120)
        }
        CaptureSound.preload()
        // The same for Apple's on-device model (handwriting, formulas, symbols)
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { Transcriber.prewarm() }
    }

    /// A downloaded update waiting for an idle moment is put in place when Yummy quits
    func applicationWillTerminate(_ note: Notification) { Updater.installAtQuit() }

    // MARK: Menus

    /// The menu bar while the window is open (the app is in the Dock then)
    func buildMainMenu() -> NSMenu {
        let main = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(item(L("Über \(appName)", "About \(appName)"), #selector(about)))
        appMenu.addItem(item(L("Nach Updates suchen …", "Check for Updates…"), #selector(checkForUpdates)))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: L("\(appName) ausblenden", "Hide \(appName)"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        let others = NSMenuItem(title: L("Andere ausblenden", "Hide Others"), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(others)
        appMenu.addItem(NSMenuItem(title: L("Alle einblenden", "Show All"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: ""))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: L("\(appName) beenden", "Quit \(appName)"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        main.addItem(withTitle: appName, action: nil, keyEquivalent: "").submenu = appMenu

        let file = NSMenu(title: L("Ablage", "File"))
        file.delegate = self
        file.autoenablesItems = false
        addCaptureItems(to: file)
        file.items.last?.keyEquivalent = "o"
        file.addItem(.separator())
        file.addItem(historyItem())
        file.addItem(.separator())
        let close = NSMenuItem(title: L("Fenster schließen", "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        file.addItem(close)
        main.addItem(withTitle: file.title, action: nil, keyEquivalent: "").submenu = file

        let window = NSMenu(title: L("Fenster", "Window"))
        window.addItem(NSMenuItem(title: L("Im Dock ablegen", "Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        main.addItem(withTitle: window.title, action: nil, keyEquivalent: "").submenu = window
        NSApp.windowsMenu = window
        return main
    }

    /// The optional menu bar icon: the commands, the history and the way to the settings
    func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        addCaptureItems(to: menu)
        menu.addItem(.separator())
        menu.addItem(historyItem())
        menu.addItem(.separator())
        let settings = item(L("Einstellungen …", "Settings…"), #selector(showSettings))
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(NSMenuItem(title: L("\(appName) beenden", "Quit \(appName)"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }

    /// Capture Text, Capture Text from Clipboard, Open Image…
    func addCaptureItems(to menu: NSMenu) {
        let capture = item(L("Text aufnehmen", "Capture Text"), #selector(captureFromMenu))
        let clipboard = item(L("Text aus Zwischenablage", "Capture Text from Clipboard"), #selector(captureClipboard))
        let open = item(L("Bild öffnen …", "Open Image…"), #selector(openImage))
        captureItems.append(capture)
        clipboardItems.append(clipboard)
        // macOS 26 shows symbols in menus; one per item of this group, none elsewhere
        if #available(macOS 26.0, *) {
            for (i, name) in [(capture, "text.viewfinder"), (clipboard, "doc.on.clipboard"), (open, "photo")] {
                i.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
            }
        }
        for i in [capture, clipboard, open] { menu.addItem(i) }
    }

    func historyItem() -> NSMenuItem {
        let menu = NSMenu()
        menu.autoenablesItems = false
        historyMenus.append(menu)
        let i = NSMenuItem(title: L("Zuletzt kopiert", "Recently Copied"), action: nil, keyEquivalent: "")
        i.submenu = menu
        return i
    }

    func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        return i
    }

    @objc func showSettings() { SettingsWindow.shared.show() }

    /// Optional menu bar icon (off by default)
    func updateStatusItem() {
        if defaults.bool(forKey: Key.menuBarIcon) {
            guard statusItem == nil else { return }
            // Variable length: as wide as the cookie plus the system's usual padding, not a wider square
            let s = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            s.button?.image = MenuBarIcon.image()
            s.button?.toolTip = appName
            s.menu = buildStatusMenu()
            statusItem = s
        } else if let s = statusItem {
            NSStatusBar.system.removeStatusItem(s)
            statusItem = nil
            // Drop the references to the items of the removed menu
            if let menu = s.menu {
                let items = Set(menu.items.map(ObjectIdentifier.init))
                captureItems.removeAll { items.contains(ObjectIdentifier($0)) }
                clipboardItems.removeAll { items.contains(ObjectIdentifier($0)) }
                historyMenus.removeAll { m in menu.items.contains { $0.submenu === m } }
            }
        }
    }

    /// States are read when a menu opens, so nothing polls in the background
    func menuNeedsUpdate(_ menu: NSMenu) {
        let hasImage = clipboardHasImage()
        for i in clipboardItems { i.isEnabled = hasImage }
        let shortcut = Shortcut.current
        for i in captureItems {
            i.keyEquivalent = shortcut?.keyEquivalent ?? ""
            i.keyEquivalentModifierMask = shortcut?.flags ?? []
        }
        for m in historyMenus { updateHistoryMenu(m) }
    }

    func updateHistoryMenu(_ historyMenu: NSMenu) {
        historyMenu.removeAllItems()
        if history.isEmpty {
            let empty = NSMenuItem(title: L("Keine Einträge", "No Items"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            historyMenu.addItem(empty)
            return
        }
        for text in history {
            let line = text.split(whereSeparator: \.isNewline).first.map {
                $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") } ?? ""
            let title = line.count > 48 ? String(line.prefix(47)) + "…" : line
            let i = item(title, #selector(copyFromHistory(_:)))
            i.representedObject = text
            i.toolTip = String(text.prefix(500))
            historyMenu.addItem(i)
        }
        historyMenu.addItem(.separator())
        historyMenu.addItem(item(L("Verlauf löschen", "Clear History"), #selector(clearHistory)))
    }

    @objc func copyFromHistory(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    @objc func clearHistory() { history.removeAll() }

    // MARK: Settings

    /// Saves and registers a new shortcut. Taken by another app: keeps the previous one and says so.
    @discardableResult
    func setShortcut(_ new: Shortcut?) -> Bool {
        let previous = Shortcut.current
        guard hotkey.register(new) else {
            hotkey.register(previous)
            alert(L("Dieser Tastaturkurzbefehl ist schon belegt.", "This keyboard shortcut is already in use."),
                  L("Eine andere App verwendet ihn. Wähle einen anderen.", "Another app uses it. Choose a different one."))
            return false
        }
        Shortcut.current = new
        shortcutTaken = false
        if let menu = NSApp.mainMenu { menuNeedsUpdate(menu) }
        return true
    }

    /// After an update the previous instance may still hold the shortcut for a moment: try again briefly
    func registerShortcutAtLaunch(attempt: Int = 0) {
        if hotkey.register(Shortcut.current) { shortcutTaken = false; return }
        shortcutTaken = true
        guard attempt < 5 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.registerShortcutAtLaunch(attempt: attempt + 1) }
    }

    /// While the recorder listens, the shortcut must not fire
    func pauseShortcut(_ paused: Bool) {
        let ok = hotkey.register(paused ? nil : Shortcut.current)
        if !paused { shortcutTaken = !ok }
    }

    func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {}
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    /// Open at login is set up on the first start from /Applications, after that it is the user's choice
    func setUpLoginItemOnce() {
        guard !defaults.bool(forKey: Key.loginSetUp), Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        if (try? SMAppService.mainApp.register()) != nil { defaults.set(true, forKey: Key.loginSetUp) }
    }

    @objc func checkForUpdates() { Updater.check(manual: true) }

    @objc func about() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    // MARK: Capture

    @objc func captureFromMenu() {
        // Let the menu close before the crosshair appears
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.capture() }
    }

    /// `done` always gets an answer: the copied text, or nil if there is none
    func capture(then done: (@MainActor @Sendable (String?) -> Void)? = nil) {
        guard !busy else { done?(nil); return }
        guard CGPreflightScreenCaptureAccess() else { done?(nil); askForScreenRecording(); return }
        busy = true
        // Load Apple's on-device model while the area is being selected, so handwriting is read without waiting
        Transcriber.prewarm()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("yummy-\(UUID().uuidString).png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        // -i: the system's own area selection (space bar switches to windows, Esc cancels)
        // -x: no shutter sound (Yummy has its own), -o: no window shadow
        process.arguments = ["-i", "-x", "-o", "-t", "png", file.path]
        process.terminationHandler = { _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self.captured(file, then: done) } }
        }
        do { try process.run() } catch { busy = false; done?(nil) }
    }

    func captured(_ file: URL, then done: (@MainActor @Sendable (String?) -> Void)?) {
        busy = false
        // No file: the selection was cancelled, that needs no message
        guard FileManager.default.fileExists(atPath: file.path) else { done?(nil); return }
        recognize(file, temporary: true, sound: true, then: done)
    }

    @objc func captureClipboard() {
        if let url = clipboardImageFile() { recognize(url, temporary: false); return }
        // Image data of any kind (PNG, TIFF, JPEG, HEIC, PDF), written out as PNG for the helper
        let pb = NSPasteboard.general
        let data = pb.data(forType: .png)
            ?? NSImage(pasteboard: pb)?.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
        guard let data else { return }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("yummy-\(UUID().uuidString).png")
        guard (try? data.write(to: file)) != nil else { return }
        recognize(file, temporary: true)
    }

    /// Cheap check for the menu: no image is decoded here
    func clipboardHasImage() -> Bool {
        clipboardImageFile() != nil || NSImage.canInit(with: NSPasteboard.general)
    }

    func clipboardImageFile() -> URL? {
        let urls = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true,
            .urlReadingContentsConformToTypes: [UTType.image.identifier, UTType.pdf.identifier]]) as? [URL]
        return urls?.first
    }

    @objc func openImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .pdf]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        recognize(url, temporary: false)
    }

    /// Recognition runs in a short-lived helper process (this executable with --ocr):
    /// the background app stays small in memory, and a problem in Vision cannot take it down.
    /// One sound only: the capture sound if text was found, the low one if not. Images from the clipboard or a file
    /// get it too. sound: a capture from the screen, whose result usually arrives within a quarter of a second;
    /// if not, the capture sound comes anyway so the click does not go unanswered.
    var soundPending = false
    /// Captures are numbered; a slow one (handwriting) that finishes after a newer one is not delivered,
    /// so the clipboard always holds the latest capture
    var lastStarted = 0, lastDelivered = 0

    func recognize(_ file: URL, temporary: Bool, sound: Bool = false, then done: (@MainActor @Sendable (String?) -> Void)? = nil) {
        lastStarted += 1
        let number = lastStarted
        if sound {
            soundPending = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                guard self.soundPending else { return }
                self.soundPending = false
                CaptureSound.current.play()
            }
        }
        // The captured area, for the optional thumbnail: scaled down, not the whole capture kept in memory
        let thumbnail = defaults.bool(forKey: Key.thumbnail) ? Self.thumbnail(of: file) : nil
        var arguments = ["--ocr", file.path, "--json"]
        if defaults.bool(forKey: Key.keepLineBreaks) { arguments.append("--lines") }
        Task.detached(priority: .userInitiated) {
            // A screen capture takes well under a second; a PDF with many pages may need minutes
            let data = Helper.run(arguments, qos: .userInitiated, timeout: temporary ? 45 : 300)
            if temporary { try? FileManager.default.removeItem(at: file) }
            let result = data.flatMap(Recognition.init(json:)) ?? Recognition(kind: .nothing, string: "")
            await MainActor.run {
                guard number > self.lastDelivered else { done?(nil); return }
                self.lastDelivered = number
                self.deliver(result, thumbnail: thumbnail, screen: sound)
                done?(result.kind == .nothing ? nil : result.string)
            }
        }
    }

    static func thumbnail(of file: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 720] as CFDictionary)
    }

    func deliver(_ result: Recognition, thumbnail: CGImage?, screen: Bool) {
        // From the screen: only if the early sound has not played yet. From a file or the clipboard: always.
        let soundDue = screen ? soundPending : true
        if screen { soundPending = false }
        if soundDue && result.kind != .nothing { CaptureSound.current.play() }
        guard result.kind != .nothing else {
            // No message on the screen, a short low sound instead (VoiceOver gets the words)
            CaptureSound.playError()
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                                 userInfo: [.announcement: L("Kein Text gefunden", "No Text Found"),
                                            .priority: NSAccessibilityPriorityLevel.high.rawValue])
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(result.string, forType: .string)

        let message: String
        if result.kind == .code {
            // Only web links: other schemes in a code could start apps or actions
            let link = URL(string: result.string.trimmingCharacters(in: .whitespacesAndNewlines))
                .flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil }
            message = link != nil ? L("Link kopiert", "Link Copied") : L("Code kopiert", "Code Copied")
            if let link, defaults.bool(forKey: Key.openLinks) { NSWorkspace.shared.open(link) }
        } else {
            message = L("Text kopiert", "Text Copied")
        }
        history.removeAll { $0 == result.string }
        history.insert(result.string, at: 0)
        if history.count > 5 { history.removeLast() }
        if let thumbnail {
            HUD.shared.show(thumbnail, announcement: message)
        } else {
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                                 userInfo: [.announcement: message, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
    }

    /// Captures are deleted after recognition; if the app was quit in between, they are removed at the next start
    func removeLeftoverCaptures() {
        let fm = FileManager.default, folder = fm.temporaryDirectory
        let files = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for f in files where f.lastPathComponent.hasPrefix("yummy-") { try? fm.removeItem(at: f) }
    }

    // MARK: Screen Recording permission

    func askForScreenRecording() {
        // The first time macOS shows its own prompt, after that it stays silent
        if !defaults.bool(forKey: Key.askedScreenAccess) {
            defaults.set(true, forKey: Key.askedScreenAccess)
            if CGRequestScreenCaptureAccess() { capture() }
            return
        }
        // The setting was renamed in macOS 15
        let setting: String
        if #available(macOS 15.0, *) {
            setting = L("Bildschirm- und Systemaudioaufnahme", "Screen & System Audio Recording")
        } else {
            setting = L("Bildschirmaufnahme", "Screen Recording")
        }
        let a = NSAlert()
        a.messageText = L("\(appName) braucht die Freigabe „\(setting)“.", "\(appName) needs \(setting) access.")
        a.informativeText = L("Schalte \(appName) in den Systemeinstellungen unter „Datenschutz & Sicherheit“ > „\(setting)“ ein. Den Bildschirm liest \(appName) nur, wenn du einen Bereich auswählst, und nichts verlässt deinen Mac.",
                              "Turn on \(appName) in System Settings under Privacy & Security > \(setting). \(appName) only reads the screen when you select an area, and nothing leaves your Mac.")
        a.addButton(withTitle: L("Systemeinstellungen öffnen", "Open System Settings"))
        a.addButton(withTitle: L("Abbrechen", "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    func alert(_ title: String, _ text: String) {
        let a = NSAlert(); a.messageText = title; a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }

    // MARK: Opening

    /// Image files ("Open With", dragging onto the app) and yummy://capture, yummy://clipboard
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            if url.isFileURL {
                recognize(url, temporary: false)
            } else if url.scheme?.lowercased() == "yummy" {
                switch url.host?.lowercased() {
                case "clipboard": captureClipboard()
                default: capture()
                }
            }
        }
    }

    /// Opening the running app again (Finder, Spotlight, Launchpad) shows the window
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindow.shared.show()
        return false
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

// MARK: Start

let arguments = CommandLine.arguments
if let i = arguments.firstIndex(of: "--ocr"), i + 1 < arguments.count {
    let url = URL(fileURLWithPath: arguments[i + 1])
    let keepLineBreaks = arguments.contains("--lines")
    // A PDF: every page (up to 30), separated by a blank line
    let pdf = url.pathExtension.lowercased() == "pdf" ? CGPDFDocument(url as CFURL).flatMap { $0.numberOfPages > 0 ? $0 : nil } : nil
    let parts = pdf == nil ? Recognizer.parts(of: url) : nil
    let single = pdf == nil && parts == nil ? Recognizer.image(at: url) : nil
    guard pdf != nil || parts != nil || single != nil else {
        if arguments.contains("--json") { print(Recognition(kind: .nothing, string: "").json) }
        FileHandle.standardError.write("Cannot read image\n".data(using: .utf8)!); exit(1)
    }
    let start = Date()
    let results: [Recognition]
    if let count = parts?.count ?? pdf.map({ min($0.numberOfPages, 30) }), count > 1 {
        // Several pages (or parts of a very long image): each one rendered only when it is read, a few at a time on all cores (a 30 page
        // document otherwise holds every page image in memory and takes over a minute)
        nonisolated(unsafe) var pages = [Recognition](repeating: Recognition(kind: .nothing, string: ""), count: count)
        let lock = NSLock(), slots = DispatchSemaphore(value: 4)   // four pages at once keeps memory in check
        DispatchQueue.concurrentPerform(iterations: count) { n in
            slots.wait(); defer { slots.signal() }
            autoreleasepool {
                guard let image = parts?[n] ?? pdf.flatMap({ Recognizer.pdfPage($0, number: n + 1) }) else { return }
                let first = Recognizer.visionPass(image, keepLineBreaks: keepLineBreaks)
                let r = Recognizer.otherScript(image, keepLineBreaks: keepLineBreaks, first: first) ?? first.recognition
                lock.lock(); pages[n] = r; lock.unlock()
            }
        }
        results = pages
    } else {
        let image = pdf.flatMap { Recognizer.pdfPage($0, number: 1) } ?? parts?.first ?? single
        results = image.map { image in MainActor.assumeIsolated { [Recognizer.recognizeWaiting(image, keepLineBreaks: keepLineBreaks)] } } ?? []
    }
    let found = results.filter { $0.kind != .nothing }
    // A sentence that goes on in the next part of a long image stays in one paragraph
    let string = parts == nil ? found.map(\.string).joined(separator: "\n\n") : found.map(\.string).reduce("") { all, next in
        if all.isEmpty { return next }
        let goesOn = !keepLineBreaks && !Recognizer.endsSentence(all) && next.first?.isLowercase == true
        return goesOn ? Recognizer.joinLines(all, next) : all + "\n" + next
    }
    let r = found.count == 1 ? found[0] : Recognition(kind: found.isEmpty ? .nothing : .text, string: string)
    print(arguments.contains("--json") ? r.json : r.string)
    FileHandle.standardError.write(String(format: "[%@, %.2f s, %@]\n", "\(r.kind)", Date().timeIntervalSince(start),
                                          Recognizer.languages.joined(separator: " ")).data(using: .utf8)!)
    exit(0)
}
if arguments.contains("--warm") {
    _ = Recognizer.visionPass(Recognizer.sample(), keepLineBreaks: false)
    // Language detection loads its own models (first use otherwise takes many seconds)
    _ = Recognizer.visionPass(Recognizer.sample(), keepLineBreaks: false, detectLanguage: true)
    exit(0)
}

let app = NSApplication.shared
if let i = arguments.firstIndex(of: "--hud"), i + 1 < arguments.count {
    app.setActivationPolicy(.accessory)
    MainActor.assumeIsolated {
        if let image = previewImage() { HUD.shared.snapshot(image, to: URL(fileURLWithPath: arguments[i + 1])) }
    }
    exit(0)
}

if let i = arguments.firstIndex(of: "--settings"), i + 1 < arguments.count {
    // Renders the settings window content into a PNG
    app.setActivationPolicy(.accessory)
    MainActor.assumeIsolated {
        // The whole window with its title bar, drawn without showing it
        NSApp.appearance = NSAppearance(named: arguments.contains("--dark") ? .darkAqua : .aqua)
        let w = SettingsWindow.shared.makeWindow()
        w.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        w.orderFrontRegardless()
        let view = w.contentView!.superview!
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: arguments[i + 1]))
        }
    }
    exit(0)
}

let delegate = MainActor.assumeIsolated { App() }
app.delegate = delegate
app.run()
