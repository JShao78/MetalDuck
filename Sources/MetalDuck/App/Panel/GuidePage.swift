import AppKit
import SwiftUI

private struct GuideTopic {
    let title: String
    let affects: String
    let body: String
    /// Steps of the strip this topic is about.
    let steps: Set<Int>

    static var all: [GuideTopic] {
        [
            GuideTopic(
                title: L10n.string("guide.topic.capture.title"),
                affects: L10n.string("guide.topic.capture.affects"),
                body: L10n.string("guide.topic.capture.body_v133"),
                steps: [0]
            ),
            GuideTopic(
                title: L10n.string("guide.topic.fg.title"),
                affects: L10n.string("guide.topic.fg.affects"),
                body: L10n.string("guide.topic.fg.body"),
                steps: [1, 2]
            ),
            GuideTopic(
                title: L10n.string("guide.topic.scaling.title"),
                affects: L10n.string("guide.topic.scaling.affects"),
                body: L10n.string("guide.topic.scaling.body"),
                steps: [3]
            ),
            GuideTopic(
                title: L10n.string("guide.topic.dynres.title"),
                affects: L10n.string("guide.topic.dynres.affects"),
                body: L10n.string("guide.topic.dynres.body"),
                steps: [3]
            ),
            GuideTopic(
                title: L10n.string("guide.topic.session.title"),
                affects: L10n.string("guide.topic.session.affects"),
                body: L10n.string("guide.topic.session.body_v133"),
                steps: [0, 1, 2, 3, 4]
            )
        ]
    }
}

struct GuidePage: View {
    let model: PanelModel
    @State private var chosen = 0

    private static let repository = URL(string: "https://github.com/Nycolazs/MetalDuck")!
    private let steps = [
        ("macwindow", L10n.string("guide.step.window")),
        ("arrow.left.and.right", L10n.string("guide.step.motion")),
        ("sparkles", L10n.string("guide.step.build")),
        ("arrow.up.left.and.arrow.down.right", L10n.string("guide.step.scale")),
        ("display", L10n.string("guide.step.screen"))
    ]

    var body: some View {
        VStack(spacing: 14) {
            PageHeader(model: model, title: L10n.string("guide.title"), line: L10n.string("guide.subtitle")) {
                PillButton(title: "GitHub", symbol: "arrow.up.forward", symbolTrails: true) { NSWorkspace.shared.open(Self.repository) }
                    .help(L10n.string("guide.github.help"))
            }
            .reveal(0)
            strip.reveal(1)
            HStack(alignment: .top, spacing: 14) {
                topicList.reveal(3)
                topicText.reveal(4)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var strip: some View {
        HStack(spacing: 0) {
            ForEach(steps.indices, id: \.self) { index in
                let isOn = GuideTopic.all[chosen].steps.contains(index)
                VStack(spacing: 8) {
                    Image(systemName: steps[index].0).font(.system(size: 18, weight: .medium))
                        .foregroundStyle(isOn ? .white : .primary)
                        .frame(width: 52, height: 52)
                        .symbolEffect(.bounce, value: isOn)
                        .background(isOn ? (index == 2 ? Tone.builtFill : Tone.accentFill).opacity(0.88) : Tone.veil(0.07, 0.05), in: Circle())
                        .modifier(GlassRim(shape: Circle(), strength: isOn ? 1 : 0.5))
                        .scaleEffect(isOn ? 1.08 : 1)
                    Text(steps[index].1).font(.system(size: 13, weight: isOn ? .semibold : .regular)).opacity(isOn ? 1 : 0.75)
                }
                .frame(width: 150).reveal(index + 1)
                if index < steps.count - 1 {
                    Image(systemName: "arrow.right").font(.system(size: 14, weight: .semibold)).opacity(0.4)
                        .frame(maxWidth: .infinity).padding(.bottom, 24)
                }
            }
        }
        .padding(.horizontal, 30).padding(.vertical, 18).panel()
        .accessibilityElement(children: .combine)
    }

    private var topicList: some View {
        VStack(spacing: 4) {
            ForEach(GuideTopic.all.indices, id: \.self) { index in
                Button {
                    withAnimation(PanelMotion.isStill ? nil : .spring(duration: 0.4, bounce: 0.25)) { chosen = index }
                } label: {
                    HStack {
                        Text(GuideTopic.all[index].title).font(.system(size: 14, weight: chosen == index ? .semibold : .regular))
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).opacity(chosen == index ? 0.8 : 0.25)
                    }
                    .padding(.horizontal, 14).frame(height: 40).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(chosen == index ? Tone.veil(0.12, 0.08) : .clear, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .accessibilityAddTraits(chosen == index ? .isSelected : [])
            }
        }
        .padding(10).frame(width: 290).frame(maxHeight: .infinity, alignment: .top).panel()
    }

    private var topicText: some View {
        let topic = GuideTopic.all[chosen]
        return VStack(alignment: .leading, spacing: 10) {
            Text(topic.title).font(.system(size: 22, weight: .semibold))
            Text(topic.affects).font(.system(size: 15, weight: .medium))
            Text(topic.body).font(.system(size: 14)).lineSpacing(5).foregroundStyle(Tone.text(0.82))
                .frame(maxWidth: 640, alignment: .leading).fixedSize(horizontal: false, vertical: true)
        }
        .id(chosen)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: 18)), removal: .opacity.animation(.easeIn(duration: 0.1))))
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 240, alignment: .topLeading)
        .frame(maxHeight: .infinity, alignment: .top)
        .panel()
    }
}
