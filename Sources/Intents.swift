import AppIntents
import AppKit

// The action for Shortcuts, Spotlight and Siri. It does the same as the keyboard shortcut.

struct CopyTextIntent: AppIntent {
    static let title: LocalizedStringResource = "Copy Text from Screen"
    static let description = IntentDescription("Select an area of the screen. The text in it is copied and passed on to the next action.")

    /// Nothing comes back if the selection was cancelled or there is no text in it
    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String?> {
        guard let app = NSApp.delegate as? App, !app.busy else {
            throw IntentFailure(text: L("Es wird schon ein Bereich ausgewählt.", "An area is already being selected."))
        }
        guard CGPreflightScreenCaptureAccess() else {
            // The dialog waits for an answer, so the action ends first
            DispatchQueue.main.async { app.askForScreenRecording() }
            throw IntentFailure(text: L("\(appName) darf den Bildschirm noch nicht aufnehmen.", "\(appName) isn’t allowed to record the screen yet."))
        }
        let text = await withCheckedContinuation { done in app.capture { done.resume(returning: $0) } }
        return .result(value: text)
    }
}

/// Error text that Shortcuts shows as it is
struct IntentFailure: Error, CustomLocalizedStringResourceConvertible {
    let text: String
    var localizedStringResource: LocalizedStringResource { LocalizedStringResource(stringLiteral: text) }
}

struct YummyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CopyTextIntent(), phrases: ["Copy text with \(.applicationName)", "Copy text from the screen with \(.applicationName)"],
                    shortTitle: "Copy Text from Screen", systemImageName: "text.viewfinder")
    }
}
