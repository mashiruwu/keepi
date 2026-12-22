import SwiftUI

/// Four short steps, one idea each. Skippable; ends inside the app.
struct OnboardingTabView: View {
    @Binding var notFirstTime: Bool
    @State private var step = 0
    @State private var reminderOn = true
    @State private var reminderTime = Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var finishing = false

    private let count = 4

    var body: some View {
        VStack(spacing: 0) {
            header
            TabView(selection: $step) {
                welcome.tag(0)
                feelings.tag(1)
                patterns.tag(2)
                habit.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(KMotion.standard, value: step)
            footer
        }
        .kScreenBackground()
        .tint(KColor.primary)
    }

    private var header: some View {
        HStack(spacing: KSpace.s) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(KColor.fill)
                    Capsule().fill(KColor.primary).frame(width: geo.size.width * CGFloat(step + 1) / CGFloat(count))
                        .animation(KMotion.standard, value: step)
                }
            }
            .frame(height: 6)
            .accessibilityElement()
            .accessibilityLabel(String(localized: "Step \(step + 1) of \(count)"))
            Button("Skip") { finish(enableReminder: false) }
                .font(KFont.bodyBold)
                .foregroundStyle(KColor.labelSecondary)
                .frame(minWidth: KSpace.minTap, minHeight: KSpace.minTap)
                .opacity(step == count - 1 ? 0 : 1)
                .disabled(step == count - 1)
        }
        .padding(.horizontal, KSpace.screen)
        .padding(.top, KSpace.xs)
    }

    private var footer: some View {
        VStack(spacing: KSpace.xs) {
            Button {
                if step < count - 1 {
                    KMotion.perform { step += 1 }
                } else {
                    finish(enableReminder: reminderOn)
                }
            } label: {
                Text(step < count - 1 ? "Continue" : "Start my journal")
            }
            .buttonStyle(.kPrimary)
            .disabled(finishing)
        }
        .padding(.horizontal, KSpace.screen)
        .padding(.bottom, KSpace.m)
        .kReadableWidth()
    }

    // MARK: Steps

    private func page<Art: View>(title: LocalizedStringKey, text: LocalizedStringKey, @ViewBuilder art: () -> Art) -> some View {
        ScrollView {
            VStack(spacing: KSpace.l) {
                art().frame(maxWidth: .infinity).frame(minHeight: 220)
                VStack(spacing: KSpace.s) {
                    Text(title).font(KFont.title).foregroundStyle(KColor.label).multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(text).font(KFont.body).foregroundStyle(KColor.labelSecondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, KSpace.screen)
            .padding(.top, KSpace.l)
            .kReadableWidth()
        }
    }

    private var welcome: some View {
        page(title: "A spending journal, not a spreadsheet",
             text: "Keepi helps you notice how your purchases feel — so more of your money goes to what really matters to you.") {
            ZStack {
                Circle().fill(KTint.mint).frame(width: 220, height: 220)
                FrogMascot(mood: .greeting).frame(width: 220, height: 220)
            }
        }
    }

    private var feelings: some View {
        page(title: "Log in seconds. Reflect when you're ready.",
             text: "Type the amount and what it was. Tap a face now or later — unreflected purchases wait for you in Reflect.") {
            VStack(spacing: KSpace.m) {
                HStack(spacing: KSpace.s) {
                    ForEach(FeelingKind.allCases) { kind in
                        FeelingFace(kind: kind).frame(width: 48, height: 48)
                    }
                }
                HStack(spacing: KSpace.s) {
                    FeelingFace(kind: .good).frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Morning coffee").font(KFont.bodyBold).foregroundStyle(KColor.label)
                        Text("Eating out · 8:10").font(KFont.footnote).foregroundStyle(KColor.labelSecondary)
                    }
                    Spacer()
                    Text(KeepiFormat.currency(4.5)).font(KFont.amountRow).foregroundStyle(KColor.label)
                }
                .padding(KSpace.m)
                .background(KColor.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .kElevation()
                .frame(maxWidth: 320)
                .accessibilityHidden(true)
            }
        }
    }

    private var patterns: some View {
        page(title: "See the story behind your spending",
             text: "A few days later, Keepi asks if it was still worth it. Over time you'll see which moods, envelopes and impulses lead to regret.") {
            VStack(alignment: .leading, spacing: KSpace.s) {
                Text("Example").font(KFont.caption).textCase(.uppercase).foregroundStyle(KColor.labelTertiary)
                HStack(alignment: .top, spacing: KSpace.s) {
                    Image(systemName: "bolt.fill").foregroundStyle(KColor.warning)
                        .frame(width: 36, height: 36).background(KTint.peach, in: Circle())
                    Text("Most of your late-night impulse buys weren't worth it.")
                        .font(KFont.bodyBold).foregroundStyle(KColor.label)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: KSpace.xs) {
                    Label("Worth it", systemImage: "hand.thumbsup.fill").font(KFont.footnote.weight(.semibold)).foregroundStyle(KColor.primary)
                        .padding(.horizontal, 10).padding(.vertical, 6).background(KColor.primarySoft, in: Capsule())
                    Label("Would skip", systemImage: "hand.thumbsdown.fill").font(KFont.footnote.weight(.semibold)).foregroundStyle(KColor.primary)
                        .padding(.horizontal, 10).padding(.vertical, 6).background(KColor.primarySoft, in: Capsule())
                }
            }
            .padding(KSpace.l)
            .frame(maxWidth: 340, alignment: .leading)
            .background(KColor.surface, in: RoundedRectangle(cornerRadius: KRadius.card, style: .continuous))
            .kElevation()
            .accessibilityElement(children: .combine)
        }
    }

    private var habit: some View {
        ScrollView {
            VStack(spacing: KSpace.l) {
                SceneArtwork(scene: .reminder, height: 190)
                VStack(spacing: KSpace.s) {
                    Text("Make it a 10-second habit").font(KFont.title).foregroundStyle(KColor.label).multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text("No bank login, ever. You decide what goes in your journal. A gentle daily nudge helps — streaks count no-spend days too.")
                        .font(KFont.body).foregroundStyle(KColor.labelSecondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(spacing: 0) {
                    Toggle(isOn: $reminderOn) { Label("Daily reminder", systemImage: "bell.fill").font(KFont.bodyBold) }
                        .padding(KSpace.m)
                    if reminderOn {
                        Divider().padding(.leading, KSpace.m)
                        DatePicker("Remind me at", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .font(KFont.body)
                            .padding(KSpace.m)
                    }
                }
                .background(KColor.surface, in: RoundedRectangle(cornerRadius: KRadius.card, style: .continuous))
            }
            .padding(.horizontal, KSpace.screen)
            .padding(.top, KSpace.l)
            .kReadableWidth()
        }
    }

    private func finish(enableReminder: Bool) {
        guard !finishing else { return }
        finishing = true
        Task { @MainActor in
            if enableReminder {
                _ = await ReminderManager.shared.enable(at: reminderTime)
            }
            notFirstTime = true
        }
    }
}
