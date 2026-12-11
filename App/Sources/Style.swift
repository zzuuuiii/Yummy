// Shared with BarDrop and Queet (SettingsStyle.swift) so the settings look the same.
import SwiftUI
import AppKit

// MARK: Settings in the style of Klack
//
// Custom building blocks instead of the system form, so the window looks the same on every
// macOS version: gray surface, on it cards with rows and
// thin separator lines, short headings, elongated switches, plain
// selection menus with ⌃⌄. Dimensions and colors are measured from Klack.

enum SettingsTheme {
    // Dark: colors taken from Klack. Light: macOS system colors, so contrasts,
    // surfaces and lines look like in Apple's own windows. Sidebar and content
    // sit slightly translucent over the desktop, cards and selection lists too,
    // but clearly less so (see `cardOpacity`).
    /// Opacity of sidebar and content over the desktop (dark). Translucent, but text and
    /// cards stay calm on any background.
    static let backdropOpacity = 0.48
    /// Sidebar and content over the desktop (colors from Klack). Dark as before at 64 % opaque;
    /// light as in Apple's apps: sidebar slightly translucent, content almost opaque, so
    /// a dark desktop does not dull the light surface to gray
    /// Resolve light only at draw time: `withAlphaComponent` on a system color otherwise
    /// pins it to the appearance at launch, and in light mode the background stayed dark.
    /// Light is about as translucent as dark.
    static let sidebarBackdrop = dynamic(dark: rgb(0.161, 0.165, 0.169, backdropOpacity),
                                         light: systemColor(.windowBackgroundColor, alpha: 0.58))
    static let contentBackdrop = dynamic(dark: rgb(0.192, 0.196, 0.2, backdropOpacity),
                                         light: systemColor(.windowBackgroundColor, alpha: 0.66))
    /// Opacity of the cards. They sit on the content, which itself is 64 % opaque: at 50 %
    /// about 18 % of the desktop shows through a card, 36 % next to it. Visibly
    /// translucent, but clearly less than the background.
    static let cardOpacity = 0.40
    /// Selection lists sit directly over the (blurred) desktop: somewhat more see-through
    /// than the cards, but less than the background
    static let menuOpacity = 0.72
    /// Cards. Dark is lighter than the content beneath, as in Klack (content 85, card 94 of 255).
    /// Light likewise as in Klack (content 230, card 244): slightly gray instead of pure white, same see-through
    /// Dark is a hint of white instead of a fixed gray: over a light desktop a fixed gray
    /// was as light as the background and the card edges disappeared. White on top is
    /// lighter than its surroundings on any background
    static let card = dynamic(dark: NSColor.white.withAlphaComponent(0.075),
                              light: rgb(0.97, 0.97, 0.97, 0.78))
    /// Surface of the selection lists
    static let menu = dynamic(dark: rgb(0.184, 0.188, 0.188, menuOpacity),
                              light: systemColor(.controlBackgroundColor, alpha: 0.9))
    /// Opaque, for surfaces above other content (raised row while reordering)
    static let cardSolid = dynamic(dark: rgb(0.227, 0.231, 0.231), light: rgb(0.96, 0.96, 0.96))
    /// Highlighted row of the selection lists
    static let selectedRow = dynamic(dark: rgb(0.212, 0.212, 0.216), light: .unemphasizedSelectedContentBackgroundColor)
    /// Selected sidebar entry: a hint of white (light: black) instead of a fixed
    /// gray. The fixed gray was as light as the translucent sidebar on some desktops
    /// and barely visible; this way the selection is lighter (light: darker)
    /// than its surroundings on any background
    static let sidebarSelection = dynamic(dark: NSColor.white.withAlphaComponent(0.13),
                                          light: NSColor.black.withAlphaComponent(0.09))
    /// Border of the cards
    static let cardBorder = dynamic(dark: NSColor.white.withAlphaComponent(0.11), light: .separatorColor)
    /// Separator lines between rows, track of the sliders
    static let separator = dynamic(dark: NSColor.white.withAlphaComponent(0.09), light: .separatorColor)
    /// Vertical line between sidebar and content
    static let divider = dynamic(dark: rgb(0.247, 0.251, 0.255), light: .separatorColor)
    /// Switched-off switch, well of the sliders
    static let switchOff = dynamic(dark: rgb(0.255, 0.259, 0.259), light: .quaternaryLabelColor)
    /// Grid dots under the sliders
    static let tick = dynamic(dark: rgb(0.388, 0.388, 0.392), light: .tertiaryLabelColor)

    // Controls (dark unchanged, light with system colors)
    /// Knob of the switches and sliders: white in light, as in macOS
    static let knob = dynamic(dark: rgb(0.9, 0.9, 0.9), light: .white)
    static let knobOn = dynamic(dark: rgb(0.86, 0.91, 0.99), light: .white)
    static let sliderKnob = dynamic(dark: rgb(0.92, 0.92, 0.92), light: .white)
    /// Well of the segmented controls
    static let segmentTrough = dynamic(dark: NSColor.black.withAlphaComponent(0.18), light: .quaternaryLabelColor)
    /// Selected capsule of the segmented controls from macOS 26: dark in the color of the content on the right
    /// (a darker gray looked too heavy), white in light
    /// Dark clearly lighter than the well (`segmentWell`), otherwise the selection was not recognizable
    static let segmentChosen = dynamic(dark: NSColor.white.withAlphaComponent(0.24), light: .white)
    /// Well of the segmented controls from macOS 26: dark recessed, light gray as in Apple's apps
    static let segmentWell = dynamic(dark: NSColor.black.withAlphaComponent(0.16), light: NSColor.black.withAlphaComponent(0.06))
    /// Selected option of a segmented control: white in light, as in macOS
    static let segmentKnob = dynamic(dark: rgb(0.255, 0.259, 0.259), light: .controlColor)
    /// Gray buttons in light: white with a thin border like macOS buttons (for dark see KlackButtonStyle)
    static let buttonLight = Color(nsColor: .controlColor)
    static let buttonLightHover = Color(nsColor: rgb(0.96, 0.96, 0.96))
    static let buttonLightPressed = Color(nsColor: rgb(0.9, 0.9, 0.9))
    /// Border of the buttons: light only (dark without border as before)
    static let buttonBorder = dynamic(dark: .clear, light: .separatorColor)
    /// Keys (shortcut, key combination): dark recessed, light as a white key
    static let keyActive = dynamic(dark: NSColor.black.withAlphaComponent(0.42), light: .controlColor)
    static let keyInactive = dynamic(dark: NSColor.black.withAlphaComponent(0.24), light: .quaternaryLabelColor)
    static let keyHover = dynamic(dark: NSColor.black.withAlphaComponent(0.2),
                                  light: NSColor.black.withAlphaComponent(0.06))
    static let keyBorder = dynamic(dark: NSColor.white.withAlphaComponent(0.06), light: .separatorColor)
    static let keyBorderInactive = dynamic(dark: NSColor.white.withAlphaComponent(0.04), light: .clear)
    /// Shadow of the buttons: light only, as in macOS
    static let controlShadow = dynamic(dark: .clear, light: NSColor.black.withAlphaComponent(0.12))

    static let rowHeight: CGFloat = 45
    static let cardRadius: CGFloat = 11
    static let rowPadding: CGFloat = 12

    private static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    /// System color with its own opacity, resolved in the light appearance
    private static func systemColor(_ color: NSColor, alpha: CGFloat) -> NSColor {
        var resolved = color
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            resolved = color.usingColorSpace(.sRGB) ?? color
        }
        return resolved.withAlphaComponent(alpha)
    }

    private static func dynamic(dark: NSColor, light: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
}

/// A page of the settings: scrolling vertically, sections one below the other.
/// `footer` always sits at the very bottom of the page (buttons like "Import"), even if the
/// content is shorter than the window; with long content it sits below it.
struct SettingsPage<Content: View, Footer: View>: View {
    let content: Content
    let footer: Footer
    /// Subpages (plugins): when the value changes, new content arrives and the page jumps to
    /// the top. The scroll view itself stays the same: a new one (`.id` on the whole
    /// page) loses the bar below the heading from macOS 26.
    var page: AnyHashable?
    init(page: AnyHashable? = nil, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.page = page
        self.content = content()
        self.footer = footer()
    }

    /// Visible height of the page (without the bar with the heading above it)
    @State private var visibleHeight: CGFloat = 0

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                content
                if Footer.self != EmptyView.self {
                    Spacer(minLength: 0)
                    footer
                }
            }
            .id(page)
            .padding(.leading, 20)
            .padding(.trailing, 18)
            .padding(.top, 4)
            .padding(.bottom, Footer.self == EmptyView.self ? 24 : 16)
            .frame(maxWidth: .infinity, minHeight: visibleHeight, alignment: .topLeading)
        }
        .modifier(ScrollToTopOnPage(page: page, legacy: { proxy.scrollTo($0, anchor: .top) }))
        }
        // Do not wrap in GeometryReader: that separated the page from the bar above it
        .onGeometryChange(for: CGFloat.self) { $0.size.height - $0.safeAreaInsets.top - $0.safeAreaInsets.bottom } action: {
            visibleHeight = max(0, $0)
        }
        .scrollIndicators(.automatic)
        // Up to macOS 15 nothing scrolls under the page heading, from macOS 26 the
        // content runs under it as in Apple's apps (SettingsRoot.detail)
        .modifier(HardTopEdge())
    }
}

extension SettingsPage where Footer == EmptyView {
    init(page: AnyHashable? = nil, @ViewBuilder content: () -> Content) {
        self.init(page: page, content: content, footer: { EmptyView() })
    }
}

/// New subpage: all the way to the top. From macOS 15 via the edge of the scroll view, which counts the
/// bar with the heading. `scrollTo(id, anchor: .top)` put the start of the page
/// under this bar: going forward and back, something at the top was cut off, and the bar
/// turned gray as when scrolling
private struct ScrollToTopOnPage: ViewModifier {
    let page: AnyHashable?
    let legacy: (AnyHashable?) -> Void

    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.modifier(EdgeScroll(page: page))
        } else {
            content.onChange(of: page) { _, new in legacy(new) }
        }
    }

    @available(macOS 15.0, *)
    private struct EdgeScroll: ViewModifier {
        let page: AnyHashable?
        @State private var position = ScrollPosition(edge: .top)

        func body(content: Content) -> some View {
            content
                .scrollPosition($position)
                .onChange(of: page) { _, _ in position.scrollTo(edge: .top) }
        }
    }
}

/// From macOS 26 the page heading sits as a bar over the content (`safeAreaBar` in
/// SettingsRoot.detail), the content runs under it when scrolling. The transition there is provided by
/// the window's title bar itself (glass as in System Settings). An
/// additional transition from SwiftUI already sat over the top edge of the first card at rest
/// and made the bar wider, so it is off. Up to macOS 15 it is clipped as before.
private struct HardTopEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // Do not clip: the frame of the scroll view ends below the heading, with
            // `.clipped()` nothing ran beneath it, and a stripe appeared there
            content.scrollEdgeEffectHidden(true, for: .top)
        } else {
            content.clipped()
        }
    }
}

/// Section: heading (optionally with info and buttons), card, a hint below.
struct SettingsSection<Content: View, Trailing: View>: View {
    let title: String?
    var info: String?
    var note: String?
    var noteColor: Color = .secondary
    let trailing: () -> Trailing
    let content: Content

    init(_ title: String? = nil, info: String? = nil, note: String? = nil, noteColor: Color = .secondary,
         @ViewBuilder trailing: @escaping () -> Trailing,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.info = info
        self.note = note
        self.noteColor = noteColor
        self.trailing = trailing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if title != nil || info != nil {
                SettingsHeader(title ?? "", info: info, trailing: trailing)
                    .padding(.horizontal, 8)
            }
            SettingsCard { content }
            if let note, !note.isEmpty {
                SectionNote(note, color: noteColor)
                    .padding(.horizontal, 8)
            }
        }
    }
}

extension SettingsSection where Trailing == EmptyView {
    init(_ title: String? = nil, info: String? = nil, note: String? = nil, noteColor: Color = .secondary,
         @ViewBuilder content: () -> Content) {
        self.init(title, info: info, note: note, noteColor: noteColor,
                  trailing: { EmptyView() }, content: content)
    }
}

/// Card with thin lines between the rows.
struct SettingsCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        _VariadicView.Tree(DividedRows()) { content }
            .background(
                RoundedRectangle(cornerRadius: SettingsTheme.cardRadius, style: .continuous)
                    .fill(SettingsTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SettingsTheme.cardRadius, style: .continuous)
                    .strokeBorder(SettingsTheme.cardBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: SettingsTheme.cardRadius, style: .continuous))
    }
}

/// Puts a thin line between the rows of a card.
private struct DividedRows: _VariadicView_MultiViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        let last = children.last?.id
        VStack(spacing: 0) {
            ForEach(children) { child in
                child
                if child.id != last {
                    Rectangle()
                        .fill(SettingsTheme.separator)
                        .frame(height: 1)
                }
            }
        }
    }
}

/// Row: label on the left (optionally with info), control on the right.
struct SettingsRow<Control: View>: View {
    let title: String
    var subtitle: String?
    var info: String?
    let control: Control

    init(_ title: String, subtitle: String? = nil, info: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.subtitle = subtitle
        self.info = info
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13.5))
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                if let info { InfoButton(info) }
            }
            Spacer(minLength: 8)
            control
        }
        .padding(.horizontal, SettingsTheme.rowPadding)
        .frame(minHeight: SettingsTheme.rowHeight)
    }
}

/// Row with switch.
struct ToggleRow: View {
    let title: String
    var info: String?
    @Binding var isOn: Bool

    init(_ title: String, info: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.info = info
        self._isOn = isOn
    }

    var body: some View {
        SettingsRow(title, info: info) {
            // The switch itself has no text: otherwise VoiceOver reads only "Switch, on"
            KlackSwitch(isOn: $isOn)
                .accessibilityLabel(title)
        }
        .contentShape(Rectangle())
    }
}

/// Elongated switch as in Klack: 48 × 24, knob as a capsule.
struct KlackSwitch: View {
    @Binding var isOn: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        if #available(macOS 26.0, *) {
            // From macOS 26 the system switch: when toggling and dragging its knob
            // becomes Liquid Glass, just like in System Settings
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        } else {
            klack
        }
    }

    private var klack: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? Color(nsColor: .controlAccentColor) : SettingsTheme.switchOff)
                Capsule()
                    .fill(isOn ? SettingsTheme.knobOn : SettingsTheme.knob)
                    .frame(width: 27, height: 18)
                    .shadow(color: .black.opacity(0.18), radius: 1, y: 0.5)
                    .padding(.horizontal, 3)
            }
            .frame(width: 48, height: 24)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOn ? L("Ein", "On") : L("Aus", "Off"))
    }
}

/// Row with selection: current value and ⌃⌄, a click opens the menu.
struct PickerRow<Value: Hashable>: View {
    let title: String
    var info: String?
    @Binding var selection: Value
    let options: [(Value, String)]
    /// Always as a menu, even with two options (long names that as a segmented control would
    /// squeeze the row's label)
    var menu = false

    init(_ title: String, info: String? = nil, selection: Binding<Value>, options: [(Value, String)],
         menu: Bool = false) {
        self.title = title
        self.info = info
        self._selection = selection
        self.options = options
        self.menu = menu
    }

    /// One rule for all pages: up to three short options
    /// appear as a segmented control in the row, otherwise a menu. Short means: each at most
    /// `shortLength` characters. The limit is chosen so that no row flips
    /// in only one language (before, one row became a menu in only one language).
    static var shortLength: Int { 12 }

    private var inline: Bool {
        if menu { return false }
        return (2...3).contains(options.count) && options.allSatisfy { $0.1.count <= Self.shortLength }
    }

    var body: some View {
        SettingsRow(title, info: info) {
            if inline {
                SegmentedValue(selection: $selection, options: options)
            } else {
                PopupValue(selection: $selection, options: options)
            }
        }
    }
}

/// Segmented control with few options: dark well like the keys, the chosen
/// option as a light knob that glides over smoothly.
///
/// The knob is a single surface that glides to the chosen option (`matchedGeometryEffect`
/// sometimes left it stuck until the next redraw). Each option is as wide
/// as in bold type, so nothing shifts when the choice changes.
struct SegmentedValue<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]
    @Environment(\.isEnabled) private var isEnabled
    @State private var frames: [Int: CGRect] = [:]
    /// Just clicked: the knob shows the choice immediately, even if the change only arrives
    /// a moment later
    @State private var chosen: Value?
    /// Position of the lens while pressing and dragging (from macOS 26)
    @State private var lensX: CGFloat?
    /// Released: the lens settles on the chosen option before it becomes the capsule
    @State private var settling = false

    private var shown: Value { chosen ?? selection }

    /// First the marker (`chosen`, animated on request), then in the next pass the
    /// setting; otherwise the marker can stay put until the next click.
    private func commit(_ value: Value, animation: Animation? = nil) {
        if let animation { withAnimation(animation) { chosen = value } } else { chosen = value }
        DispatchQueue.main.async {
            selection = value
            chosen = nil
        }
    }
    private var selectedIndex: Int? { options.firstIndex { $0.0 == shown } }
    private static var space: String { "segmented" }

    var body: some View {
        if #available(macOS 26.0, *) {
            glass
        } else {
            klack
        }
    }

    /// Like the clock's segmented control from macOS 26: the choice is a gray capsule. When pressed
    /// it becomes a Liquid Glass lens that can be dragged over the options;
    /// on release it snaps onto the nearest one. Apple's NSSegmentedControl does this only
    /// in the toolbar, in the window it stays rigid; hence rebuilt here with `glassEffect`.
    @available(macOS 26.0, *)
    private var glass: some View {
        let space = Self.space
        return HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                let selected = index == (lensIndex ?? selectedIndex)
                ZStack {
                    // Room for the bold type so the width stays the same
                    Text(option.1).font(.system(size: 12.5, weight: .semibold)).hidden()
                    Text(option.1)
                        .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                        .foregroundStyle(Color.primary)
                }
                .lineLimit(1)
                .fixedSize()
                // Under the lens somewhat larger as through a magnifier, as in the clock
                .scaleEffect(lensX != nil && !settling && index == lensIndex ? 1.08 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: lensIndex)
                .padding(.horizontal, 12)
                .frame(height: 24)
                .background(
                    GeometryReader { g in
                        Color.clear.preference(key: SegmentFramesKey.self,
                                               value: [index: g.frame(in: .named(space))])
                    }
                )
            }
        }
        // Lens under the text: above it the small glass refracted the text twice and
        // blurred. The text beneath it instead gets somewhat larger (like a magnifier)
        .background(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                restingKnob
                lens
            }
        }
        .coordinateSpace(name: space)
        .onPreferenceChange(SegmentFramesKey.self) { frames = $0 }
        .padding(2)
        // Gray like a switched-off system switch, without border
        .background(Capsule().fill(SettingsTheme.segmentWell))
        .contentShape(Capsule())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(space))
                .onChanged { g in
                    guard isEnabled, !settling else { return }
                    if lensX == nil {
                        // Lens only when dragging or pressing on the chosen option; a
                        // simple click on another one lets only the capsule glide over
                        // (otherwise the lens first flew over from the old choice)
                        let onSelected = nearest(to: g.startLocation.x) == selectedIndex
                        guard onSelected || abs(g.translation.width) > 4,
                              let index = selectedIndex, let frame = frames[index] else { return }
                        // The lens grows out of the chosen capsule: show it there first, follow the
                        // pointer only in the next event. Both in one pass
                        // made the lens fly in from the left
                        lensX = frame.midX
                        return
                    }
                    withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.86)) {
                        lensX = g.location.x
                    }
                }
                .onEnded { g in
                    guard isEnabled, let index = nearest(to: g.location.x), let frame = frames[index] else {
                        lensX = nil
                        return
                    }
                    if lensX == nil {
                        // Simple click: the capsule glides to the new choice
                        guard options[index].0 != selection else { return }
                        commit(options[index].0, animation: .spring(response: 0.3, dampingFraction: 0.82))
                        return
                    }
                    // No own impulse: the click on the trackpad already is one.
                    // First the marker, then (in the next pass) the setting, as in klack
                    if options[index].0 != selection { commit(options[index].0) }
                    // The lens glides onto the option and takes on its size, then
                    // becomes the capsule; before, the capsule jumped over from the old spot
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        lensX = frame.midX
                        settling = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        withAnimation(.easeOut(duration: 0.18)) {
                            lensX = nil
                            settling = false
                        }
                    }
                }
        )
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityRepresentation {
            Picker("", selection: $selection) {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    Text(option.1).tag(option.0)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    /// Capsule under the chosen option (at rest): gray.
    @available(macOS 26.0, *)
    @ViewBuilder
    private var restingKnob: some View {
        if let index = selectedIndex, let frame = frames[index] {
            Capsule()
                .fill(SettingsTheme.segmentChosen)
                // In light a fine shadow as with Apple's segmented controls: white otherwise barely
                // stood out from the light gray track (dark without shadow, `controlShadow`)
                .shadow(color: SettingsTheme.controlShadow, radius: 1.5, y: 0.5)
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
                .opacity(lensX == nil ? 1 : 0)
                // Cross-fade softly: jumping away on press while the lens opens up flickers
                .animation(.easeOut(duration: 0.12), value: lensX == nil)
                .allowsHitTesting(false)
        }
    }

    /// Lens while pressing and dragging: somewhat larger than the option, follows the pointer
    /// within the segmented control
    @available(macOS 26.0, *)
    @ViewBuilder
    private var lens: some View {
        if let x = lensX, let first = frames[0], let last = frames[options.count - 1] {
            let width = lensWidth(at: x)
            let center = min(max(x, first.minX + width / 2), last.maxX - width / 2)
            // While dragging somewhat larger than the option (just protrudes over the track; further
            // out the glass beneath showed a mirror image of the text), exactly that size when snapping in
            // Glass like the knob of the system on/off switches when pressed: clear, without
            // tint and dark edge. Larger than 8/6 the glass showed a
            // mirror image of the text
            let growX: CGFloat = settling ? 0 : 8
            let growY: CGFloat = settling ? 0 : 6
            Color.clear
                .frame(width: width + growX, height: first.height + growY)
                // Without `.interactive()`: that put a light sheen over the lens when pressing,
                // it looked milky. Clear glass only
                .glassEffect(.clear, in: Capsule())
                .offset(x: center - (width + growX) / 2, y: first.minY - growY / 2)
                .allowsHitTesting(false)
                // Only cross-fade: with scaling down the lens visibly shrank under the capsule
                // on release and then jumped back
                .transition(.opacity)
        }
    }

    /// Center of the lens while dragging (nil: not pressed)
    private var lensIndex: Int? { lensX.flatMap { nearest(to: $0) } }

    /// Width of the lens: between two options smoothly from one to the other, instead of suddenly
    /// becoming small when passing over a short one ("Fixed")
    private func lensWidth(at x: CGFloat) -> CGFloat {
        let sorted = frames.sorted { $0.key < $1.key }.map(\.value)
        guard let first = sorted.first, let last = sorted.last else { return 0 }
        if x <= first.midX { return first.width }
        if x >= last.midX { return last.width }
        for (a, b) in zip(sorted, sorted.dropFirst()) where x >= a.midX && x <= b.midX {
            let t = (x - a.midX) / max(1, b.midX - a.midX)
            return a.width + (b.width - a.width) * t
        }
        return first.width
    }

    private func nearest(to x: CGFloat) -> Int? {
        frames.min { abs($0.value.midX - x) < abs($1.value.midX - x) }?.key
    }

    private var klack: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                let selected = index == selectedIndex
                Button {
                    guard !selected else { return }
                    // No own impulse: the click on the trackpad already is one,
                    // together it felt doubled
                    commit(option.0)
                } label: {
                    ZStack {
                        // Room for the bold type so the width stays the same
                        Text(option.1).font(.system(size: 12.5, weight: .semibold)).hidden()
                        Text(option.1)
                            .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? Color.primary : Color.secondary)
                    }
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(
                    GeometryReader { g in
                        Color.clear.preference(key: SegmentFramesKey.self,
                                               value: [index: g.frame(in: .named(Self.space))])
                    }
                )
            }
        }
        .background(alignment: .topLeading) { knob }
        .coordinateSpace(name: Self.space)
        .onPreferenceChange(SegmentFramesKey.self) { frames = $0 }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(SettingsTheme.segmentTrough)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(SettingsTheme.separator, lineWidth: 1)
        )
        .opacity(isEnabled ? 1 : 0.45)
    }

    @ViewBuilder
    private var knob: some View {
        if let index = selectedIndex, let frame = frames[index] {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(SettingsTheme.segmentKnob)
                .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
                .animation(.spring(response: 0.28, dampingFraction: 0.82), value: index)
                .allowsHitTesting(false)
        }
    }
}

private struct SegmentFramesKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

/// Selection menu as in Klack: value and ⌃⌄ in a circle. The menu always opens
/// at the value, the chosen entry sits right above it (as usual in macOS).
struct PopupValue<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false
    @State private var frame: CGRect = .zero

    private var current: String {
        options.first { $0.0 == selection }?.1 ?? ""
    }

    var body: some View {
        Button(action: showMenu) {
            HStack(spacing: 9) {
                // Never wrap: two-line values next to the arrow looked untidy
                Text(current)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .fixedSize()
                // Somewhat stronger: in the dark the circles next to the segmented controls looked almost disabled
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Color.primary.opacity(0.75))
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(Color.primary.opacity(hovering && isEnabled ? 0.14 : 0.08)))
                    .overlay(Circle().strokeBorder(SettingsTheme.separator, lineWidth: 1))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
        .onHover { hovering = $0 }
        .readFrame($frame)
    }

    private func showMenu() {
        let menu = NSMenu()
        var selectedItem: NSMenuItem?
        for (value, title) in options {
            let item = ClosureMenuItem(title) { selection = value }
            if value == selection {
                item.state = .on
                selectedItem = item
            }
            menu.addItem(item)
        }
        MenuPresenter.show(menu, over: frame, selected: selectedItem)
    }
}

/// Remembers the position of a view in the window (for menus that are aligned to it).
private struct FrameReader: ViewModifier {
    @Binding var frame: CGRect
    func body(content: Content) -> some View {
        content.background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { frame = geo.frame(in: .global) }
                    .onChange(of: geo.frame(in: .global)) { _, new in frame = new }
            }
        )
    }
}

extension View {
    func readFrame(_ frame: Binding<CGRect>) -> some View { modifier(FrameReader(frame: frame)) }
}

/// Shows a menu at a fixed place in the settings window instead of at the mouse pointer.
@MainActor enum MenuPresenter {
    /// Selection under the value, right-aligned to it (the values are on the right in the row)
    static func show(_ menu: NSMenu, over frame: CGRect, selected: NSMenuItem?) {
        // From macOS 26 the system menu (Liquid Glass): the chosen entry over the value,
        // as with macOS pop-up buttons
        if #available(macOS 26.0, *), let view = settingsView {
            matchAppearance(menu, to: view)
            menu.popUp(positioning: selected, at: point(frame.minX, frame.minY, in: view), in: view)
            return
        }
        menu.popUp(positioning: selected, at: NSEvent.mouseLocation, in: nil) // BarDrop: own menu up to macOS 15
    }

    /// List under a button, left-aligned to it; with too little room, upward
    static func show(_ menu: NSMenu, below frame: CGRect) {
        if #available(macOS 26.0, *), let view = settingsView {
            matchAppearance(menu, to: view)
            // If the room under the button is not enough (window low on the screen), the
            // menu opens upward; otherwise the screen edge cut it off and it had to scroll
            var at = point(frame.minX, frame.maxY + 4, in: view)
            if let window = view.window, let screen = window.screen {
                let below = window.convertPoint(toScreen: view.convert(at, to: nil)).y - screen.visibleFrame.minY
                if menu.size.height > below {
                    at = point(frame.minX, frame.minY - 4 - menu.size.height, in: view)
                }
            }
            menu.popUp(positioning: nil, at: at, in: view)
            return
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil) // BarDrop: own menu up to macOS 15
    }

    /// Content of the settings window (the frames come from SwiftUI, measured from the top left)
    private static var settingsView: NSView? {
        (SettingsWindow.shared.window?.isVisible == true ? SettingsWindow.shared.window : nil)?.contentView
    }

    /// The menu light or dark like the window, i.e. as the system is set
    private static func matchAppearance(_ menu: NSMenu, to view: NSView) {
        menu.appearance = view.effectiveAppearance
        menu.items.compactMap(\.submenu).forEach { matchAppearance($0, to: view) }
    }

    private static func point(_ x: CGFloat, _ y: CGFloat, in view: NSView) -> NSPoint {
        NSPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y)
    }
}

/// Slider as in Klack: title and value (in a capsule) in one row,
/// below it the track with grid dots.
struct SliderRow: View {
    let title: String
    var info: String?
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0
    var format: (Double) -> String

    init(_ title: String, info: String? = nil, value: Binding<Double>, range: ClosedRange<Double>, step: Double = 0,
         format: @escaping (Double) -> String) {
        self.title = title
        self.info = info
        self._value = value
        self.range = range
        self.step = step
        self.format = format
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Text(title).font(.system(size: 13.5))
                    if let info { InfoButton(info) }
                }
                Spacer()
                Text(format(value))
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(0.03)))
                    .overlay(Capsule().strokeBorder(SettingsTheme.separator, lineWidth: 1))
            }
            KlackSlider(value: $value, range: range, step: step)
        }
        .padding(.horizontal, SettingsTheme.rowPadding)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    static func percent(_ v: Double) -> String { Format.percent(Int((v * 100).rounded())) }
    static func points(_ v: Double) -> String { "\(Int(v.rounded())) pt" }
}

/// Track with blue fill, white knob and grid dots below. Snaps in
/// steps and gives a light impulse on the trackpad at each step.
struct KlackSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0
    @Environment(\.isEnabled) private var isEnabled

    private let knobWidth: CGFloat = 22
    private let knobHeight: CGFloat = 16
    private let track: CGFloat = 6
    /// At most this many grid dots, so it does not get too dense
    private let maxTicks = 20

    /// Values of the grid dots: every step, with many steps every nth
    private var tickFractions: [CGFloat] {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return [] }
        let unit = step > 0 ? step : span / 10
        let count = Int((span / unit).rounded())
        guard count > 0 else { return [] }
        // Evenly distributed as in macOS: with many steps fewer dots, but never
        // an extra dot close to the end (60 to 200 in steps of 4 gave two tight
        // dots on the right)
        let every = max(1, Int((Double(count) / Double(maxTicks)).rounded(.up)))
        let intervals = every == 1 ? count : max(1, Int((Double(count) / Double(every)).rounded()))
        return (0...intervals).map { CGFloat(Double($0) / Double(intervals)) }
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            // From macOS 26 the system slider: when dragging its knob becomes Liquid Glass.
            // Detents and snapping stay as before (same points, only stop there)
            SystemSlider(value: value, range: range, ticks: tickFractions.count, snaps: step > 0, set: set)
                .opacity(isEnabled ? 1 : 0.45)
        } else {
            klack
        }
    }

    private var klack: some View {
        GeometryReader { geo in
            let usable = max(1, geo.size.width - knobWidth)
            let fraction = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            let x = usable * min(max(fraction, 0), 1)
            ZStack(alignment: .topLeading) {
                // Grid dots
                ForEach(Array(tickFractions.enumerated()), id: \.offset) { _, f in
                    Circle()
                        .fill(SettingsTheme.tick)
                        .frame(width: 2.5, height: 2.5)
                        .offset(x: knobWidth / 2 + usable * f - 1.25, y: knobHeight + 5)
                }
                // Track and fill
                Capsule()
                    .fill(SettingsTheme.separator)
                    .frame(height: track)
                    .offset(y: (knobHeight - track) / 2)
                Capsule()
                    .fill(Color(nsColor: .controlAccentColor))
                    .frame(width: x + knobWidth / 2, height: track)
                    .offset(y: (knobHeight - track) / 2)
                // Knob
                Capsule()
                    .fill(SettingsTheme.sliderKnob)
                    .frame(width: knobWidth, height: knobHeight)
                    .shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
                    .offset(x: x)
            }
            .frame(width: geo.size.width, height: knobHeight + 10, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        let f = Double(min(max((g.location.x - knobWidth / 2) / usable, 0), 1))
                        set(range.lowerBound + f * (range.upperBound - range.lowerBound))
                    }
            )
        }
        .frame(height: knobHeight + 10)
        .opacity(isEnabled ? 1 : 0.45)
    }

    private func set(_ raw: Double) {
        // With steps: snap exactly to the visible dots, never in between
        let v: Double
        if step > 0 {
            let span = range.upperBound - range.lowerBound
            let stops = tickFractions.map { range.lowerBound + Double($0) * span }
            let nearest = stops.min(by: { abs($0 - raw) < abs($1 - raw) }) ?? raw
            v = (nearest / step).rounded() * step       // save without rounding errors
        } else {
            v = raw
        }
        let clamped = min(max(v, range.lowerBound), range.upperBound)
        guard abs(clamped - value) > 1e-9 else { return }
        value = clamped
        // Each new step: a light impulse, as when snapping
        if step > 0 { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
    }
}

/// AppKit slider (NSSlider) with detents below. With `snaps` it stops only on the
/// points; every new value goes through `set` (rounding to the step, impulse when snapping).
@available(macOS 26.0, *)
private struct SystemSlider: NSViewRepresentable {
    let value: Double
    let range: ClosedRange<Double>
    let ticks: Int
    let snaps: Bool
    let set: (Double) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSSlider {
        let slider = NSSlider(value: value, minValue: range.lowerBound, maxValue: range.upperBound,
                              target: context.coordinator, action: #selector(Coordinator.changed(_:)))
        slider.isContinuous = true
        slider.tickMarkPosition = .below
        slider.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return slider
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        context.coordinator.set = set
        if slider.minValue != range.lowerBound { slider.minValue = range.lowerBound }
        if slider.maxValue != range.upperBound { slider.maxValue = range.upperBound }
        if slider.numberOfTickMarks != ticks { slider.numberOfTickMarks = ticks }
        slider.allowsTickMarkValuesOnly = snaps
        slider.isEnabled = context.environment.isEnabled
        if abs(slider.doubleValue - value) > 1e-9 { slider.doubleValue = value }
    }

    final class Coordinator: NSObject {
        var set: (Double) -> Void = { _ in }
        @objc func changed(_ sender: NSSlider) { set(sender.doubleValue) }
    }
}

/// Gray button like "Check Updates…" in Klack.
struct KlackButtonStyle: ButtonStyle {
    var prominent = false
    var destructive = false

    func makeBody(configuration: Configuration) -> some View {
        KlackButtonBody(configuration: configuration, prominent: prominent, destructive: destructive)
    }

    private struct KlackButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        let destructive: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var colorScheme
        @State private var hovering = false

        /// Dark as in Klack (unchanged), light like the macOS buttons
        private var background: Color {
            if colorScheme == .dark {
                return Color.primary.opacity(configuration.isPressed ? 0.2 : hovering ? 0.15 : 0.11)
            }
            return configuration.isPressed ? SettingsTheme.buttonLightPressed
                : hovering ? SettingsTheme.buttonLightHover : SettingsTheme.buttonLight
        }

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(prominent ? Color.white : destructive ? Color.red : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(prominent ? Color(nsColor: .controlAccentColor) : background)
                        .shadow(color: prominent ? .clear : SettingsTheme.controlShadow, radius: 0.5, y: 0.5)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(prominent ? Color.clear : SettingsTheme.buttonBorder, lineWidth: 0.5)
                )
                .opacity(isEnabled ? (configuration.isPressed && prominent ? 0.85 : 1) : 0.45)
                .onHover { hovering = $0 }
        }
    }
}

/// Round button with only a symbol (back in the title bar): same surface, same border
/// and same text color as `KlackButtonStyle`, so it matches the other buttons
struct KlackCircleButtonStyle: ButtonStyle {
    var size: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        CircleBody(configuration: configuration, size: size)
    }

    private struct CircleBody: View {
        let configuration: ButtonStyleConfiguration
        let size: CGFloat
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var colorScheme
        @State private var hovering = false

        private var background: Color {
            if colorScheme == .dark {
                return Color.primary.opacity(configuration.isPressed ? 0.2 : hovering ? 0.15 : 0.11)
            }
            return configuration.isPressed ? SettingsTheme.buttonLightPressed
                : hovering ? SettingsTheme.buttonLightHover : SettingsTheme.buttonLight
        }

        var body: some View {
            configuration.label
                .foregroundStyle(Color.primary)
                .frame(width: size, height: size)
                .background(Circle().fill(background).shadow(color: SettingsTheme.controlShadow, radius: 0.5, y: 0.5))
                .overlay(Circle().strokeBorder(SettingsTheme.buttonBorder, lineWidth: 0.5))
                .contentShape(Circle())
                .opacity(isEnabled ? 1 : 0.45)
                .onHover { hovering = $0 }
        }
    }
}

/// Heading of a section: title on the left, optionally info and further buttons on the right.
struct SettingsHeader<Trailing: View>: View {
    let title: String
    var info: String?
    let trailing: () -> Trailing

    init(_ title: String, info: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.info = info
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let info { InfoButton(info) }
            trailing()
        }
    }
}

/// Small round info symbol; a click shows the explanation.
struct InfoButton: View {
    let text: String
    @State private var shown = false
    @State private var hovering = false

    init(_ text: String) { self.text = text }

    var body: some View {
        Button {
            shown.toggle()
        } label: {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color.secondary.opacity(hovering ? 0.95 : 0.6))
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 280, alignment: .leading)
                .padding(12)
        }
        .accessibilityLabel("Info")
    }
}

/// Explanatory text below a card: always left-aligned.
struct SectionNote: View {
    let text: String
    var color: Color = .secondary
    init(_ text: String, color: Color = .secondary) {
        self.text = text
        self.color = color
    }
    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Blur of the desktop behind the window; the colors of sidebar and content
/// lie slightly translucent over it.
struct SettingsBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}


extension SettingsTheme {
    /// Light gradient for colored symbol tiles as in System Settings: a touch
    /// lighter at the top, the color itself at the bottom
    static func iconGradient(_ tint: Color) -> LinearGradient {
        LinearGradient(colors: iconColors(tint), startPoint: .top, endPoint: .bottom)
    }

    /// Colors of this gradient, top and bottom
    static func iconColors(_ tint: Color) -> [Color] {
        let base = NSColor(tint).usingColorSpace(.sRGB) ?? NSColor(tint)
        let top = base.blended(withFraction: 0.18, of: .white) ?? base
        return [Color(nsColor: top), tint]
    }
}

extension View {
    /// Light shadow under a colored symbol tile as in System Settings.
    /// `size`: edge length of the tile, the shadow grows with it.
    func iconTileShadow(size: CGFloat) -> some View {
        let k = size / 22
        return shadow(color: .black.opacity(0.28), radius: 1.1 * k, y: 0.7 * k)
    }

    /// Hint of a shadow under the white glyph on the tile
    func iconGlyphShadow(size: CGFloat) -> some View {
        let k = size / 22
        return shadow(color: .black.opacity(0.22), radius: 0.6 * k, y: 0.5 * k)
    }
}

// MARK: Small helpers

enum Format {
    static func percent(_ value: Int) -> String { L("\(value) %", "\(value)%") }
}

/// Menu item with action (BarDrop: DragSource.swift)
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void
    init(_ title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }
    required init(coder: NSCoder) { fatalError("init(coder:) not supported") }
    @objc private func fire() { handler() }
}

/// App icons in menus (BarDrop: SettingsView.swift)
enum MenuIcon {
    static let size: CGFloat = 16
    static func file(_ icon: NSImage) -> NSImage {
        let copy = (icon.copy() as? NSImage) ?? icon
        copy.size = NSSize(width: size, height: size)
        return copy
    }
}

/// Colored square with white symbol (BarDrop: SettingsWindow.swift)
struct SymbolTile: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(SettingsTheme.iconGradient(tint))
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.52, weight: .semibold))
                    .foregroundStyle(.white)
                    .iconGlyphShadow(size: size)
            )
            .frame(width: size, height: size)
            .iconTileShadow(size: size)
    }
}
/// Below a list: small button "+ ⌄" that opens the menu for adding (actions,
/// excluded apps), like under lists in macOS. What it does is shown
/// on hover
struct AddListRow: View {
    let title: String
    var enabled = true
    @Binding var frame: CGRect
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack {
            Button(action: action) {
                HStack(spacing: 7) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .opacity(0.8)
                }
                .foregroundStyle(enabled ? Color.primary.opacity(0.9) : Color.secondary)
                .padding(.horizontal, 11)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(SettingsTheme.card)
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(hovering && enabled ? 0.06 : 0)))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(SettingsTheme.cardBorder, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!enabled)
            .onHover { hovering = $0 }
            .help(title)
            .accessibilityLabel(title)
            .readFrame($frame)
            Spacer()
        }
        .padding(.leading, 2)
    }
}
