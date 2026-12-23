import AppKit
import SwiftUI

struct SettingsPage: View {
    let model: PanelModel
    @State private var recorder = ShortcutRecorder()

    var body: some View {
        VStack(spacing: 14) {
            PageHeader(model: model, title: L10n.string("settings.title"), line: L10n.string("settings.message")) {}.reveal(0)
            HStack(alignment: .top, spacing: 14) {
                shortcutPanel.reveal(1)
                emergencyPanel.reveal(2)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .onDisappear { recorder.stop() }
    }

    private var shortcutPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                heading(L10n.string("settings.shortcut.heading"), L10n.string("settings.shortcut.subheading"))
                Spacer()
                SettingToggle(label: L10n.string("settings.shortcut.heading"), isOn: Binding(get: { model.shortcut.enabled }, set: { enabled in
                    recorder.stop()
                    var changed = model.shortcut
                    changed.enabled = enabled
                    save(changed)
                }))
            }
            HStack {
                if recorder.isRecording {
                    Text(L10n.string("shortcut.recording")).font(.system(size: 14, weight: .medium)).foregroundStyle(Tone.built).frame(height: 38)
                } else if model.shortcut.keyCode == nil {
                    Text(L10n.string("settings.shortcut.none")).font(.system(size: 14)).foregroundStyle(Tone.text(0.7)).frame(height: 38)
                } else {
                    KeyCaps(keys: model.shortcut.keyCaps)
                }
                Spacer()
                PillButton(title: recorder.isRecording ? L10n.string("common.cancel") : L10n.string("settings.shortcut.record_new")) {
                    if recorder.isRecording { recorder.stop() } else { recorder.start(save) }
                }
            }
            .opacity(model.shortcut.enabled ? 1 : 0.4).disabled(!model.shortcut.enabled)
            note(L10n.string("settings.shortcut.note"))
        }
        .padding(22).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).panel()
    }

    private var emergencyPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            heading(L10n.string("settings.emergency.heading"), L10n.string("settings.emergency.subheading"))
            KeyCaps(keys: ["⌃", "⌥", "⌘", "esc"])
            note(L10n.string("settings.emergency.note"))
        }
        .padding(22).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).panel()
    }

    private func save(_ shortcut: ShortcutSettings) {
        model.shortcut = shortcut
        model.send { $0.controlPanel($1, didChangeShortcut: shortcut) }
    }

    private func heading(_ title: String, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 15, weight: .semibold))
            Text(line).font(.system(size: 13)).foregroundStyle(Tone.text(0.7))
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 12.5)).foregroundStyle(Tone.text(0.68))
    }
}

private struct KeyCaps: View {
    let keys: [String]
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        HStack(spacing: 6) {
            ForEach(keys, id: \.self) { key in
                Text(key).font(.system(size: 17, weight: .medium)).padding(.horizontal, 8)
                    .frame(minWidth: 38, minHeight: 38)
                    .background(Tone.veil(0.09, 0.05), in: shape).modifier(GlassRim(shape: shape, strength: 0.8))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private extension ShortcutSettings {
    /// One entry per key, for drawing them as keys.
    var keyCaps: [String] {
        guard keyCode != nil else { return [] }
        let text = displayString
        let modifiers = text.prefix { "⌘⌥⌃⇧".contains($0) }
        return modifiers.map(String.init) + [String(text.dropFirst(modifiers.count))]
    }
}

/// Takes the next key press for itself, before Esc or Return can reach a button.
@MainActor
@Observable
private final class ShortcutRecorder {
    private(set) var isRecording = false
    @ObservationIgnored private var monitor: Any?

    func start(_ done: @escaping (ShortcutSettings) -> Void) {
        stop()
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53, event.modifierFlags.isDisjoint(with: [.command, .option, .control]) {
                self.stop()
            } else if let shortcut = ShortcutSettings(recording: event) {
                self.stop()
                done(shortcut)
            }
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
    }
}
