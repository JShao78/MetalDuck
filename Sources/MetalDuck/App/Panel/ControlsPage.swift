import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Every setting, in view at once.
struct ControlsPage: View {
    let model: PanelModel

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                source.reveal(0)
                generation.reveal(1)
                scaling.reveal(2)
            }
            .fixedSize(horizontal: false, vertical: true)
            if isLossless { LosslessStrip(model: model).transition(.opacity) }
            dynamicResolution.reveal(3)
        }
        .animation(PanelMotion.isStill ? nil : .smooth(duration: 0.3), value: isLossless)
    }

    private var isLossless: Bool { model.engine == .lossless }

    private func column(_ title: String, _ symbol: String, spacing: Double, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: isLossless ? 13 : spacing) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(Tone.text(0.7)).frame(width: 18)
                Text(title).font(.system(size: 15, weight: .semibold))
            }
            .padding(.bottom, 3)
            content()
        }
        .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).panel()
    }

    private var source: some View {
        column(L10n.string("panel.source.label_auto"), "macwindow", spacing: 28) {
            Segmented(items: CaptureModeChoice.allCases.map { ($0, $0.title) }, selection: model.mode) { mode in
                model.mode = mode
                model.send { $0.controlPanel($1, didSelectCaptureMode: mode) }
            }
            .help(L10n.string("group.capture.mode.help"))
            HStack(spacing: 8) {
                GlassMenu(
                    label: L10n.string("panel.source.label_auto"),
                    titles: model.sources,
                    selection: model.sourceIndex,
                    placeholder: model.mode == .display ? L10n.string("controls.no_displays") : L10n.string("controls.no_windows"),
                    fillsWidth: true
                ) { index in
                    model.sourceIndex = index
                    model.send { $0.controlPanel($1, didSelectCaptureSourceAt: index) }
                }
                .disabled(model.mode == .automatic || model.sources.isEmpty)
                RoundButton(symbol: "arrow.clockwise", label: L10n.string("panel.source.refresh.help"), diameter: 34) {
                    model.send { $0.controlPanelDidRequestRefreshSources($1) }
                }
            }
            SettingLine(title: L10n.string("group.capture.cursor")) {
                SettingToggle(label: L10n.string("group.capture.cursor"), isOn: model.binding(\.showsCursor) { $0.controlPanel($1, didToggleCursor: $2) })
            }
            SettingSlider(
                title: L10n.string("group.capture.rate"), help: L10n.string("controls.capture_rate.help"),
                value: model.binding(\.captureRate) { $0.controlPanel($1, didChangeCaptureFPS: Int($2)) },
                range: 15...120, step: 1, text: "\(Int(model.captureRate)) fps"
            )
            SettingSlider(
                title: L10n.string("group.capture.queue"), help: L10n.string("group.capture.queue.help"),
                value: model.binding(\.queueDepth) { $0.controlPanel($1, didChangeQueueDepth: Int($2)) },
                range: 1...8, step: 1, text: "\(Int(model.queueDepth))"
            )
        }
    }

    private var generation: some View {
        column(L10n.string("group.fg"), "sparkles", spacing: 32) {
            Segmented(
                items: [(1, L10n.string("common.off"))] + FrameGenerationMode.allCases.map { ($0.multiplier, $0.title) },
                selection: model.multiplier, isLarge: true, tint: model.multiplier > 1 ? .built : .plain
            ) { multiplier in
                model.multiplier = multiplier
                if let mode = FrameGenerationMode.allCases.first(where: { $0.multiplier == multiplier }) {
                    model.send { $0.controlPanel($1, didChangeFrameGenerationMode: mode) }
                } else {
                    model.send { $0.controlPanel($1, didToggleFrameGeneration: false) }
                }
            }
            .help(L10n.string("group.fg.multiplier.help"))
            Text(model.multiplier == 1
                ? L10n.string("controls.fg_off_note")
                : L10n.string("controls.fg_output_note", Int(model.captureRate), model.multiplier, model.outputRate))
                .font(.system(size: 12.5)).monospacedDigit().foregroundStyle(Tone.text(0.72))
                .frame(maxWidth: .infinity).padding(.bottom, 4)
            stacked(L10n.string("group.fg.artifact_guard")) {
                Segmented(items: ArtifactGuard.allCases.map { ($0, $0.displayTitle) }, selection: model.artifactGuard) { value in
                    model.artifactGuard = value
                    model.send { $0.controlPanel($1, didChangeArtifactGuard: value) }
                }
            }
            .opacity(model.multiplier == 1 ? 0.4 : 1).disabled(model.multiplier == 1)
            .help(L10n.string("controls.artifact_guard.help"))
            stacked(L10n.string("group.fg.engine")) {
                Segmented(items: FrameGenerationEngineKind.allCases.map { ($0, $0.displayTitle) }, selection: model.engine) { engine in
                    model.engine = engine
                    model.send { $0.controlPanel($1, didChangeFrameGenerationEngine: engine) }
                }
            }
            .padding(.top, 5)
            .help(L10n.string("controls.engine.help"))
        }
    }

    private func stacked(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 13)).foregroundStyle(Tone.text(0.9))
            content()
        }
    }

    private var scaling: some View {
        // MetalFX Spatial first: it is the default.
        let upscalers: [UpscalingAlgorithm] = [.metalFXSpatial, .metalFXTemporal, .nativeLinear]
        return column(L10n.string("group.scaling"), "arrow.up.left.and.arrow.down.right", spacing: 28) {
            SettingLine(title: L10n.string("group.scaling.upscaler"), help: L10n.string("group.scaling.upscaler.help")) {
                GlassMenu(label: L10n.string("group.scaling.upscaler"), titles: upscalers.map(\.displayTitle), selection: upscalers.firstIndex(of: model.upscaler)) { index in
                    model.upscaler = upscalers[index]
                    model.send { $0.controlPanel($1, didChangeUpscalingAlgorithm: upscalers[index]) }
                }
            }
            SettingLine(title: L10n.string("group.scaling.fit"), help: L10n.string("group.scaling.fit.help")) {
                SettingToggle(label: L10n.string("group.scaling.fit"), isOn: model.binding(\.fitsOutput) { $0.controlPanel($1, didToggleMatchOutputResolution: $2) })
            }
            SettingLine(title: L10n.string("group.scaling.sampling"), help: L10n.string("group.scaling.sampling.help")) {
                Segmented(items: SamplingMode.allCases.map { ($0, $0.displayTitle) }, selection: model.sampling) { mode in
                    model.sampling = mode
                    model.send { $0.controlPanel($1, didChangeSamplingMode: mode) }
                }
                .fixedSize()
            }
            SettingSlider(
                title: L10n.string("group.scaling.factor"),
                value: model.binding(\.scaleFactor) { $0.controlPanel($1, didChangeOutputScale: Float($2)) },
                range: 0.75...3, text: String(format: "%.2f×", model.scaleFactor)
            )
            SettingSlider(
                title: L10n.string("group.scaling.sharpness"), help: L10n.string("group.scaling.sharpness.help"),
                value: model.binding(\.sharpness) { $0.controlPanel($1, didChangeSharpness: Float($2)) },
                range: 0...1, text: String(format: "%.2f", model.sharpness)
            )
        }
    }

    private var dynamicResolution: some View {
        HStack(spacing: 28) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.string("group.dynres")).font(.system(size: 14, weight: .semibold))
                    Text(L10n.string("controls.dynres.subtitle")).font(.system(size: 12)).foregroundStyle(Tone.text(0.68))
                }
                .fixedSize()
                SettingToggle(label: L10n.string("group.dynres"), isOn: model.binding(\.dynamicResolution) { $0.controlPanel($1, didToggleDynamicResolution: $2) })
            }
            // Minimum never passes maximum: moving one takes the other along.
            SettingSlider(
                title: L10n.string("group.dynres.min"),
                value: Binding(get: { model.dynamicMinimum }, set: { value in
                    model.dynamicMinimum = value
                    model.dynamicMaximum = max(model.dynamicMaximum, value)
                    model.send { $0.controlPanel($1, didChangeDynamicMinimum: Float(value)) }
                }),
                range: 0.5...1, text: String(format: "%.2f", model.dynamicMinimum), isEnabled: model.dynamicResolution
            )
            SettingSlider(
                title: L10n.string("group.dynres.max"),
                value: Binding(get: { model.dynamicMaximum }, set: { value in
                    model.dynamicMaximum = value
                    model.dynamicMinimum = min(model.dynamicMinimum, value)
                    model.send { $0.controlPanel($1, didChangeDynamicMaximum: Float(value)) }
                }),
                range: 0.6...1.25, text: String(format: "%.2f", model.dynamicMaximum), isEnabled: model.dynamicResolution
            )
        }
        .padding(.horizontal, 20).padding(.vertical, isLossless ? 12 : 20).panel()
    }
}

// MARK: - Lossless FG

/// What Lossless FG needs: the user's own Lossless.dll, and its two settings.
private struct LosslessStrip: View {
    let model: PanelModel
    @State private var copied = false
    @State private var alert: (title: String, message: String)?

    var body: some View {
        HStack(spacing: 22) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Lossless.dll").font(.system(size: 14, weight: .semibold))
                Text(fileStatus).font(.system(size: 12)).foregroundStyle(model.losslessFileSize == nil ? Tone.warning : Tone.text(0.68))
            }
            .fixedSize()
            HStack(spacing: 8) {
                PillButton(title: L10n.string("lossless.open_steam"), action: openSteam)
                    .help(L10n.string("lossless.open_steam.help"))
                PillButton(title: copied ? L10n.string("common.copied") : L10n.string("lossless.copy_command"), action: copyCommand)
                    .help(L10n.string("lossless.copy_command.help", LosslessScalingLibrary.downloadCommand))
                PillButton(title: L10n.string("common.import_ellipsis"), action: importFile).help(L10n.string("lossless.import.help"))
            }
            Segmented(items: [(false, L10n.string("group.fg.lsfg_mode.quality")), (true, L10n.string("group.fg.lsfg_mode.performance"))], selection: model.losslessPerformance) { performance in
                model.losslessPerformance = performance
                model.send { $0.controlPanel($1, didChangeLosslessPerformance: performance) }
            }
            .frame(width: 210)
            .help(L10n.string("group.fg.lsfg_mode.help"))
            SettingSlider(
                title: L10n.string("group.fg.flow_scale"), help: L10n.string("group.fg.flow_scale.help"),
                value: model.binding(\.losslessFlowScale) { $0.controlPanel($1, didChangeLosslessFlowScale: Float($2)) },
                range: 0.25...1, text: "\(Int((model.losslessFlowScale * 100).rounded()))%"
            )
        }
        .padding(.horizontal, 20).padding(.vertical, 12).panel()
        .onAppear(perform: refresh)
        // Coming back from Steam: the download may be there now.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
        .alert(alert?.title ?? "", isPresented: Binding(get: { alert != nil }, set: { if !$0 { alert = nil } })) {
            Button(L10n.string("common.ok")) {}
        } message: { Text(alert?.message ?? "") }
    }

    private var fileStatus: String {
        guard let size = model.losslessFileSize else { return L10n.string("lossless.status.not_found") }
        let sizeString = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        return L10n.string("lossless.status.imported", sizeString)
    }

    private func refresh() {
        let hadFile = LosslessScalingLibrary.installedSize != nil
        LosslessScalingLibrary.importFromSteamIfNeeded()
        model.losslessFileSize = LosslessScalingLibrary.installedSize
        if !hadFile, model.losslessFileSize != nil { engineReady() }
    }

    /// Choosing the engine again builds it from the file that just arrived.
    private func engineReady() {
        guard model.engine == .lossless else { return }
        model.send { $0.controlPanel($1, didChangeFrameGenerationEngine: .lossless) }
    }

    private func copyCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(LosslessScalingLibrary.downloadCommand, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }

    private func openSteam() {
        copyCommand()
        if !LosslessScalingLibrary.openSteamConsole() {
            alert = (
                L10n.string("lossless.alert.no_steam.title"),
                L10n.string("lossless.alert.no_steam.message", LosslessScalingLibrary.downloadCommand)
            )
        }
    }

    private func importFile() {
        guard let window = NSApplication.shared.keyWindow else { return }
        let panel = NSOpenPanel()
        panel.message = L10n.string("lossless.panel.message")
        panel.prompt = L10n.string("common.import")
        panel.canChooseDirectories = false
        if let dll = UTType(filenameExtension: "dll") { panel.allowedContentTypes = [dll] }
        if let folder = LosslessScalingLibrary.steamDownloadFolder { panel.directoryURL = folder }
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try LosslessScalingLibrary.importFile(from: url)
                model.losslessFileSize = LosslessScalingLibrary.installedSize
                engineReady()
            } catch {
                alert = (L10n.string("lossless.alert.import_failed.title"), error.localizedDescription)
            }
        }
    }
}
