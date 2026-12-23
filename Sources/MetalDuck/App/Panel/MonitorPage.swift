import AppKit
import SwiftUI

/// The numbers behind the Monitor page. It listens only while the page is open.
@MainActor
@Observable
private final class MonitorFeed {
    nonisolated static let window = 60

    var history: [PipelineLiveStats] = []
    var load = PipelineLoad(processCPU: -1, systemCPU: -1, residentMB: 0)
    var lines: [PipelineLogLine] = []
    var savesFiles = PipelineLog.shared.isSavingToFile
    var savedSize: Int64 = 0

    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var linesPending = false

    func open() {
        guard observers.isEmpty else { return }
        history = PipelineLog.shared.recentStats().suffix(Self.window).map { $0 }
        if let last = history.last { load = last.load }
        lines = PipelineLog.shared.recentLines()
        savedSize = PipelineLog.shared.savedLogsSize()
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: .pipelineLiveStats, object: nil, queue: .main) { [weak self] note in
                guard let stats = note.object as? PipelineLiveStats else { return }
                MainActor.assumeIsolated { self?.add(stats) }
            },
            center.addObserver(forName: .pipelineLogLine, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.linesChanged() }
            }
        ]
        // Load has no notification of its own while nothing runs.
        poll = Task { [weak self] in
            while !Task.isCancelled {
                self?.sampleLoad()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func close() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        poll?.cancel()
        poll = nil
    }

    func setSavesFiles(_ saves: Bool) {
        PipelineLog.shared.isSavingToFile = saves
        savesFiles = saves
        savedSize = PipelineLog.shared.savedLogsSize()
    }

    func deleteSaved() {
        PipelineLog.shared.deleteSavedLogs()
        savedSize = PipelineLog.shared.savedLogsSize()
    }

    private func add(_ stats: PipelineLiveStats) {
        history = (history + [stats]).suffix(Self.window).map { $0 }
        load = stats.load
    }

    private func sampleLoad() {
        // A running session already samples once a second; a second reader would split its CPU windows.
        if let last = history.last, Date().timeIntervalSince(last.date) < 2.5 { return }
        load = PipelineLog.shared.currentLoad()
    }

    /// Gathers a burst of lines into one redraw.
    private func linesChanged() {
        guard !linesPending else { return }
        linesPending = true
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            self?.linesPending = false
            self?.lines = PipelineLog.shared.recentLines()
        }
    }
}

struct MonitorPage: View {
    let model: PanelModel
    @State private var feed = MonitorFeed()
    @State private var showsLog = false

    /// The newest second, while scaling runs.
    private var now: PipelineLiveStats? { model.isRunning ? feed.history.last : nil }

    var body: some View {
        let verdict = MonitorVerdict(model: model, stats: now)
        VStack(spacing: 14) {
            PageHeader(model: model, title: L10n.string("monitor.title"), line: verdict.line, tone: verdict.color) {}.reveal(0)
            HStack(spacing: 14) {
                chartPanel
                momentPanel
            }
            .fixedSize(horizontal: false, vertical: true).reveal(1)
            if !showsLog { gauges }
            EventLog(feed: feed, isOpen: $showsLog).reveal(6)
        }
        .onAppear { feed.open() }
        .onDisappear { feed.close() }
    }

    private var chartPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.string("monitor.chart.title")).font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(L10n.string("monitor.chart.goal", model.outputRate)).font(.system(size: 12.5)).monospacedDigit().foregroundStyle(Tone.text(0.7))
            }
            FillIn(delay: 0.25, duration: 0.9) { progress in
                RateChart(
                    shown: feed.history.map(\.outputFPS), captured: feed.history.map(\.captureFPS),
                    goal: Double(model.outputRate), isLive: now != nil, isStarting: model.isRunning
                )
                .mask(alignment: .leading) {
                    GeometryReader { Rectangle().frame(width: $0.size.width * progress) }
                }
            }
            .frame(height: 176)
        }
        .padding(18).frame(maxHeight: .infinity, alignment: .top).panel()
    }

    private var momentPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.string("monitor.moment.title")).font(.system(size: 14, weight: .semibold))
            FillIn(delay: 0.3, duration: 0.7) { FrameTiles(count: model.multiplier, startsReal: showsReal, isOn: now != nil, progress: $0) }
            Text(momentNote)
                .font(.system(size: 12.5)).foregroundStyle(Tone.text(0.72)).padding(.bottom, 3)
            VStack(spacing: 8) {
                HStack {
                    count(Tone.built, now?.flowFrames, L10n.string("monitor.moment.built"))
                    count(Tone.capture, now?.passthroughFrames, L10n.string("monitor.moment.captured"))
                }
                count(Tone.veil(0.2, 0.2), now?.repeatedFrames, L10n.string("monitor.moment.repeated"))
            }
        }
        .padding(18).frame(width: 350).frame(maxHeight: .infinity, alignment: .top).panel()
    }

    /// Screen updates can all fall between two captures; then even the first frame is built.
    private var showsReal: Bool {
        guard model.multiplier > 1, let now else { return true }
        return Double(now.passthroughFrames) > now.captureFPS / 2
    }

    private var momentNote: String {
        if model.multiplier == 1 { return L10n.string("monitor.moment.only_real") }
        return showsReal
            ? L10n.string("monitor.moment.repeats", Int(model.captureRate))
            : L10n.string("monitor.moment.all_built")
    }

    private func count(_ color: Color, _ value: Int?, _ name: String) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text("\(value ?? 0)").fontWeight(.semibold).monospacedDigit()
            Text(name).foregroundStyle(Tone.text(0.76))
            Spacer(minLength: 0)
        }
        .font(.system(size: 13)).accessibilityElement(children: .combine)
    }

    private var gauges: some View {
        let captureGap = 1000 / max(model.captureRate, 1), frameGap = 1000 / Double(max(model.outputRate, 1))
        let memory = Double(ProcessInfo.processInfo.physicalMemory) / 1_048_576
        let search = model.multiplier > 1 ? now.map(\.flowComputeMilliseconds) : nil
        let lost = now.map { $0.captureDrops + $0.visionBusySkipped }
        return HStack(spacing: 14) {
            LoadGauge(
                title: L10n.string("monitor.gauge.motion"), value: search.map { String(format: "%.0f ms", $0) }, share: (search ?? 0) / captureGap,
                words: (L10n.string("monitor.state.in_time"), L10n.string("monitor.state.close"), L10n.string("monitor.state.late")), limits: (0.9, 1.05),
                note: model.multiplier > 1 ? L10n.string("monitor.gauge.motion_note", captureGap) : L10n.string("panel.metric.fg_off")
            ).reveal(2)
            LoadGauge(
                title: L10n.string("monitor.meter.draw"), value: now.map { String(format: "%.1f ms", $0.drawAverageMilliseconds) },
                share: (now?.drawAverageMilliseconds ?? 0) / frameGap,
                words: (L10n.string("monitor.state.in_time"), L10n.string("monitor.state.close"), L10n.string("monitor.state.late")), limits: (0.85, 1),
                note: L10n.string("monitor.gauge.draw_note", frameGap) + (now.map { L10n.string("monitor.gauge.draw_slowest", $0.drawMaxMilliseconds) } ?? "")
            ).reveal(3)
            LoadGauge(
                title: L10n.string("monitor.card.cpu"), value: feed.load.systemCPU >= 0 ? String(format: "%.0f%%", feed.load.systemCPU) : nil,
                share: feed.load.systemCPU / 100,
                words: (L10n.string("monitor.state.low"), L10n.string("monitor.state.busy"), L10n.string("monitor.state.high")), limits: (0.6, 0.85),
                note: L10n.string("monitor.gauge.whole_mac")
            ).reveal(4)
            LoadGauge(
                title: L10n.string("monitor.meter.memory"), value: feed.load.residentMB > 0 ? String(format: "%.0f MB", feed.load.residentMB) : nil,
                share: feed.load.residentMB / memory,
                words: (L10n.string("monitor.state.low"), L10n.string("monitor.state.raised"), L10n.string("monitor.state.high")), limits: (0.1, 0.25),
                note: L10n.string("monitor.gauge.memory_note", memory / 1024)
            ).reveal(5)
            LoadGauge(
                title: L10n.string("monitor.gauge.lost"), value: lost.map { "\($0)" }, share: Double(lost ?? 0) / max(model.captureRate, 1),
                words: (L10n.string("monitor.state.none"), L10n.string("monitor.state.some"), L10n.string("monitor.state.many")), limits: (0.001, 0.2),
                note: L10n.string("monitor.gauge.lost_note")
            ).reveal(6)
        }
    }
}

/// The pipeline's own verdict, in plain words.
@MainActor
private struct MonitorVerdict {
    var line: String
    var color = Tone.text(0.7)

    init(model: PanelModel, stats: PipelineLiveStats?) {
        guard model.isRunning else { line = L10n.string("monitor.verdict.nothing_running"); return }
        guard let stats else { line = L10n.string("monitor.verdict.starting"); return }
        let verdict = stats.verdict
        if verdict.hasPrefix("NOT WORKING") {
            line = stats.localizedVerdict
            color = Tone.problem
        } else if stats.captureFPS < model.captureRate * 0.7 {
            line = L10n.string("monitor.verdict.source_slow", Int(stats.captureFPS.rounded()))
        } else if verdict.hasPrefix("WORKING —"), stats.outputFPS >= Double(model.outputRate) * 0.9 {
            line = L10n.string("monitor.verdict.smooth")
            color = Tone.good
        } else if verdict.hasPrefix("WORKING —") {
            line = L10n.string("monitor.verdict.below_goal")
            color = Tone.warning
        } else {
            line = stats.localizedVerdict
            color = Tone.warning
        }
    }

    /// "PARTIAL — some frames…" without the code word.
    private static func sentence(_ verdict: String) -> String {
        guard let dash = verdict.range(of: " — ") else { return verdict }
        let rest = verdict[dash.upperBound...]
        return rest.prefix(1).uppercased() + rest.dropFirst()
    }
}

// MARK: - Charts

/// One capture's worth of output: the real frame, then the ones built after it.
private struct FrameTiles: View {
    let count: Int
    let startsReal: Bool
    let isOn: Bool
    let progress: Double

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                let isReal = index == 0 && startsReal
                let color = isReal ? Tone.accentFill : Tone.builtFill
                let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
                let arrived = min(max(progress * Double(count + 1) - Double(index), 0), 1)
                VStack(spacing: 5) {
                    Image(systemName: isReal ? "macwindow" : "sparkles").font(.system(size: 16, weight: .medium))
                    Text(isReal ? L10n.string("monitor.tile.real") : L10n.string("monitor.tile.built")).font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Tone.text(isOn ? 1 : 0.55))
                .frame(maxWidth: .infinity).frame(height: 66)
                .background(
                    LinearGradient(
                        colors: isOn ? [color.opacity(0.62), color.opacity(0.3)] : [Tone.veil(0.07, 0.05), Tone.veil(0.03, 0.03)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    in: shape
                )
                .modifier(GlassRim(shape: shape, strength: 0.9))
                .opacity(arrived).scaleEffect(0.85 + 0.15 * arrived)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Two lines over a fade: what reaches the screen, and what the source sent.
private struct RateChart: View {
    let shown: [Double]
    let captured: [Double]
    let goal: Double
    let isLive: Bool
    let isStarting: Bool

    var body: some View {
        let top = max(goal, shown.max() ?? 0, captured.max() ?? 0, 1) * 1.18
        HStack(spacing: 14) {
            GeometryReader { area in
                let y = { (value: Double) in area.size.height * (1 - value / top) }
                ForEach([goal, goal / 2, 0], id: \.self) { value in
                    Rectangle().fill(Tone.veil(0.08, 0.08)).frame(height: 1).position(x: area.size.width / 2, y: y(value) - 0.5)
                }
                if isLive {
                    series(shown, top, Tone.built)
                    series(captured, top, Tone.capture)
                    dot(Tone.built).position(x: area.size.width, y: y(shown.last ?? 0))
                    dot(Tone.capture).position(x: area.size.width, y: y(captured.last ?? 0))
                } else {
                    Text(isStarting ? L10n.string("monitor.chart.waiting_first") : L10n.string("monitor.chart.press_start"))
                        .font(.system(size: 13)).foregroundStyle(Tone.text(0.7))
                        .padding(.horizontal, 10).background(.clear)
                        .position(x: area.size.width / 2, y: y(goal * 0.75))
                }
            }
            GeometryReader { area in
                if isLive {
                    // The labels sit by their lines, but never on each other.
                    let y = { (value: Double) in area.size.height * (1 - value / top) }
                    let upper = min(max(y(shown.last ?? 0), 18), area.size.height - 62)
                    let lower = min(max(y(captured.last ?? 0), upper + 42), area.size.height - 18)
                    label(shown.last, L10n.string("monitor.moment.on_screen"), Tone.built).position(x: 33, y: upper)
                    label(captured.last, L10n.string("monitor.moment.captured"), Tone.capture).position(x: 33, y: lower)
                }
            }
            .frame(width: 66)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLive
            ? L10n.string("monitor.chart.a11y", Int(shown.last ?? 0), Int(captured.last ?? 0), Int(goal))
            : L10n.string("monitor.chart.no_data"))
    }

    private func series(_ values: [Double], _ top: Double, _ color: Color) -> some View {
        ZStack {
            RateLine(values: values, top: top, isClosed: true)
                .fill(LinearGradient(
                    stops: [.init(color: color.opacity(0.2), location: 0), .init(color: color.opacity(0.05), location: 0.45), .init(color: .clear, location: 0.85)],
                    startPoint: .top, endPoint: .bottom
                ))
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.35)], startPoint: .leading, endPoint: .trailing))
            RateLine(values: values, top: top)
                .stroke(
                    LinearGradient(colors: [color.opacity(0.15), color], startPoint: .leading, endPoint: .trailing),
                    style: .init(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                )
        }
    }

    private func dot(_ color: Color) -> some View {
        Circle().fill(.white).frame(width: 7, height: 7).padding(3).background(color, in: Circle())
    }

    private func label(_ value: Double?, _ name: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(Int((value ?? 0).rounded()))").font(.system(size: 17, weight: .semibold)).monospacedDigit().foregroundStyle(color)
            Text(name).font(.system(size: 12)).foregroundStyle(Tone.text(0.75))
        }
        .frame(width: 66, alignment: .leading).fixedSize()
    }
}

/// A smooth line whose newest value is on the right edge; a short history starts part-way in.
private struct RateLine: Shape {
    let values: [Double]
    let top: Double
    var isClosed = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard values.count > 1 else { return path }
        let step = rect.width / Double(MonitorFeed.window - 1)
        let points = values.enumerated().map { index, value in
            CGPoint(x: rect.maxX - step * Double(values.count - 1 - index), y: rect.height * (1 - value / top))
        }
        path.move(to: points[0])
        for (from, to) in zip(points, points.dropFirst()) {
            let middle = (from.x + to.x) / 2
            path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
        }
        if isClosed {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: points[0].x, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

private struct LoadGauge: View {
    let title: String
    /// Nil when there is nothing to measure.
    let value: String?
    let share: Double
    let words: (fine: String, near: String, over: String)
    let limits: (near: Double, over: Double)
    let note: String

    private var state: (word: String, color: Color) {
        if share >= limits.over { return (words.over, Tone.problem) }
        if share >= limits.near { return (words.near, Tone.warning) }
        return (words.fine, Tone.good)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.system(size: 13)).foregroundStyle(Tone.text(0.82))
                Spacer(minLength: 4)
                if value != nil { Text(state.word).font(.system(size: 12, weight: .medium)).foregroundStyle(state.color) }
            }
            Text(value ?? "–").font(.system(size: 21, weight: .semibold)).monospacedDigit()
            GeometryReader { area in
                ZStack(alignment: .leading) {
                    Capsule().fill(Tone.veil(0.1, 0.1))
                    if value != nil {
                        FillIn(delay: 0.4) { progress in
                            Capsule().fill(Tone.accentFill).frame(width: area.size.width * min(max(share, 0), 1) * progress)
                        }
                    }
                }
            }
            .frame(height: 4)
            Text(note).font(.system(size: 11.5)).monospacedDigit().foregroundStyle(Tone.text(0.68)).lineLimit(1).minimumScaleFactor(0.9)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).panel(20)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Event log

private struct EventLog: View {
    enum Filter: CaseIterable {
        case events, all, issues
        var title: String {
            switch self {
            case .events: return L10n.string("monitor.log.filter.events")
            case .all: return L10n.string("monitor.log.filter.all")
            case .issues: return L10n.string("monitor.log.filter.issues")
            }
        }
    }

    let feed: MonitorFeed
    @Binding var isOpen: Bool
    @State private var filter = Filter.events

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    withAnimation(PanelMotion.isStill ? nil : .smooth(duration: 0.3)) { isOpen.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).rotationEffect(.degrees(isOpen ? 90 : 0))
                        Text(L10n.string("monitor.card.log")).font(.system(size: 14, weight: .semibold)).fixedSize()
                        if !isOpen {
                            Text(feed.lines.last { $0.category != "summary" }?.message ?? L10n.string("monitor.log.empty.events"))
                                .font(.system(size: 12.5)).foregroundStyle(Tone.text(0.68)).lineLimit(1)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.string("monitor.card.log")).accessibilityValue(isOpen ? L10n.string("common.open") : L10n.string("common.closed"))
                Spacer(minLength: 0)
                if isOpen {
                    Segmented(items: Filter.allCases.map { ($0, $0.title) }, selection: filter, tint: .plain) { filter = $0 }.fixedSize()
                    RoundButton(symbol: "folder", label: L10n.string("monitor.reveal_logs.help"), diameter: 30, action: showFiles)
                    RoundButton(symbol: "trash", label: L10n.string("monitor.delete_logs_size", savedSize), diameter: 30) { feed.deleteSaved() }
                }
                Text(isOpen ? L10n.string("monitor.save_logs_size", savedSize) : L10n.string("monitor.save_logs")).font(.system(size: 13)).fixedSize()
                SettingToggle(label: L10n.string("monitor.save_logs"), isOn: Binding(get: { feed.savesFiles }, set: feed.setSavesFiles))
            }
            .frame(height: 32)
            if isOpen {
                ScrollView {
                    Text(text).lineSpacing(3).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                .defaultScrollAnchor(.bottom)
                .frame(height: 104)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10).panel(20)
    }

    private var savedSize: String { ByteCountFormatter.string(fromByteCount: feed.savedSize, countStyle: .file) }

    private var text: AttributedString {
        let lines = feed.lines.filter {
            switch filter {
            case .events: return $0.category != "summary"
            case .all: return true
            case .issues: return Self.isIssue($0)
            }
        }
        var result = AttributedString()
        guard !lines.isEmpty else {
            result = AttributedString(filter == .issues ? L10n.string("monitor.log.empty.issues") : L10n.string("monitor.log.empty.events"))
            result.foregroundColor = Tone.text(0.7)
            result.font = .system(size: 12)
            return result
        }
        for (index, line) in lines.suffix(300).enumerated() {
            var time = AttributedString((index == 0 ? "" : "\n") + Self.time.string(from: line.date) + "  ")
            time.foregroundColor = Tone.text(0.6)
            var message = AttributedString("\(line.category)  \(line.message.trimmingCharacters(in: .newlines))")
            message.foregroundColor = Self.isIssue(line) ? Tone.warning : Tone.text(0.85)
            result += time + message
        }
        result.font = .system(size: 11.5, design: .monospaced)
        return result
    }

    private func showFiles() {
        if let url = PipelineLog.shared.fileURL {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            try? FileManager.default.createDirectory(at: PipelineLog.directory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(PipelineLog.directory)
        }
    }

    private static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private static func isIssue(_ line: PipelineLogLine) -> Bool {
        let message = line.message.lowercased()
        if ["fail", "error", "denied", "stall"].contains(where: message.contains) { return true }
        guard line.category == "summary" else { return false }
        return ["not working", "partial", "degraded", "slow"].contains(where: message.contains)
    }
}
