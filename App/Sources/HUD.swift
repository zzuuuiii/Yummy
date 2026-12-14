import AppKit

/// Optional thumbnail after copying, like the floating thumbnail after a screenshot:
/// the captured area in the bottom right corner, slides in from the edge and out again.
/// No text on it. Created once and reused; it never takes focus or mouse clicks.
@MainActor
final class HUD {
    static let shared = HUD()

    private let panel: NSPanel
    private let shadow = NSView()
    private let picture = NSView()
    private var hideWork: DispatchWorkItem?
    private var generation = 0
    /// Room around the picture for its shadow; the panel itself is transparent
    private let margin: CGFloat = 30

    private init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle, .transient]

        shadow.wantsLayer = true
        shadow.layer?.shadowColor = NSColor.black.cgColor
        shadow.layer?.shadowOpacity = 0.35
        shadow.layer?.shadowRadius = 10
        shadow.layer?.shadowOffset = CGSize(width: 0, height: -4)

        picture.wantsLayer = true
        if let layer = picture.layer {
            layer.contentsGravity = .resizeAspectFill
            layer.cornerRadius = 5
            layer.cornerCurve = .continuous
            layer.masksToBounds = true
            layer.borderWidth = 1
            layer.borderColor = NSColor.white.withAlphaComponent(0.35).cgColor
            layer.backgroundColor = NSColor.white.cgColor
        }
        shadow.addSubview(picture)
        let root = NSView()
        root.addSubview(shadow)
        panel.contentView = root
    }

    func show(_ image: CGImage, announcement: String) {
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // Like the screenshot thumbnail: fits a box of about 180 × 120 points, keeps the aspect ratio
        let aspect = CGFloat(image.width) / CGFloat(max(1, image.height))
        var size = NSSize(width: 180, height: 180 / aspect)
        if size.height > 120 { size = NSSize(width: max(60, 120 * aspect), height: 120) }
        if size.height < 44 { size.height = 44 }
        picture.layer?.contents = image

        let total = NSSize(width: size.width + 2 * margin, height: size.height + 2 * margin)
        panel.contentView?.frame = NSRect(origin: .zero, size: total)
        shadow.frame = NSRect(x: margin, y: margin, width: size.width, height: size.height)
        picture.frame = shadow.bounds
        shadow.layer?.shadowPath = CGPath(roundedRect: shadow.bounds, cornerWidth: 5, cornerHeight: 5, transform: nil)

        let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main
        guard let visible = screen?.visibleFrame, let full = screen?.frame else { return }
        let target = NSRect(x: visible.maxX - 18 - size.width - margin, y: visible.minY + 18 - margin,
                            width: total.width, height: total.height)
        // Enters from beyond the right edge of the screen, leaves the same way
        let outside = NSRect(x: full.maxX, y: target.minY, width: total.width, height: total.height)

        generation += 1
        let current = generation
        hideWork?.cancel()
        panel.setFrame(reduceMotion ? target : outside, display: false)
        panel.alphaValue = reduceMotion ? 0 : 1
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = reduceMotion ? 0.2 : 0.35
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(target, display: true)
        }

        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: announcement, .priority: NSAccessibilityPriorityLevel.high.rawValue])

        let work = DispatchWorkItem { [weak self] in
            guard let self, self.generation == current else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = reduceMotion ? 0.2 : 0.3
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                if reduceMotion { self.panel.animator().alphaValue = 0 }
                else { self.panel.animator().setFrame(outside, display: true) }
            }, completionHandler: {
                MainActor.assumeIsolated {
                    // the picture is let go once it is out of sight
                    if self.generation == current { self.panel.orderOut(nil); self.picture.layer?.contents = nil }
                }
            })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: work)
    }

    /// Renders the thumbnail into a PNG (preview without showing anything on screen)
    func snapshot(_ image: CGImage, to url: URL) {
        show(image, announcement: "")
        hideWork?.cancel()
        panel.orderOut(nil)
        guard let root = panel.contentView, let rep = root.bitmapImageRepForCachingDisplay(in: root.bounds) else { return }
        root.cacheDisplay(in: root.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
