import SwiftUI

// MARK: - Buttons

struct KPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(KFont.headline)
            .foregroundStyle(KColor.onPrimary)
            .frame(maxWidth: .infinity, minHeight: KSpace.primaryControl)
            .padding(.horizontal, KSpace.m)
            .background(KColor.primary.opacity(isEnabled ? 1 : 0.4), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .scaleEffect(configuration.isPressed && !KMotion.reduceMotion ? 0.98 : 1)
            .animation(KMotion.quick, value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

struct KSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(KFont.headline)
            .foregroundStyle(KColor.primary)
            .frame(maxWidth: .infinity, minHeight: KSpace.primaryControl)
            .padding(.horizontal, KSpace.m)
            .background(KColor.primarySoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
    }
}

/// Small pill-shaped action used inside cards.
struct KPillButtonStyle: ButtonStyle {
    var prominent = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(KFont.subheadlineBold)
            .foregroundStyle(prominent ? KColor.onPrimary : KColor.primary)
            .padding(.horizontal, KSpace.m)
            .frame(minHeight: KSpace.minTap)
            .background(prominent ? KColor.primary : KColor.primarySoft, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == KPrimaryButtonStyle {
    static var kPrimary: KPrimaryButtonStyle { KPrimaryButtonStyle() }
}
extension ButtonStyle where Self == KSecondaryButtonStyle {
    static var kSecondary: KSecondaryButtonStyle { KSecondaryButtonStyle() }
}
extension ButtonStyle where Self == KPillButtonStyle {
    static var kPill: KPillButtonStyle { KPillButtonStyle() }
    static var kPillSoft: KPillButtonStyle { KPillButtonStyle(prominent: false) }
}

/// Round icon button with a 44pt target.
struct KIconButton: View {
    let systemName: String
    let label: LocalizedStringKey
    var tint: Color = KColor.label
    var background: Color = KColor.surface
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: KSpace.minTap, height: KSpace.minTap)
                .background(background, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Surfaces

struct KCardModifier: ViewModifier {
    var padding: CGFloat = KSpace.m
    var background: Color = KColor.surface
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: KRadius.card, style: .continuous))
            .kElevation()
    }
}

extension View {
    func kCard(padding: CGFloat = KSpace.m, background: Color = KColor.surface) -> some View {
        modifier(KCardModifier(padding: padding, background: background))
    }

    func kScreenBackground() -> some View {
        background(KColor.background.ignoresSafeArea())
    }

    /// Dragging the screen always closes the keyboard, even when the content is too short to scroll.
    /// Forms and lists close it right away; chats follow the finger (`.interactively`).
    func dragDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode = .immediately) -> some View {
        scrollDismissesKeyboard(mode).scrollBounceBehavior(.always)
    }

    /// Screens without a navigation bar: content scrolls away behind the clock and battery instead of under them.
    func statusBarBacking() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(KColor.background, ignoresSafeAreaEdges: .top)
        }
    }
}

struct KSectionHeader: View {
    let title: LocalizedStringKey
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(KFont.caption)
                .textCase(.uppercase)
                .tracking(0.6)
                .foregroundStyle(KColor.labelSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
    }
}

/// Large screen title with optional subtitle and trailing actions.
struct KScreenHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: KSpace.s) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle).font(KFont.subheadlineBold).foregroundStyle(KColor.labelSecondary)
                }
                Text(title).font(KFont.largeTitle).foregroundStyle(KColor.label)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            trailing()
        }
    }
}

extension KScreenHeader where Trailing == EmptyView {
    init(title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = { EmptyView() }
    }
}

// MARK: - Side by side, or stacked with accessibility text sizes

struct KAdaptiveRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = KSpace.s
    @ViewBuilder let content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: KSpace.xs))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

// MARK: - Choice chip (neutral until chosen)

struct KChip: View {
    let title: LocalizedStringKey
    var systemImage: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            KHaptics.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).font(.footnote.weight(.bold)) }
                Text(title).lineLimit(1)
            }
            .font(KFont.subheadlineBold)
            .foregroundStyle(isSelected ? KColor.onPrimary : KColor.label)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(isSelected ? KColor.primary : KColor.surface, in: Capsule())
            .overlay(Capsule().stroke(isSelected ? .clear : KColor.separator, lineWidth: KBorder.regular))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Search field

struct KSearchField: View {
    let placeholder: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        HStack(spacing: KSpace.xs) {
            Image(systemName: "magnifyingglass").foregroundStyle(KColor.labelTertiary).accessibilityHidden(true)
            TextField(placeholder, text: $text)
                .font(KFont.body)
                .foregroundStyle(KColor.label)
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(KColor.labelTertiary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, KSpace.s)
        .frame(minHeight: 46)
        .background(KColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(KColor.separator, lineWidth: KBorder.hairline))
    }
}

// MARK: - State view (loading / empty / error)

struct KStateView: View {
    enum Kind { case loading, empty(SceneArt), error }

    let kind: Kind
    let title: LocalizedStringKey
    var message: LocalizedStringKey? = nil
    var actionTitle: LocalizedStringKey? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: KSpace.s) {
            switch kind {
            case .loading:
                ProgressView().controlSize(.large).tint(KColor.primary).padding(.bottom, KSpace.xs)
            case .empty(let scene):
                SceneArtwork(scene: scene, height: 140)
            case .error:
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(KColor.error)
                    .frame(width: 72, height: 72)
                    .background(KColor.error.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
            }
            Text(title).font(KFont.headline).foregroundStyle(KColor.label).multilineTextAlignment(.center)
            if let message {
                Text(message).font(KFont.subheadline).foregroundStyle(KColor.labelSecondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(.kPill).padding(.top, KSpace.xxs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, KSpace.l)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Entry row (compact, two lines)

struct EntryRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject var entry: TransactionModel
    let envelopeName: String
    var showsDate = false

    var body: some View {
        HStack(spacing: KSpace.s) {
            leading
            VStack(alignment: .leading, spacing: 3) {
                KAdaptiveRow(alignment: .firstTextBaseline, spacing: KSpace.xs) {
                    Text(entry.name.isEmpty ? String(localized: "Untitled") : entry.name)
                        .font(KFont.bodyBold)
                        .foregroundStyle(KColor.label)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: KSpace.xs) }
                    Text(amountText)
                        .font(KFont.amountRow)
                        .foregroundStyle(KColor.amount(entry.type))
                        .lineLimit(1)
                        .layoutPriority(1)
                }
                KAdaptiveRow(spacing: 6) {
                    Text(secondLine)
                        .font(KFont.footnote)
                        .foregroundStyle(KColor.labelSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    if entry.type == .expense && !entry.reflectionCompleted {
                        Text("Reflect")
                            .font(KFont.caption)
                            .foregroundStyle(KColor.primary)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(KColor.primarySoft, in: Capsule())
                    } else if entry.worthIt == false {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.footnote).foregroundStyle(KColor.labelTertiary)
                    }
                }
            }
        }
        .padding(.horizontal, KSpace.m)
        .padding(.vertical, KSpace.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(KColor.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the entry")
    }

    @ViewBuilder private var leading: some View {
        if entry.type != .expense {
            Image(systemName: entry.type == .income ? "arrow.down.left" : "arrow.left.arrow.right")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(entry.type == .income ? KColor.success : KColor.labelSecondary)
                .frame(width: 36, height: 36)
                .background((entry.type == .income ? KColor.success : KColor.labelSecondary).opacity(0.12), in: Circle())
        } else if entry.reflectionCompleted {
            FeelingFace(kind: entry.feelingKind).frame(width: 36, height: 36)
        } else {
            Circle()
                .strokeBorder(KColor.fillStrong, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                .overlay(Text("?").font(KFont.headline).foregroundStyle(KColor.labelTertiary))
                .frame(width: 36, height: 36)
        }
    }

    private var amountText: String {
        let formatted = KeepiFormat.currency(entry.value)
        return entry.type == .income ? "+" + formatted : formatted
    }

    private var secondLine: String {
        let when = showsDate
            ? entry.date.formatted(.dateTime.day().month(.abbreviated))
            : entry.date.formatted(date: .omitted, time: .shortened)
        return "\(envelopeName) · \(when)"
    }

    private var accessibilityText: String {
        var parts = [entry.name, amountText, envelopeName, entry.date.formatted(date: .abbreviated, time: .shortened)]
        if entry.type == .expense {
            parts.append(entry.reflectionCompleted
                ? String(localized: "Felt \(entry.feelingKind.name)")
                : String(localized: "Waiting for reflection"))
        }
        if !entry.journalEntry.isEmpty { parts.append(entry.journalEntry) }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Progress bar

struct KProgressBar: View {
    let value: Double // 0…1+, clamped for drawing
    var tint: Color = KColor.primary

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(KColor.fill)
                Capsule().fill(value > 1 ? KColor.warning : tint)
                    .frame(width: max(8, geo.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

// MARK: - Count-up number

/// Number that counts up once over ~0.75 s (instant under Reduce Motion).
struct CountUpText: View, Animatable {
    var value: Double
    var format: (Double) -> String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(value))
    }
}
