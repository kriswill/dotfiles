import SwiftUI
import UserNotifications

struct Report: Decodable {
    let checkedAt: String
    let results: [Pin]
    let newUpdates: [String]?  // Absent in reports from the original CLI.

    var updates: [Pin] { results.filter { $0.status == .update } }
    var failures: [Pin] { results.filter { $0.status == .error } }
    var timestamp: String {
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return format.date(from: checkedAt)?.formatted(date: .abbreviated, time: .shortened) ?? checkedAt
    }
}

struct Pin: Decodable, Identifiable {
    enum Status: String, Decodable {
        case update, current, error

        var title: String {
            switch self {
            case .update: return "Updates"
            case .current: return "Up to date"
            case .error: return "Check failed"
            }
        }
    }
    let name, file, kind, current: String
    let repo, latest, error, url: String?
    let status: Status
    var id: String { name }
    var upstream: URL? {
        guard let url, let link = URL(string: url), link.scheme == "https" else { return nil }
        return link
    }
    var style: (symbol: String, color: Color, action: String) {
        switch kind {
        case "ref": return ("arrow.triangle.branch", .teal, "Compare commits")
        case "sha256sums": return ("checkmark.shield.fill", .orange, "View checksums")
        case "tags": return ("tag.fill", .indigo, "View tag")
        default: return ("shippingbox.fill", .blue, "View release")
        }
    }
    func short(_ value: String) -> String {
        switch kind {
        case "ref": return String(value.prefix(9))
        case "sha256sums": return String(value.dropFirst(7).prefix(9)) + "…"
        default: return value
        }
    }
}

@main
struct PinWatch: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate

    var body: some Scene {
        Window("Pin Watch", id: "report") {
            ReportWindow()
                .frame(minWidth: 620, minHeight: 390)
        }
        .defaultSize(width: 700, height: 640)
        .windowResizability(.contentMinSize)
    }
}

// Keep the window useful even if macOS notifications are disabled. A click
// reactivates this same single-window app, including after it has quit.
final class Delegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification)
        async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await MainActor.run {
            NSApp.activate()
            NSApp.windows.first(where: { $0.canBecomeMain })?.makeKeyAndOrderFront(nil)
        }
    }

    static func notify(_ names: [String]) async throws {
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert]) else { return }
        let content = UNMutableNotificationContent()
        content.title = names.count == 1 ? "1 new pin update" : "\(names.count) new pin updates"
        content.body = names.prefix(4).joined(separator: ", ") + (names.count > 4 ? " and \(names.count - 4) more" : "")
        try await center.add(UNNotificationRequest(identifier: "updates", content: content, trigger: nil))
    }
}

final class ReportModel: ObservableObject {
    @Published var report: Report?
    @Published var problem: String?
    @Published var query = ""
    @Published var showAll = false

    lazy var cache: URL = {
        let env = ProcessInfo.processInfo.environment
        if let file = env["PIN_WATCH_REPORT"] { return URL(filePath: file) }
        let root = env["XDG_CACHE_HOME"].map { URL(filePath: $0) } ?? URL.homeDirectory.appending(path: ".cache")
        return root.appending(path: "pin-watch/report.json")
    }()

    func load(_ url: URL) {
        do {
            report = try JSONDecoder().decode(Report.self, from: Data(contentsOf: url))
        } catch {
            report = nil
            problem = (error as? CocoaError)?.code == .fileReadNoSuchFile
                ? "Run pin-watch --notify to create the first report."
                : "Could not read \(url.path): \(error.localizedDescription)"
        }
    }
}

struct ReportWindow: View {
    @StateObject private var model = ReportModel()
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(spacing: 0) {
            if let report = model.report {
                header(report)
                rows(report).id(report.checkedAt)
                Divider()
                HStack {
                    Label("\(report.results.count) pins checked", systemImage: "clock")
                    Text("·  \(report.timestamp)")
                    Spacer()
                    Button("Done") { dismissWindow(id: "report") }
                        .keyboardShortcut(.defaultAction)
                }
                .font(.callout).foregroundStyle(.secondary)
                .padding(.horizontal, 22).padding(.vertical, 12)
            } else if let problem = model.problem {
                ContentUnavailableView("Report unavailable", systemImage: "tray", description: Text(problem))
            }
        }
        .searchable(text: $model.query, prompt: "Filter pins")
        .onAppear { model.load(model.cache) }
        .onChange(of: phase) {
            if phase == .active { model.load(model.cache) }
        }
        // Only the launchd check opens the report as a document. Plain launches
        // and clicks on a delivered notification must never send another alert.
        .onOpenURL { url in
            guard url.isFileURL, url.lastPathComponent == "report.json" else { return }
            model.query = ""
            model.showAll = false
            model.cache = url
            model.load(url)
            if let names = model.report?.newUpdates, !names.isEmpty {
                Task {
                    do { try await Delegate.notify(names) }
                    catch { NSLog("Pin Watch notification: %@", error.localizedDescription) }
                }
            }
        }
    }

    private func header(_ report: Report) -> some View {
        let count = report.updates.count
        let fresh = report.newUpdates?.count ?? 0
        return HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 68, height: 68)
            VStack(alignment: .leading, spacing: 4) {
                Text(count == 1 ? "1 update available" : "\(count) updates available")
                    .font(.title.bold())
                HStack(spacing: 10) {
                    if fresh > 0 {
                        Text("\(fresh) new").foregroundStyle(.blue).bold()
                    }
                    Text("\(report.results.count - count - report.failures.count) up to date")
                    if !report.failures.isEmpty {
                        Text("\(report.failures.count) failed").foregroundStyle(.orange)
                    }
                }.foregroundStyle(.secondary)
            }
            Spacer()
            Picker("Show", selection: $model.showAll) {
                Text("Changes").tag(false)
                Text("All pins").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
        }
        .padding(.leading, 14).padding(.trailing, 22).padding(.vertical, 10)
    }

    private func rows(_ report: Report) -> some View {
        let fresh = Set(report.newUpdates ?? [])
        let query = model.query
        let pins = report.results.filter {
            query.isEmpty || "\($0.name) \($0.repo ?? "") \($0.file)".localizedCaseInsensitiveContains(query)
        }
        // Stable sort: new targets first, then the other pending updates.
        let ordered = pins.sorted { fresh.contains($0.name) && !fresh.contains($1.name) }
        return List {
            ForEach([Pin.Status.update, .error, .current], id: \.self) { status in
                let group = ordered.filter { $0.status == status }
                if !group.isEmpty && (model.showAll || status != .current) {
                    Section(status.title) {
                        ForEach(group) { pin in
                            PinRow(pin: pin, fresh: fresh.contains(pin.name))
                        }
                    }
                }
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: true))
        .overlay {
            if !pins.contains(where: { model.showAll || $0.status != .current }) {
                if query.isEmpty {
                    ContentUnavailableView("All pins up to date", systemImage: "checkmark.circle")
                } else {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
    }
}

struct PinRow: View {
    let pin: Pin
    let fresh: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: pin.style.symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(pin.style.color)
                .frame(width: 34, height: 34)
                .background(pin.style.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                .accessibilityLabel(pin.kind)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(pin.name).fontWeight(.semibold)
                    if fresh {
                        Circle().fill(.blue).frame(width: 7, height: 7).accessibilityLabel("New")
                    }
                }
                Text(pin.repo ?? pin.upstream?.host() ?? pin.file).font(.caption).foregroundStyle(.secondary)
            }.lineLimit(1).help(pin.file)
            Spacer()
            if let error = pin.error {
                Text(error).lineLimit(2).foregroundStyle(.orange).help(error).frame(maxWidth: 300, alignment: .trailing)
            } else {
                Text(pin.short(pin.current)).foregroundStyle(.secondary).help(pin.current)
                if pin.status == .update, let latest = pin.latest {
                    Image(systemName: "arrow.right").foregroundStyle(.tertiary)
                    Text(pin.short(latest)).fontWeight(.semibold).foregroundStyle(.blue)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(.blue.opacity(0.1), in: Capsule()).help(latest)
                        .frame(width: 112, alignment: .leading)
                } else {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                if let url = pin.upstream {
                    Link(destination: url) { Image(systemName: "arrow.up.right.square").font(.title3) }
                        .help(pin.style.action).accessibilityLabel(pin.style.action + " for " + pin.name)
                }
            }
        }
        .monospacedDigit().padding(.vertical, 6).padding(.horizontal, 5)
        .contentShape(Rectangle())
        .contextMenu {
            if let url = pin.upstream { Link(pin.style.action, destination: url) }
            Button("Copy source location") { copy(pin.file) }
            Button("Copy pinned value") { copy(pin.current) }
            if let latest = pin.latest { Button("Copy upstream value") { copy(latest) } }
        }
    }

    private func copy(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}
