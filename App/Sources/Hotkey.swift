import AppKit
import Carbon.HIToolbox

/// A key combination for the global shortcut, stored in the user defaults.
struct Shortcut: Equatable {
    let keyCode: UInt32
    let flags: NSEvent.ModifierFlags

    /// ⇧⌘2 sits next to the system screenshot shortcuts (⇧⌘3, ⇧⌘4, ⇧⌘5)
    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_2), flags: [.command, .shift])

    /// The saved shortcut, nil if the user removed it
    static var current: Shortcut? {
        get {
            let d = UserDefaults.standard
            guard let dict = d.dictionary(forKey: Key.shortcut) else { return standard }
            guard let code = dict["keyCode"] as? Int, let mods = dict["flags"] as? UInt else { return nil }
            return Shortcut(keyCode: UInt32(code), flags: NSEvent.ModifierFlags(rawValue: mods))
        }
        set {
            UserDefaults.standard.set(newValue.map { ["keyCode": Int($0.keyCode), "flags": $0.flags.rawValue] } ?? [:],
                                      forKey: Key.shortcut)
        }
    }

    /// From a key press in the recorder. Needs ⌘, ⌃ or ⌥, except for function keys.
    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let code = UInt32(event.keyCode)
        guard !flags.intersection([.command, .control, .option]).isEmpty || Self.functionKeys[code] != nil else { return nil }
        self.init(keyCode: code, flags: flags)
    }

    init(keyCode: UInt32, flags: NSEvent.ModifierFlags) {
        self.keyCode = keyCode
        self.flags = flags
    }

    var carbonModifiers: UInt32 {
        var m = 0
        if flags.contains(.command) { m |= cmdKey }
        if flags.contains(.shift) { m |= shiftKey }
        if flags.contains(.option) { m |= optionKey }
        if flags.contains(.control) { m |= controlKey }
        return UInt32(m)
    }

    /// As macOS writes it: ⌃⌥⇧⌘ then the key
    var name: String {
        var s = ""
        if flags.contains(.control) { s += "⌃" }
        if flags.contains(.option) { s += "⌥" }
        if flags.contains(.shift) { s += "⇧" }
        if flags.contains(.command) { s += "⌘" }
        return s + keyName
    }

    /// For the menu item (shows the shortcut on the right); empty for keys a menu cannot show
    var keyEquivalent: String {
        if let f = Self.functionKeys[keyCode] { return String(Character(UnicodeScalar(f.scalar)!)) }
        return Self.character(for: keyCode)?.lowercased() ?? ""
    }

    private var keyName: String {
        if let f = Self.functionKeys[keyCode] { return f.name }
        switch Int(keyCode) {
        case kVK_Space: return L("Leertaste", "Space")
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default: return Self.character(for: keyCode)?.uppercased() ?? "?"
        }
    }

    private static let functionKeys: [UInt32: (name: String, scalar: Int)] = {
        let codes = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
                     kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19]
        var map: [UInt32: (String, Int)] = [:]
        for (i, c) in codes.enumerated() { map[UInt32(c)] = ("F\(i + 1)", NSF1FunctionKey + i) }
        return map
    }()

    /// The character on the key in the current keyboard layout
    private static func character(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
        var dead: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = data.withUnsafeBytes { raw -> OSStatus in
            UCKeyTranslate(raw.bindMemory(to: UCKeyboardLayout.self).baseAddress, UInt16(keyCode), UInt16(kUCKeyActionDisplay),
                           0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &length, &chars)
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: chars, count: length)
    }
}

/// Global keyboard shortcut via Carbon. Needs no Accessibility permission.
@MainActor
final class Hotkey {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, _, data in
            guard let data else { return noErr }
            let hotkey = Unmanaged<Hotkey>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { MainActor.assumeIsolated { hotkey.action() } }
            return noErr
        }, 1, &spec, me, &handler)
    }

    /// Registers the shortcut (nil = none). Returns false if another app already uses the combination.
    @discardableResult
    func register(_ shortcut: Shortcut?) -> Bool {
        if let ref { UnregisterEventHotKey(ref); self.ref = nil }
        guard let shortcut else { return true }
        let id = EventHotKeyID(signature: OSType(0x594D_4D59), id: 1) // "YMMY"
        return RegisterEventHotKey(shortcut.keyCode, shortcut.carbonModifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr
    }
}
