import AppKit
import ServiceManagement
import SwiftUI

/// The app's only window, in the style of BarDrop and Queet (Style.swift). Opens when the app is
/// opened from the Finder, Spotlight or Launchpad, since there is no menu bar icon by default.
/// While it is open the app shows in the Dock and gets its menus (File > Open Image…,
/// Capture Text from Clipboard, Recently Copied).
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    static let shared = SettingsWindow()
    private(set) var window: NSWindow?
    static let size = NSSize(width: 440, height: 594)

    func show() {
        let w = window ?? makeWindow()
        window = w
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    /// Open on screen or in the Dock
    var isOpen: Bool { window?.isVisible == true || window?.isMiniaturized == true }

    /// After an update: the window that was open comes back without coming to the front
    func showBehind() {
        let w = window ?? makeWindow()
        window = w
        NSApp.setActivationPolicy(.regular)
        w.orderBack(nil)
    }

    /// Translucent like Queet: the window buttons have the title bar to themselves, the name sits
    /// below them on the same left edge as the cards
    func makeWindow() -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size),
                         styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.toolbar = NSToolbar(identifier: "YummySettings")
        if #available(macOS 26.0, *) { w.toolbarStyle = .unifiedCompact } else { w.toolbarStyle = .unified }
        w.titlebarSeparatorStyle = .none
        w.title = appName
        w.isReleasedWhenClosed = false
        w.isOpaque = false
        w.backgroundColor = .clear
        w.delegate = self
        w.contentView = NSHostingView(rootView: SettingsRoot())
        w.setContentSize(Self.size)
        w.center()
        w.setFrameAutosaveName("YummySettings")
        return w
    }

    func windowWillClose(_ notification: Notification) {
        // Back to a background app without a Dock icon
        // Unless it was opened again in the meantime
        DispatchQueue.main.async {
            if self.window?.isVisible != true { NSApp.setActivationPolicy(.accessory) }
        }
    }
}

struct SettingsRoot: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 46)
            Text(appName)
                .font(.system(size: 17, weight: .semibold))
                .padding(.leading, 20)
                .padding(.bottom, 14)
            SettingsView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SettingsTheme.contentBackdrop)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SettingsBackdrop().ignoresSafeArea())
        .ignoresSafeArea()
    }
}

struct SettingsView: View {
    @State private var shortcut = Shortcut.current
    @AppStorage(Key.keepLineBreaks) private var keepLineBreaks = false
    @AppStorage(Key.sound) private var sound = CaptureSound.paper.rawValue
    @AppStorage(Key.thumbnail) private var thumbnail = false
    @AppStorage(Key.openLinks) private var openLinks = true
    @AppStorage(Key.menuBarIcon) private var menuBarIcon = false
    @AppStorage(Key.autoUpdate) private var autoUpdate = true
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    private var app: App? { NSApp.delegate as? App }

    var body: some View {
        SettingsPage {
            SettingsSection(note: intro) {
                SettingsRow(L("Tastaturkurzbefehl", "Keyboard Shortcut")) {
                    ShortcutRecorder(shortcut: $shortcut)
                }
                ToggleRow(L("Bei der Anmeldung öffnen", "Open at Login"), isOn: Binding(
                    get: { openAtLogin },
                    set: { _ in app?.toggleLogin(); openAtLogin = SMAppService.mainApp.status == .enabled }))
            }

            SettingsSection(L("Nach dem Kopieren", "After Copying")) {
                PickerRow(L("Ton", "Sound"), selection: $sound,
                          options: CaptureSound.allCases.map { ($0.rawValue, $0.title) }, menu: true)
                ToggleRow(L("Vorschaubild zeigen", "Show Thumbnail"),
                          info: L("Zeigt kurz den aufgenommenen Bereich in einer Ecke des Bildschirms, wie nach einem Bildschirmfoto.",
                                  "Briefly shows the captured area in a corner of the screen, like after a screenshot."),
                          isOn: $thumbnail)
                ToggleRow(L("Links aus QR-Codes öffnen", "Open Links from QR Codes"),
                          info: L("Ein Link aus einem QR-Code wird kopiert und gleich im Standardbrowser geöffnet.",
                                  "A link from a QR code is copied and opened right away in the default browser."),
                          isOn: $openLinks)
                ToggleRow(L("Zeilenumbrüche behalten", "Keep Line Breaks"),
                          info: L("Sonst wird jeder Absatz zu einer Zeile, so wie man Text meist einfügen will.",
                                  "Otherwise each paragraph becomes one line, which is usually what you want to paste."),
                          isOn: $keepLineBreaks)
            }
            .onChange(of: sound) { _, new in CaptureSound(rawValue: new)?.play() }
            .onChange(of: thumbnail) { _, on in
                // Show what it looks like
                if on, let image = previewImage() { HUD.shared.show(image, announcement: "") }
            }

            SettingsSection {
                ToggleRow(L("Symbol in der Menüleiste", "Show in Menu Bar"), isOn: $menuBarIcon)
                ToggleRow(L("Updates automatisch installieren", "Install Updates Automatically"), isOn: $autoUpdate)
            }
            .onChange(of: menuBarIcon) { _, _ in app?.updateStatusItem() }
            .onChange(of: autoUpdate) { _, _ in Updater.scheduleAutomaticChecks() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            openAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private var intro: String {
        if let name = shortcut?.name, app?.shortcutTaken == true {
            return L("\(name) wird von einer anderen App verwendet. Lege einen anderen Kurzbefehl fest.",
                     "\(name) is used by another app. Set a different shortcut.")
        }
        if let name = shortcut?.name {
            return L("Drück \(name) und zieh einen Rahmen um Text. Er landet sofort in der Zwischenablage.",
                     "Press \(name) and drag over any text. It goes straight to the clipboard.")
        }
        return L("Lege einen Tastaturkurzbefehl fest, um Text vom Bildschirm zu kopieren.",
                 "Set a keyboard shortcut to copy text from the screen.")
    }
}

/// Click, then press the new combination. Esc cancels, Delete removes the shortcut.
struct ShortcutRecorder: View {
    @Binding var shortcut: Shortcut?
    @State private var recording = false
    @State private var monitor: Any?
    @State private var observers: [NSObjectProtocol] = []

    private var app: App? { NSApp.delegate as? App }

    var body: some View {
        HStack(spacing: 6) {
            if shortcut != nil, !recording {
                Button { set(nil) } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 13))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .help(L("Kurzbefehl entfernen", "Remove Shortcut"))
            }
            Button { recording ? stop() : start() } label: {
                Text(recording ? L("Tasten drücken …", "Type Shortcut…") : shortcut?.name ?? L("Festlegen", "Record Shortcut"))
                    .frame(minWidth: 84)
            }
            .buttonStyle(KlackButtonStyle(prominent: recording))
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        app?.pauseShortcut(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let plain = event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty
            if plain && event.keyCode == 53 { stop(); return nil }                        // Esc
            if plain && (event.keyCode == 51 || event.keyCode == 117) { stop(); set(nil); return nil } // Delete
            guard let new = Shortcut(event: event) else { NSSound.beep(); return nil }
            stop()
            // After the key event, so a possible alert does not open inside it
            DispatchQueue.main.async { set(new) }
            return nil
        }
        // Switching to another app or closing the window ends the recording, so the shortcut comes back
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { stop() } },
            center.addObserver(forName: NSWindow.willCloseNotification, object: SettingsWindow.shared.window, queue: .main) { _ in
                MainActor.assumeIsolated { stop() } },
        ]
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        guard recording else { return }
        recording = false
        app?.pauseShortcut(false)
    }

    private func set(_ new: Shortcut?) {
        if app?.setShortcut(new) ?? false { shortcut = new }
    }
}

/// A few lines of text, for showing where the confirmation appears
@MainActor func previewImage() -> CGImage? {
    let size = NSSize(width: 420, height: 200)
    let text = L("Den Text kopierst du einfach vom Bildschirm, auch aus Bildern, Videos und PDFs, die keine Auswahl erlauben.",
                 "Copy text straight from the screen, even from images, videos and PDFs that don't let you select it.")
    let image = NSImage(size: size, flipped: true) { rect in
        NSColor.white.setFill(); rect.fill()
        (L("Beispiel", "Example") as NSString).draw(at: NSPoint(x: 22, y: 20), withAttributes: [
            .font: NSFont.systemFont(ofSize: 26, weight: .bold), .foregroundColor: NSColor.black])
        (text as NSString).draw(in: NSRect(x: 22, y: 64, width: 376, height: 130), withAttributes: [
            .font: NSFont.systemFont(ofSize: 19), .foregroundColor: NSColor(white: 0.15, alpha: 1)])
        return true
    }
    var rect = NSRect(origin: .zero, size: size)
    return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
}
