import AppKit
import Foundation

struct Reminder: Codable, Equatable {
    let id: String
    let title: String
    let body: String
    var category: String = "提醒"
    var due: Date? = nil
    var url: String? = nil
    var source: String? = nil
}
struct HelpRequest: Codable {
    let id: String
    let reminderID: String
    let title: String
    let source: String?
    let createdAt: Date
}
struct LocalState: Codable {
    var completed: Set<String> = []
    var snoozed: [String: Date] = [:]
    var lastShown: [String: Date] = [:]
}
enum AppPaths {
    static var base: URL {
        if let override = ProcessInfo.processInfo.environment["DOTBUBBLE_HOME"], !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/DotBubble", isDirectory: true)
    }
    static var feed: URL { base.appendingPathComponent("reminders.json") }
    static var state: URL { base.appendingPathComponent("state.json") }
    static var requests: URL { base.appendingPathComponent("requests", isDirectory: true) }
    static func prepare() throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }
}
final class Inbox {
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    var state = LocalState()
    private(set) var reminders: [Reminder] = []
    init() {
        decoder.dateDecodingStrategy = .iso8601
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do { try AppPaths.prepare() } catch { NSLog("Cannot prepare app storage: %@", error.localizedDescription) }
        if let data = try? Data(contentsOf: AppPaths.state), let decoded = try? decoder.decode(LocalState.self, from: data) { state = decoded }
        reload()
    }
    func reload() {
        guard let data = try? Data(contentsOf: AppPaths.feed),
              let decoded = try? decoder.decode([Reminder].self, from: data) else { return }
        var seen = Set<String>()
        reminders = decoded.filter { !$0.id.isEmpty && !$0.title.isEmpty && seen.insert($0.id).inserted }
    }
    func pending(now: Date = Date()) -> [Reminder] {
        reminders.filter { !state.completed.contains($0.id) && (state.snoozed[$0.id] ?? .distantPast) <= now }
            .sorted { ($0.due ?? .distantFuture, $0.id) < ($1.due ?? .distantFuture, $1.id) }
    }
    func next(now: Date = Date(), minimumRepeat: TimeInterval = 3600) -> Reminder? {
        pending(now: now).first { (state.lastShown[$0.id] ?? .distantPast).addingTimeInterval(minimumRepeat) <= now }
    }
    func save() {
        do { try encoder.encode(state).write(to: AppPaths.state, options: [.atomic]); try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: AppPaths.state.path) }
        catch { NSLog("Cannot save reminder status: %@", error.localizedDescription) }
    }
    func shown(_ id: String) { state.lastShown[id] = Date(); save() }
    func complete(_ id: String) { state.completed.insert(id); state.snoozed.removeValue(forKey: id); save() }
    func snooze(_ id: String, seconds: TimeInterval = 1800) { state.snoozed[id] = Date().addingTimeInterval(seconds); save() }
    func requestHelp(_ reminder: Reminder) throws {
        try FileManager.default.createDirectory(at: AppPaths.requests, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let event = HelpRequest(id: UUID().uuidString, reminderID: reminder.id, title: reminder.title, source: reminder.source, createdAt: Date())
        let path = AppPaths.requests.appendingPathComponent(event.id + ".json")
        try encoder.encode(event).write(to: path, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path.path)
    }
}
final class BubbleWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
final class BubbleView: NSView {
    var onClick: (() -> Void)?
    private var startMouse: NSPoint?
    private var startOrigin: NSPoint?
    private var didDrag = false
    var count = 0 { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill(); dirtyRect.fill()
        let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 6, dy: 6))
        NSColor(red: 0.15, green: 0.22, blue: 0.19, alpha: 1).setFill(); circle.fill()
        NSColor(red: 0.56, green: 0.95, blue: 0.70, alpha: 1).setStroke(); circle.lineWidth = 2; circle.stroke()
        let dot = "●" as NSString
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 24, weight: .medium), .foregroundColor: NSColor(red: 0.56, green: 0.95, blue: 0.70, alpha: 1)]
        let size = dot.size(withAttributes: attrs)
        dot.draw(at: NSPoint(x: (bounds.width-size.width)/2, y: (bounds.height-size.height)/2), withAttributes: attrs)
        if count > 0 {
            let badge = NSBezierPath(ovalIn: NSRect(x: 48, y: 48, width: 21, height: 21))
            NSColor.systemOrange.setFill(); badge.fill()
            let number = String(min(count, 9)) as NSString
            let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.white]
            let s = number.size(withAttributes: a)
            number.draw(at: NSPoint(x: 58.5-s.width/2, y: 58.5-s.height/2), withAttributes: a)
        }
    }
    override func mouseDown(with event: NSEvent) { startMouse = NSEvent.mouseLocation; startOrigin = window?.frame.origin; didDrag = false }
    override func mouseDragged(with event: NSEvent) {
        guard let startMouse, let startOrigin, let window else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x-startMouse.x, dy = current.y-startMouse.y
        if abs(dx)+abs(dy) > 5 { didDrag = true }
        if didDrag { window.setFrameOrigin(NSPoint(x: startOrigin.x+dx, y: startOrigin.y+dy)) }
    }
    override func mouseUp(with event: NSEvent) { if !didDrag { onClick?() }; startMouse = nil; startOrigin = nil }
}

final class DotApp: NSObject, NSApplicationDelegate {
    let inbox = Inbox()
    var orb: BubbleWindow!
    var badge: BubbleView!
    var card: BubbleWindow?
    var item: NSStatusItem!
    var active: Reminder?
    var pausedUntil = Date.distantPast
    var timer: Timer?
    var nextPop = Date()
    let interval: TimeInterval = 1800

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let area = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        orb = makePanel(rect: NSRect(x: area.maxX-90, y: area.minY+100, width: 72, height: 72))
        orb.backgroundColor = .clear
        orb.hasShadow = true
        badge = BubbleView(frame: NSRect(x: 0, y: 0, width: 72, height: 72))
        badge.onClick = { [weak self] in self?.showNext(force: true) }
        orb.contentView = badge
        orb.orderFrontRegardless()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "●"
        let menu = NSMenu()
        menu.addItem(withTitle: "查看提醒", action: #selector(openNext), keyEquivalent: "")
        menu.addItem(withTitle: "暂停气泡 1 小时", action: #selector(pause), keyEquivalent: "")
        menu.addItem(withTitle: "恢复提醒", action: #selector(resume), keyEquivalent: "")
        menu.addItem(withTitle: "打开 ChatGPT", action: #selector(openChat), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 DotBubble", action: #selector(quit), keyEquivalent: "q")
        for menuItem in menu.items { menuItem.target = self }
        item.menu = menu
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer!, forMode: .common)
    }
    func makePanel(rect: NSRect) -> BubbleWindow {
        let w = BubbleWindow(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.isFloatingPanel = true
        w.level = .floating
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        w.hidesOnDeactivate = false; w.isOpaque = false; w.isReleasedWhenClosed = false
        w.isExcludedFromWindowsMenu = true
        return w
    }
    func refresh() {
        inbox.reload(); badge.count = inbox.pending().count
        let hour = Calendar.current.component(.hour, from: Date())
        guard Date() >= pausedUntil, hour >= 8, hour < 22, Date() >= nextPop, card == nil else { return }
        if let r = inbox.next() { show(r); nextPop = Date().addingTimeInterval(interval) }
    }
    @objc func openNext() { showNext(force: true) }
    func showNext(force: Bool) {
        inbox.reload()
        if card != nil { dismiss(); return }
        if let r = inbox.next(minimumRepeat: 120) ?? inbox.pending().first { show(r) } else { show(nil) }
    }
    func label(_ text: String, font: NSFont, color: NSColor = .labelColor) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: text)
        l.font = font; l.textColor = color; l.maximumNumberOfLines = 4
        return l
    }
    func show(_ r: Reminder?) {
        dismiss(); active = r
        let width: CGFloat = 340, height: CGFloat = 212
        let area = orb.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let x = min(max(area.minX+12, orb.frame.maxX-width), area.maxX-width-12)
        let above = orb.frame.maxY+12
        let y = above+height <= area.maxY ? above : max(area.minY+12, orb.frame.minY-height-12)
        let w = makePanel(rect: NSRect(x: x, y: y, width: width, height: height))
        w.backgroundColor = .clear; w.hasShadow = true
        let background = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        background.material = .hudWindow; background.blendingMode = .behindWindow; background.state = .active
        background.wantsLayer = true; background.layer?.cornerRadius = 20; background.layer?.masksToBounds = true
        w.contentView = background
        let kicker = label("●  DOTBUBBLE   /   " + (r?.category ?? "稍后见"), font: .systemFont(ofSize: 11, weight: .semibold), color: .systemGreen)
        let heading = label(r?.title ?? "现在没有待处理的提醒", font: .systemFont(ofSize: 18, weight: .semibold))
        heading.maximumNumberOfLines = 2
        let body = label(r?.body ?? "有新事项的时候，我再来提醒你。", font: .systemFont(ofSize: 13), color: .secondaryLabelColor)
        body.maximumNumberOfLines = 3
        let close = NSButton(title: "×", target: self, action: #selector(dismissAction)); close.isBordered = false
        let row = NSStackView(views: (r == nil || r?.id == "receipt") ? [button("知道了", #selector(dismissAction))] : [button("已处理", #selector(complete)), button("30 分钟后", #selector(snooze)), button("请 Dot 帮忙", #selector(openReminder))])
        row.orientation = .horizontal; row.spacing = 6; row.distribution = .fillProportionally
        for v in [kicker, heading, body, row, close] { v.translatesAutoresizingMaskIntoConstraints = false; background.addSubview(v) }
        NSLayoutConstraint.activate([
            kicker.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 18), kicker.topAnchor.constraint(equalTo: background.topAnchor, constant: 17),
            close.topAnchor.constraint(equalTo: background.topAnchor, constant: 12), close.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -13),
            heading.leadingAnchor.constraint(equalTo: kicker.leadingAnchor), heading.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -18), heading.topAnchor.constraint(equalTo: kicker.bottomAnchor, constant: 11),
            body.leadingAnchor.constraint(equalTo: kicker.leadingAnchor), body.trailingAnchor.constraint(equalTo: heading.trailingAnchor), body.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 8),
            row.leadingAnchor.constraint(equalTo: kicker.leadingAnchor), row.trailingAnchor.constraint(lessThanOrEqualTo: heading.trailingAnchor), row.bottomAnchor.constraint(equalTo: background.bottomAnchor, constant: -16)
        ])
        card = w; w.alphaValue = 0; w.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in ctx.duration = 0.18; w.animator().alphaValue = 1 }
        if let r, r.id != "receipt" { inbox.shown(r.id) }
        DispatchQueue.main.asyncAfter(deadline: .now()+70) { [weak self, weak w] in
            if let w, self?.card === w { self?.dismiss() }
        }
    }
    func button(_ title: String, _ action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action); b.bezelStyle = .rounded; b.controlSize = .small; return b
    }
    func dismiss() { card?.orderOut(nil); card = nil; active = nil }
    @objc func dismissAction() { dismiss() }
    @objc func complete() { if let r = active { inbox.complete(r.id) }; dismiss(); badge.count = inbox.pending().count }
    @objc func snooze() { if let r = active { inbox.snooze(r.id) }; dismiss(); badge.count = inbox.pending().count }
    @objc func openReminder() {
        guard let r = active else { openChat(); dismiss(); return }
        do {
            try inbox.requestHelp(r)
            inbox.snooze(r.id, seconds: 3600)
            dismiss()
            badge.count = inbox.pending().count
            let receipt = Reminder(id: "receipt", title: "收到，已加入协助队列", body: "连接的助手将在下次同步时查看。没有自动发送任何邮件。", category: "请求已记录")
            show(receipt)
            DispatchQueue.main.asyncAfter(deadline: .now()+3) { [weak self] in if self?.active?.id == "receipt" { self?.dismiss() } }
        } catch {
            let alert = NSAlert(); alert.messageText = "无法记录协助请求"; alert.informativeText = error.localizedDescription; alert.runModal()
        }
    }
    @objc func openChat() { if let url = URL(string: "https://chatgpt.com/") { NSWorkspace.shared.open(url) } }
    @objc func pause() { pausedUntil = Date().addingTimeInterval(3600); dismiss() }
    @objc func resume() { pausedUntil = .distantPast; nextPop = Date(); refresh() }
    @objc func quit() { NSApplication.shared.terminate(nil) }
}

if CommandLine.arguments.contains("--self-test") {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("dotbubble-test-" + UUID().uuidString)
    setenv("DOTBUBBLE_HOME", dir.path, 1)
    defer { try? FileManager.default.removeItem(at: dir) }
    try AppPaths.prepare()
    let a = Reminder(id: "a", title: "Test", body: "Synthetic only", due: Date().addingTimeInterval(600))
    let b = Reminder(id: "b", title: "Later", body: "Synthetic only")
    let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
    try encoder.encode([a,b,a]).write(to: AppPaths.feed)
    let inbox = Inbox()
    precondition(inbox.pending().map(\.id) == ["a","b"])
    inbox.shown("a"); precondition(inbox.next()?.id == "b")
    inbox.snooze("b", seconds: 60); precondition(inbox.pending().map(\.id) == ["a"])
    inbox.complete("a"); precondition(Inbox().pending().isEmpty)
    try inbox.requestHelp(b)
    let requestFiles = try FileManager.default.contentsOfDirectory(at: AppPaths.requests, includingPropertiesForKeys: nil)
    precondition(requestFiles.count == 1)
    print("PASS: ordering, deduplication, cooldown, snooze, persistence, help queue")
} else {
    let app = NSApplication.shared
    let delegate = DotApp()
    app.delegate = delegate
    app.run()
}
