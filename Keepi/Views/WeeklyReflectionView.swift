import SwiftUI

struct WeeklyReflectionView: View {
    let reflection: WeeklyReflection
    @State private var shareURL: URL?
    @Environment(\.colorScheme) private var scheme

    private var range: String {
        "\(reflection.startDate.formatted(.dateTime.day().month(.abbreviated))) – \(reflection.endDate.formatted(.dateTime.day().month(.abbreviated)))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpace.l) {
                WeeklyShareCard(reflection: reflection, range: range)
                if !reflection.observations.isEmpty {
                    KSectionHeader(title: "What stood out")
                    ForEach(reflection.observations) { obs in
                        HStack(alignment: .top, spacing: KSpace.s) {
                            Image(systemName: "sparkle").foregroundStyle(KColor.primary).frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                if let highlight = obs.highlight {
                                    Text(highlight).font(KFont.caption).textCase(.uppercase).foregroundStyle(KColor.labelSecondary)
                                }
                                Text(obs.text).font(KFont.bodyBold).foregroundStyle(KColor.label).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .kCard()
                    }
                }
                if !reflection.envelopeBreakdown.isEmpty {
                    KSectionHeader(title: "By envelope")
                    VStack(spacing: KSpace.s) {
                        ForEach(reflection.envelopeBreakdown) { e in
                            HStack {
                                Text(e.envelopeID.isEmpty ? String(localized: "No envelope") : e.envelopeName).font(KFont.subheadlineBold).foregroundStyle(KColor.label)
                                Spacer()
                                Text(KeepiFormat.currency(e.amount)).font(KFont.subheadline.monospacedDigit()).foregroundStyle(KColor.labelSecondary)
                            }
                        }
                    }
                    .kCard()
                }
                if !reflection.topMerchants.isEmpty {
                    KSectionHeader(title: "Biggest purchases")
                    VStack(spacing: KSpace.s) {
                        ForEach(Array(reflection.topMerchants.enumerated()), id: \.offset) { _, m in
                            HStack {
                                Text(m.name).font(KFont.subheadlineBold).foregroundStyle(KColor.label).lineLimit(1)
                                Spacer()
                                Text(KeepiFormat.currency(m.amount)).font(KFont.subheadline.monospacedDigit()).foregroundStyle(KColor.labelSecondary)
                            }
                        }
                    }
                    .kCard()
                }
            }
            .padding(KSpace.screen)
            .kReadableWidth()
        }
        .kScreenBackground()
        .navigationTitle("Your week")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { share() } label: { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("Share your week")
            }
        }
        .sheet(item: Binding(get: { shareURL.map(ShareItem.init) }, set: { if $0 == nil { shareURL = nil } })) { item in
            ShareSheet(items: [item.url])
        }
    }

    /// Renders the summary card (amounts only, no notes) as an image to share.
    @MainActor private func share() {
        let renderer = ImageRenderer(content:
            WeeklyShareCard(reflection: reflection, range: range)
                .frame(width: 360)
                .padding(KSpace.l)
                .background(KColor.background)
                .environment(\.colorScheme, scheme)
        )
        renderer.scale = 3
        guard let image = renderer.uiImage, let data = image.pngData() else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Keepi-week.png")
        do {
            try data.write(to: url, options: .atomic)
            shareURL = url
        } catch {}
    }
}

struct WeeklyShareCard: View {
    let reflection: WeeklyReflection
    let range: String

    private var feelingTop: FeelingKind? {
        reflection.feelingBreakdown.max { $0.count < $1.count }.map { FeelingKind(index: $0.feeling) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KSpace.m) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MY WEEK IN KEEPI").font(KFont.caption).tracking(1.2).foregroundStyle(KColor.primary)
                    Text(range).font(KFont.subheadlineBold).foregroundStyle(KColor.labelSecondary)
                }
                Spacer()
                FrogMascot(mood: .celebrating, animated: false).frame(width: 64, height: 64)
            }
            Text(KeepiFormat.currency(reflection.totalSpent)).font(KFont.amountHero).foregroundStyle(KColor.label).lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: KSpace.xs) {
                stat(String(localized: "\(reflection.transactionCount) purchases"))
                stat(String(localized: "\(reflection.reflectedCount) reflected"))
                if let feelingTop {
                    HStack(spacing: 4) {
                        FeelingFace(kind: feelingTop).frame(width: 18, height: 18)
                        Text(feelingTop.title)
                    }
                    .font(KFont.footnote.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(KColor.surfaceSecondary, in: Capsule())
                }
            }
        }
        .padding(KSpace.l)
        .background(
            ZStack(alignment: .topTrailing) {
                KColor.surface
                Circle().fill(KTint.mint).frame(width: 160, height: 160).offset(x: 60, y: -60)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: KRadius.largeTile, style: .continuous))
        .kElevation()
    }

    private func stat(_ text: String) -> some View {
        Text(text).font(KFont.footnote.weight(.semibold)).foregroundStyle(KColor.label)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(KColor.surfaceSecondary, in: Capsule())
    }
}
