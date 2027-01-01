import AppKit
import SwiftUI
import Foundation
import ServiceManagement
import ImageIO
import UniformTypeIdentifiers

struct Reminder: Codable, Equatable {
    let id: String
    let title: String
    let body: String
    var category: String = "提醒"
    var due: Date? = nil
    var url: String? = nil
    var source: String? = nil
    var priority: Int? = nil // 0 low, 1 normal, 2 high; older feeds default to normal.
    var startsAt: Date? = nil
    var priorityValue: Int { min(2, max(0, priority ?? 1)) }
    var speechText: String {
        let compact = title.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return compact.count > 56 ? String(compact.prefix(55)) + "…" : compact
    }
    func assistancePrompt(for request: HelpRequest) -> String? {
        guard request.reminderID == id, let uuid = UUID(uuidString: request.id) else { return nil }
        let details = body.trimmingCharacters(in:.whitespacesAndNewlines)
        return "请帮我处理这项桌宠待办："+title+(details.isEmpty ? "" : "\n"+details)
            + "\n\nDotBubble 协助编号: "+uuid.uuidString.lowercased()
            + "\n请在实际回复后同步这一条协助请求，不要将待办标记完成。"
    }
    func matches(_ query: String, category selected: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return (selected.isEmpty || category == selected) &&
            (q.isEmpty || [title, body, category].contains { $0.localizedCaseInsensitiveContains(q) })
    }
    func dueLabel(now: Date = Date()) -> String? {
        guard let due else { return nil }
        if due < now { return "已逾期" }
        return due.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }
}
extension Reminder {
    enum CodingKeys: String, CodingKey { case id, title, body, category, due, url, source, priority, startsAt }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        body = try c.decode(String.self, forKey: .body)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "提醒"
        due = try c.decodeIfPresent(Date.self, forKey: .due)
        url = try c.decodeIfPresent(String.self, forKey: .url)
        source = try c.decodeIfPresent(String.self, forKey: .source)
        priority = try c.decodeIfPresent(Int.self, forKey: .priority)
        startsAt = try c.decodeIfPresent(Date.self, forKey: .startsAt)
    }
}
enum AssistanceStatus: Equatable {
    case none, queued, handled
}
struct HelpRequest: Codable {
    let id: String
    let reminderID: String
    let title: String
    let source: String?
    let createdAt: Date
}
struct NotificationPreferences: Equatable {
    var interval: Int = 3
    var activeStart: Int = 8
    var activeEnd: Int = 22
    var popupSeconds: Int = 15
    var automatic: Bool = true
    var appearance: String = "dark"
    var chatter: Bool = true
    var idleMotion: Bool = true
    static let intervals = [1, 3, 5, 10, 15, 30, 60, 120]
    static let durations = [10, 15, 30]
    static func allowed(hour: Int, start: Int, end: Int) -> Bool {
        if start == end { return true }
        return start < end ? hour >= start && hour < end : hour >= start || hour < end
    }
    static func load(_ defaults: UserDefaults = .standard) -> NotificationPreferences {
        let interval = Int(defaults.double(forKey: "popupInterval") / 60)
        let start = defaults.object(forKey: "activeStart") as? Int ?? 8
        let end = defaults.object(forKey: "activeEnd") as? Int ?? 22
        let duration = defaults.object(forKey: "popupSeconds") as? Int ?? 15
        return NotificationPreferences(interval: intervals.contains(interval) ? interval : 3,
            activeStart: (0...23).contains(start) ? start : 8, activeEnd: (0...23).contains(end) ? end : 22,
            popupSeconds: durations.contains(duration) ? duration : 15,
            automatic: defaults.object(forKey: "automaticPopups") as? Bool ?? true,
            appearance: ["dark","light","system"].contains(defaults.string(forKey: "appearance") ?? "") ? defaults.string(forKey: "appearance")! : "dark",
            chatter: defaults.object(forKey: "companionChatter") as? Bool ?? true,
            idleMotion: defaults.object(forKey: "companionIdleMotion") as? Bool ?? true)
    }
    func save(_ defaults: UserDefaults = .standard) {
        defaults.set(interval * 60, forKey: "popupInterval")
        defaults.set(activeStart, forKey: "activeStart"); defaults.set(activeEnd, forKey: "activeEnd")
        defaults.set(popupSeconds, forKey: "popupSeconds"); defaults.set(automatic, forKey: "automaticPopups"); defaults.set(appearance, forKey: "appearance")
        defaults.set(chatter, forKey: "companionChatter"); defaults.set(idleMotion, forKey: "companionIdleMotion")
    }
    var windowLabel: String {
        if !automatic { return "仅手动打开" }
        if activeStart == activeEnd { return "全天可提醒" }
        return String(format: "%02d:00–%02d:00", activeStart, activeEnd)
    }
}
enum CompanionPolicy {
    static func repeatGap(for intervalMinutes: Int) -> TimeInterval { TimeInterval(max(2,intervalMinutes*2)*60) }
    static let minimumSpeechGap: TimeInterval = 40
    static let chatterRange: ClosedRange<Double> = 65...135
    static let lines = [
        "我偷偷伸个懒腰，再陪你一会儿。",
        "嘿，我还在这儿呢。",
        "我偷偷探个头。",
        "嗯……再发一小会儿呆。",
        "我动一动，继续待机！",
        "有需要就叫我，我在旁边。",
        "偶尔喝口水，也挺不错。",
        "小小休息一下也没关系。",
        "今天的我，正在角落里营业。",
        "我来露个面，嘻嘻。"
    ]
    static func maySpeak(now: Date,last: Date) -> Bool { now.timeIntervalSince(last) >= minimumSpeechGap }
}
enum OrbPose: CaseIterable { case normal, blink, glanceLeft, glanceRight, bob }
struct SyncHeartbeat: Codable, Equatable {
    let checkedAt: Date
    let status: String
}
struct HistoryEntry: Codable, Equatable, Identifiable {
    var reminder: Reminder
    var completedAt: Date?
    var id: String { reminder.id }
}
struct LocalState: Codable {
    var completed: Set<String> = []
    var snoozed: [String: Date] = [:]
    var lastShown: [String: Date] = [:]
    var history: [HistoryEntry] = []
    enum CodingKeys: String, CodingKey { case completed, snoozed, lastShown, history }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        completed = try c.decodeIfPresent(Set<String>.self, forKey: .completed) ?? []
        snoozed = try c.decodeIfPresent([String: Date].self, forKey: .snoozed) ?? [:]
        lastShown = try c.decodeIfPresent([String: Date].self, forKey: .lastShown) ?? [:]
        history = try c.decodeIfPresent([HistoryEntry].self, forKey: .history) ?? []
    }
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
    static var heartbeat: URL { base.appendingPathComponent("sync-status.json") }
    static var manual: URL { base.appendingPathComponent("manual-reminders.json") }
    static var state: URL { base.appendingPathComponent("state.json") }
    static var skin: URL { base.appendingPathComponent("companion-skin.json") }
    static var requests: URL { base.appendingPathComponent("requests", isDirectory: true) }
    static var handled: URL { base.appendingPathComponent("handled", isDirectory: true) }
    static func prepare() throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }
}
// The imported bytes and settings stay together in one atomic, local-only file.
// No path to the original file, URL, or user content is sent to any producer.
struct PetSkin: Codable, Equatable {
    var enabled = false
    var size = 64
    var data: Data? = nil
    static let sizes = [48, 64, 80, 96]
    static let maxBytes = 10 * 1024 * 1024
    var displaySize: CGFloat { enabled && data != nil ? CGFloat(Self.sizes.contains(size) ? size : 64) : 48 }
    static func load() -> PetSkin {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: AppPaths.skin.path),
              let length = attrs[.size] as? NSNumber, length.int64Value <= 15 * 1024 * 1024,
              let bytes = try? Data(contentsOf: AppPaths.skin),
              let saved = try? JSONDecoder().decode(PetSkin.self, from: bytes) else { return PetSkin() }
        var result = saved
        if !sizes.contains(result.size) { result.size = 64 }
        if let data = result.data, (try? PetImage(data)) == nil { return PetSkin() }
        if result.data == nil { result.enabled = false }
        return result
    }
    func save() throws {
        try AppPaths.prepare()
        let bytes = try JSONEncoder().encode(self)
        try bytes.write(to: AppPaths.skin, options: .atomic)
    }
    static func imported(from url: URL, size: Int) throws -> PetSkin {
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let count = values.fileSize, count > 0, count <= maxBytes else {
            throw PetImage.error("请选择不超过 10 MB 的本地图片。")
        }
        let bytes = try Data(contentsOf: url)
        _ = try PetImage(bytes)
        return PetSkin(enabled:true,size:sizes.contains(size) ? size : 64,data:bytes)
    }
}
struct PetImage {
    let image: NSImage
    let still: NSImage
    let animated: Bool
    let format: String
    static func error(_ message: String) -> NSError {
        NSError(domain:"DotBubble.PetSkin",code:1,userInfo:[NSLocalizedDescriptionKey:message])
    }
    init(_ data: Data) throws {
        guard !data.isEmpty, data.count <= PetSkin.maxBytes,
              let source = CGImageSourceCreateWithData(data as CFData,nil),
              CGImageSourceGetStatus(source) == .statusComplete,
              let identifier = CGImageSourceGetType(source) as String?,
              ["public.png","public.jpeg","com.compuserve.gif"].contains(identifier) else {
            throw Self.error("图片损坏或格式不支持，请选择 PNG、JPG 或 GIF（10 MB 以内）。")
        }
        let count = CGImageSourceGetCount(source)
        guard count > 0, count <= 150, count == 1 || identifier == "com.compuserve.gif" else {
            throw Self.error("动图请使用 GIF，最多 150 帧。")
        }
        var decodedPixels: Int64 = 0
        for index in 0..<count {
            guard let props = CGImageSourceCopyPropertiesAtIndex(source,index,nil) as? [CFString:Any],
                  let w = props[kCGImagePropertyPixelWidth] as? Int,
                  let h = props[kCGImagePropertyPixelHeight] as? Int,
                  w > 0, h > 0, w <= 2048, h <= 2048 else {
                throw Self.error("图片每边最多 2048 像素。")
            }
            decodedPixels += Int64(w) * Int64(h)
            guard decodedPixels <= 48_000_000 else { throw Self.error("动图过大，请缩小尺寸或减少帧数。") }
        }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:2048] as CFDictionary
        guard let first = CGImageSourceCreateThumbnailAtIndex(source,0,options), let original = NSImage(data:data) else {
            throw Self.error("无法打开图片。")
        }
        if count > 1 {
            guard original.representations.contains(where: {
                ($0 as? NSBitmapImageRep)?.value(forProperty:.frameCount) as? Int == count
            }) else { throw Self.error("无法加载 GIF 的全部帧。") }
        }
        image = original
        still = NSImage(cgImage:first,size:NSSize(width:first.width,height:first.height))
        animated = count > 1
        format = identifier == "com.compuserve.gif" ? "GIF" : identifier == "public.png" ? "PNG" : "JPG"
    }
}

final class Inbox {
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    var state = LocalState()
    private(set) var reminders: [Reminder] = []
    private var feedReminders: [Reminder] = []
    private var manualReminders: [Reminder] = []
    private var manualReadable = true
    private var feedReadable = true
    private var stateReadable = true
    private(set) var stateIssue: String? = nil
    static let manualPrefix = "manual:"
    func isManual(_ reminder: Reminder) -> Bool { manualReminders.contains { $0.id == reminder.id } }
    init() {
        decoder.dateDecodingStrategy = .iso8601
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do { try AppPaths.prepare() } catch { NSLog("Cannot prepare app storage: %@", error.localizedDescription) }
        do { let data = try Data(contentsOf: AppPaths.state); state = try decoder.decode(LocalState.self, from: data) }
        catch {
            if (error as NSError).code != NSFileReadNoSuchFileError {
                stateReadable = false; stateIssue = "状态文件无法读取，已保留原文件"
            }
        }
        reload()
        // Migrate completed IDs from versions before history when the source item is still present.
        let known = Set(state.history.map(\.id))
        let missing = reminders.filter { state.completed.contains($0.id) && !known.contains($0.id) }
        if !missing.isEmpty { state.history.append(contentsOf: missing.map { HistoryEntry(reminder: $0, completedAt: nil) }); save() }
    }
    func reload() {
        do {
            let data = try Data(contentsOf: AppPaths.feed)
            let decoded = try decoder.decode([Reminder].self, from: data)
            var seen = Set<String>()
            feedReminders = decoded.filter { !$0.id.isEmpty && !$0.title.isEmpty && seen.insert($0.id).inserted }
            feedReadable = true
        } catch { feedReadable = (error as NSError).code == NSFileReadNoSuchFileError && feedReminders.isEmpty }

        do {
            let data = try Data(contentsOf: AppPaths.manual)
            let decoded = try decoder.decode([Reminder].self, from: data)
            var seen = Set<String>()
            guard decoded.allSatisfy({ $0.id.hasPrefix(Self.manualPrefix) && !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && seen.insert($0.id).inserted }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            manualReminders = decoded
            manualReadable = true
        } catch {
            if (error as NSError).domain == NSCocoaErrorDomain && (error as NSError).code == NSFileReadNoSuchFileError {
                manualReminders = []; manualReadable = true
            } else {
                // Keep the last readable snapshot, and never overwrite a damaged file.
                manualReadable = false
                NSLog("Manual reminders cannot be read: %@", error.localizedDescription)
            }
        }
        merge()
    }
    private func merge() {
        let localIDs = Set(manualReminders.map(\.id))
        reminders = manualReminders + feedReminders.filter { !localIDs.contains($0.id) }
    }
    private func writeManual(_ updated: [Reminder]) throws {
        guard manualReadable else { throw CocoaError(.fileReadCorruptFile) }
        try AppPaths.prepare()
        try encoder.encode(updated).write(to: AppPaths.manual, options: [.atomic])
        // The containing directory is private. A chmod failure should not make a committed write appear failed.
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: AppPaths.manual.path)
        manualReminders = updated
        merge()
    }
    @discardableResult
    func saveManual(id: String? = nil, title: String, body: String, category: String, due: Date?, priority: Int? = nil, startsAt: Date? = nil) throws -> Reminder {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 120, body.count <= 1000 else { throw CocoaError(.validationMissingMandatoryProperty) }
        guard startsAt == nil || due == nil || startsAt! <= due! else {
            throw NSError(domain: "DotBubble", code: 2, userInfo: [NSLocalizedDescriptionKey: "开始提醒时间不能晚于计划截止。"])
        }
        reload()
        let label = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let reminder = Reminder(id: id ?? Self.manualPrefix + UUID().uuidString.lowercased(),
            title: trimmed, body: body.trimmingCharacters(in: .whitespacesAndNewlines),
            category: label.isEmpty ? "个人" : label, due: due, source: "local:manual", priority: priority, startsAt: startsAt)
        var updated = manualReminders
        if let id {
            guard let index = updated.firstIndex(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
            updated[index] = reminder
        } else {
            updated.append(reminder)
        }
        try writeManual(updated)
        return reminder
    }
    func deleteManual(_ id: String) throws {
        guard stateReadable else { throw CocoaError(.fileReadCorruptFile) }
        reload()
        guard manualReminders.contains(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
        guard !pendingHelpIDs().contains(id) else { throw NSError(domain: "DotBubble", code: 1, userInfo: [NSLocalizedDescriptionKey: "这条待办正在等待协助，处理后再删除。"]) }
        try writeManual(manualReminders.filter { $0.id != id })
        state.completed.remove(id); state.snoozed.removeValue(forKey: id); state.lastShown.removeValue(forKey: id); state.history.removeAll { $0.id == id }; save()
    }
    func pending(now: Date = Date()) -> [Reminder] {
        reminders.filter { !state.completed.contains($0.id) && (state.snoozed[$0.id] ?? .distantPast) <= now && ($0.startsAt ?? .distantPast) <= now }
            .sorted {
                let left = (($0.due ?? .distantFuture) < now ? 0 : 1, -$0.priorityValue, $0.due ?? .distantFuture, $0.id)
                let right = (($1.due ?? .distantFuture) < now ? 0 : 1, -$1.priorityValue, $1.due ?? .distantFuture, $1.id)
                return left < right
            }
    }
    func deferred(now: Date = Date()) -> [Reminder] {
        reminders.filter { !state.completed.contains($0.id) && ((state.snoozed[$0.id] ?? .distantPast) > now || ($0.startsAt ?? .distantPast) > now) }
            .sorted { (max(state.snoozed[$0.id] ?? .distantPast, $0.startsAt ?? .distantPast), $0.id) <
                (max(state.snoozed[$1.id] ?? .distantPast, $1.startsAt ?? .distantPast), $1.id) }
    }
    func next(now: Date = Date(), minimumRepeat: TimeInterval = 3600) -> Reminder? {
        pending(now: now).first { (state.lastShown[$0.id] ?? .distantPast).addingTimeInterval(minimumRepeat) <= now }
    }
    func nextCompanion(now: Date = Date(),minimumRepeat: TimeInterval) -> Reminder? {
        // Pending order breaks ties; rotate by least recently shown to avoid starving lower-priority tasks.
        let eligible = pending(now:now).filter { (state.lastShown[$0.id] ?? .distantPast).addingTimeInterval(minimumRepeat) <= now }
        return eligible.enumerated().min {
            let a = state.lastShown[$0.element.id] ?? .distantPast, b = state.lastShown[$1.element.id] ?? .distantPast
            return a == b ? $0.offset < $1.offset : a < b
        }?.element
    }
    @discardableResult
    func save() -> Bool {
        guard stateReadable else { return false }
        do {
            try encoder.encode(state).write(to: AppPaths.state, options: [.atomic])
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: AppPaths.state.path)
            stateIssue = nil; return true
        } catch { stateIssue = "状态保存失败，原记录已保留"; return false }
    }
    func shown(_ id: String) { let before = state; state.lastShown[id] = Date(); if !save() { state = before } }
    func syncLabel(now: Date = Date()) -> String {
        if let issue = stateIssue { return issue }
        if !manualReadable { return "个人待办文件异常 · 已保留" }
        if !feedReadable { return "同步数据异常 · 显示上次内容" }
        if let data = try? Data(contentsOf: AppPaths.heartbeat),
           let status = try? decoder.decode(SyncHeartbeat.self, from: data) {
            let label = status.checkedAt.formatted(.dateTime.month().day().hour().minute())
            if status.status != "ok" { return "同步未成功 · " + label }
            if now.timeIntervalSince(status.checkedAt) > 3*3600 { return "同步可能已暂停 · " + label }
            return "最近同步 " + label
        }
        if let attrs = try? FileManager.default.attributesOfItem(atPath: AppPaths.feed.path), let modified = attrs[.modificationDate] as? Date {
            return "数据更新 " + modified.formatted(.dateTime.month().day().hour().minute()) + " · 未连接回执"
        }
        return "仅本地待办 · 等待首次同步"
    }
    func complete(_ id: String) {
        guard let r = reminders.first(where: { $0.id == id }), !state.completed.contains(id) else { return }
        let before = state
        state.completed.insert(id); state.snoozed.removeValue(forKey: id)
        state.history.removeAll { $0.id == id }
        state.history.insert(HistoryEntry(reminder: r, completedAt: Date()), at: 0)
        if !save() { state = before }
    }
    func restore(_ id: String) {
        guard reminders.contains(where: { $0.id == id }) else { return }
        let before = state
        state.completed.remove(id); state.snoozed.removeValue(forKey: id); state.lastShown.removeValue(forKey: id)
        state.history.removeAll { $0.id == id }; if !save() { state = before }
    }
    func history() -> [HistoryEntry] {
        state.history.filter { state.completed.contains($0.id) }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }
    func snooze(_ id: String, seconds: TimeInterval = 1800) {
        let before = state; state.snoozed[id] = Date().addingTimeInterval(seconds); if !save() { state = before }
    }
    func helpEvents(in directory: URL) -> [HelpRequest] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { url in
            guard url.pathExtension == "json", let data = try? Data(contentsOf: url),
                  let request = try? decoder.decode(HelpRequest.self, from: data) else { return nil }
            return request
        }
    }
    func pendingHelpIDs() -> Set<String> { Set(helpEvents(in: AppPaths.requests).map(\.reminderID)) }
    func assistancePrompt(for reminder: Reminder) -> String? {
        let matches = helpEvents(in: AppPaths.requests).filter { $0.reminderID == reminder.id }
        guard matches.count == 1, let request = matches.first else { return nil }
        return reminder.assistancePrompt(for: request)
    }
    func helpSnapshot() -> [String: AssistanceStatus] {
        var result: [String: AssistanceStatus] = [:]
        for event in helpEvents(in: AppPaths.handled) { result[event.reminderID] = .handled }
        for event in helpEvents(in: AppPaths.requests) { result[event.reminderID] = .queued }
        return result
    }
    func helpStatus(for id: String) -> AssistanceStatus { helpSnapshot()[id] ?? .none }
    func requestHelp(_ reminder: Reminder) throws {
        guard !pendingHelpIDs().contains(reminder.id) else { return }
        try FileManager.default.createDirectory(at: AppPaths.requests, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let event = HelpRequest(id: UUID().uuidString.lowercased(), reminderID: reminder.id, title: reminder.title, source: reminder.source, createdAt: Date())
        let path = AppPaths.requests.appendingPathComponent(event.id + ".json")
        try encoder.encode(event).write(to: path, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path.path)
    }
}
enum SpeechTail { case left, right, top, bottom }
struct SpeechPlacement {
    var rect: NSRect
    var tail: SpeechTail
    var anchor: CGFloat
}
enum PanelPlacement {
    static func closest(_ point: NSPoint, areas: [NSRect]) -> NSRect {
        let fallback = NSRect(x: 0, y: 0, width: 1200, height: 800)
        func distance(_ rect: NSRect) -> CGFloat {
            let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
            let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
            return dx*dx + dy*dy
        }
        return areas.min { distance($0) < distance($1) } ?? fallback
    }
    static func clamp(_ rect: NSRect, to area: NSRect, margin: CGFloat = 0) -> NSRect {
        let w = min(rect.width, max(1, area.width - 2*margin))
        let h = min(rect.height, max(1, area.height - 2*margin))
        return NSRect(x: min(max(rect.minX, area.minX + margin), area.maxX - w - margin),
                      y: min(max(rect.minY, area.minY + margin), area.maxY - h - margin), width: w, height: h)
    }
    static func speech(near orb: NSRect, width: CGFloat, height: CGFloat, area: NSRect) -> SpeechPlacement {
        let gap: CGFloat = 4, margin: CGFloat = 7
        let w = min(width, max(1, area.width - 2*margin))
        let h = min(height, max(1, area.height - 2*margin))
        let leftSpace = orb.minX - area.minX - margin
        let rightSpace = area.maxX - orb.maxX - margin
        if max(leftSpace, rightSpace) >= w + gap {
            let onLeft = leftSpace >= w + gap && (rightSpace < w + gap || leftSpace >= rightSpace)
            let raw = NSRect(x: onLeft ? orb.minX-w-gap : orb.maxX+gap, y: orb.midY-h/2, width: w, height: h)
            let rect = clamp(raw, to: area, margin: margin)
            return SpeechPlacement(rect: rect, tail: onLeft ? .right : .left, anchor: rect.maxY-orb.midY)
        }
        let above = area.maxY-orb.maxY >= orb.minY-area.minY
        let raw = NSRect(x: orb.midX-w/2, y: above ? orb.maxY+gap : orb.minY-h-gap, width: w, height: h)
        let rect = clamp(raw,to: area,margin: margin)
        return SpeechPlacement(rect: rect, tail: above ? .bottom : .top, anchor: orb.midX-rect.minX)
    }
    static func card(near orb: NSRect, width: CGFloat, height: CGFloat, area: NSRect) -> NSRect {
        let w = min(width, max(1, area.width-24)), h = min(height, max(1, area.height-24))
        let above = orb.maxY+12
        let y = above+h <= area.maxY-12 ? above : orb.minY-h-12
        return clamp(NSRect(x: orb.maxX-w, y: y, width: w, height: h), to: area, margin: 12)
    }
}
final class BubbleWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private func themed(_ dark: (CGFloat,CGFloat,CGFloat), _ light: (CGFloat,CGFloat,CGFloat)) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
        let isDark = appearance.bestMatch(from: [.darkAqua,.aqua]) == .darkAqua
        let c = isDark ? dark : light
        return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
    })
}
private let ink = themed((0.065,0.092,0.10),(0.96,0.98,0.97))
private let surface = themed((0.105,0.145,0.15),(0.90,0.94,0.93))
private let mint = themed((0.59,0.96,0.77),(0.04,0.45,0.32))
private let muted = themed((0.65,0.73,0.72),(0.28,0.39,0.36))
private let textColor = themed((0.96,0.98,0.97),(0.06,0.14,0.12))
private let accentText = themed((0.065,0.092,0.10),(0.99,1,1))
private let gradientStart = themed((0.13,0.18,0.17),(0.93,0.97,0.94))
private let divider = textColor.opacity(0.12)

struct CompanionOrb: View {
    var speaking = false
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(red:0.20,green:0.36,blue:0.30), Color(red:0.055,green:0.12,blue:0.11)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().strokeBorder(Color(red:0.60,green:0.96,blue:0.78).opacity(speaking ? 0.95 : 0.45),lineWidth:1.2)
            VStack(spacing: 3.5) {
                HStack(spacing: 7) {
                    Capsule().fill(Color(red:0.68,green:0.99,blue:0.83)).frame(width: 4.5,height:7)
                    Capsule().fill(Color(red:0.68,green:0.99,blue:0.83)).frame(width: 4.5,height:7)
                }
                if speaking { Ellipse().fill(Color(red:0.68,green:0.99,blue:0.83)).frame(width: 5,height:4) }
                else {
                    Path { p in p.move(to:CGPoint(x:0,y:0)); p.addQuadCurve(to:CGPoint(x:7,y:0),control:CGPoint(x:3.5,y:4)) }
                        .stroke(Color(red:0.68,green:0.99,blue:0.83),style:StrokeStyle(lineWidth:1.3,lineCap:.round)).frame(width:7,height:3)
                }
            }.offset(y:1)
        }.padding(3).frame(width:48,height:48).accessibilityHidden(true)
    }
}
struct SpeechShape: Shape {
    let tail: SpeechTail
    let anchor: CGFloat
    func path(in rect: CGRect) -> Path {
        let t: CGFloat = 9
        var body = rect.insetBy(dx: 2,dy: 2)
        switch tail {
        case .left: body.origin.x += t; body.size.width -= t
        case .right: body.size.width -= t
        case .top: body.origin.y += t; body.size.height -= t
        case .bottom: body.size.height -= t
        }
        let r = min(17,min(body.width,body.height)/2)
        var p = Path(roundedRect:body,cornerRadius:r)
        var tri = Path()
        if tail == .left || tail == .right {
            let y = min(max(anchor,body.minY+r+7),body.maxY-r-7)
            let x = tail == .left ? body.minX+1 : body.maxX-1
            let tip = tail == .left ? x-t : x+t
            tri.move(to:CGPoint(x:x,y:y-7)); tri.addLine(to:CGPoint(x:tip,y:y))
            tri.addLine(to:CGPoint(x:x,y:y+7)); tri.closeSubpath()
        } else {
            let x = min(max(anchor,body.minX+r+7),body.maxX-r-7)
            let y = tail == .top ? body.minY+1 : body.maxY-1
            let tip = tail == .top ? y-t : y+t
             tri.move(to:CGPoint(x:x-7,y:y)); tri.addLine(to:CGPoint(x:x,y:tip)); tri.addLine(to:CGPoint(x:x+7,y:y)); tri.closeSubpath()
        }
        p.addPath(tri); return p
    }
}
struct SpeechBubble: View {
    let text: String
    let tail: SpeechTail
    let anchor: CGFloat
    let width: CGFloat
    let height: CGFloat
    var open: () -> Void
    var body: some View {
        Button(action: open) {
            Text(text)
                .font(.system(size: 14,weight: .medium))
                .foregroundStyle(textColor)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .frame(maxWidth: .infinity,maxHeight: .infinity,alignment:.leading)
                .padding(.leading,tail == .left ? 23 : 14)
                .padding(.trailing,tail == .right ? 23 : 14)
                .padding(.top,tail == .top ? 15 : 8)
                .padding(.bottom,tail == .bottom ? 15 : 8)
                .background(SpeechShape(tail:tail,anchor:anchor).fill(surface))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
        .frame(width:width,height:height)
        .accessibilityLabel(text)
        .accessibilityHint("点开查看这条提醒")
    }
}

struct CapsuleLabel: View {
    var symbol: String
    var text: String
    var tint: Color = mint
    var body: some View {
        Label(text, systemImage: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(tint.opacity(0.09), in: Capsule())
    }
}
struct DotButtonStyle: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(primary ? accentText : textColor.opacity(0.91))
            .frame(maxWidth: .infinity).frame(height: 40)
            .background(primary ? mint : textColor.opacity(configuration.isPressed ? 0.16 : 0.07), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(primary ? Color.clear : divider, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
struct ReminderCard: View {
    let reminder: Reminder?
    let pending: Int
    let index: Int
    let syncText: String
    let queued: Bool
    var handled = false
    var openResponse: () -> Void = {}
    var copyRequest: () -> Bool = { false }
    @State private var copiedRequest = false
    var demoMode = false
    var edit: (() -> Void)? = nil
    var openInbox: () -> Void
    var close: () -> Void
    var done: () -> Void
    var snooze: (TimeInterval) -> Void
    var request: () -> Void
    var next: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 9) {
                Image(systemName: "sparkle").font(.system(size: 19, weight: .medium)).foregroundStyle(mint)
                    .frame(width: 32, height: 32)
                    .background(mint.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    Text("DotBubble").font(.system(size: 14, weight: .bold)).foregroundStyle(textColor)
                    Text("你的桌面搭档").font(.system(size: 10)).foregroundStyle(muted)
                }
                Spacer()
                if let edit {
                    Button(action: edit) {
                        Image(systemName: "pencil").font(.system(size: 13, weight: .semibold)).foregroundStyle(mint)
                            .padding(9).background(mint.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                    }.buttonStyle(.plain).help("编辑个人待办").accessibilityLabel("编辑个人待办")
                }
                Button(action: openInbox) {
                    HStack(spacing: 5) { Image(systemName: "tray.full"); Text("\(pending)") }
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(muted)
                        .padding(9).background(textColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
                }.buttonStyle(.plain).help("打开全部待办")
                Button(action: close) {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(muted)
                        .frame(width: 24, height: 30)
                }.buttonStyle(.plain).help("关闭气泡")
            }
            Rectangle().fill(divider).frame(height: 1)
            if let r = reminder {
                HStack {
                    CapsuleLabel(symbol: r.category.contains("邮箱") ? "envelope" : "flag", text: r.category)
                    if r.priorityValue == 2 { Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange).accessibilityLabel("高优先级") }
                    Spacer()
                    if let due = r.due {
                        Text(r.dueLabel() ?? "").font(.system(size: 11, weight: .medium)).foregroundStyle(due < Date() ? .orange : muted)
                    }
                }
                if demoMode {
                    reminderText(r)
                    Spacer(minLength: 2)
                } else {
                    ScrollView { reminderText(r).frame(maxWidth: .infinity, alignment: .leading) }
                }
                if queued {
                    VStack(alignment:.leading,spacing:9) {
                        Label("协助请求已记录 · 等待同步",systemImage:"clock.badge.checkmark")
                            .font(.system(size:12,weight:.bold)).foregroundStyle(.orange)
                        Text("本机已排队，等下次同步。着急可复制带编号的请求，发到自己的助手对话。")
                            .font(.system(size:11)).foregroundStyle(textColor).fixedSize(horizontal:false,vertical:true)
                        HStack(spacing:10) {
                            Button { copiedRequest = copyRequest() } label: {
                                Label(copiedRequest ? "已复制，去聊天粘贴" : "复制请求，立即去问",systemImage:copiedRequest ? "checkmark" : "doc.on.doc")
                                    .font(.system(size:11,weight:.semibold)).foregroundStyle(mint)
                            }.buttonStyle(.plain)
                            Spacer(minLength:0)
                            Button("打开聊天",action:openResponse).font(.system(size:11)).buttonStyle(.plain).foregroundStyle(mint)
                        }
                    }.padding(11).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Color.orange.opacity(0.10),in:RoundedRectangle(cornerRadius:12))
                    .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Color.orange.opacity(0.30),lineWidth:1))
                    .accessibilityElement(children:.contain)
                } else if handled {
                    Button(action: openResponse) {
                        CapsuleLabel(symbol: "checkmark.circle.fill", text: "助手已回应 · 打开对话")
                    }.buttonStyle(.plain)
                }
                HStack(spacing: 8) {
                    Button(action: done) { Label("已处理", systemImage: "checkmark") }.buttonStyle(DotButtonStyle(primary: true))
                    if demoMode {
                        Button(action: {}) { Label("稍后", systemImage: "clock") }.buttonStyle(DotButtonStyle())
                    } else {
                        Menu {
                            Button("15 分钟后") { snooze(900) }
                            Button("30 分钟后") { snooze(1800) }
                            Button("1 小时后") { snooze(3600) }
                            Button("明天再提醒") { snooze(86400) }
                        } label: { Label("稍后", systemImage: "clock") }
                        .menuStyle(.borderlessButton).frame(maxWidth: .infinity).frame(height: 40)
                        .background(textColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(divider, lineWidth: 1))
                    }
                    Button(action: request) { Label(queued ? "等待中" : handled ? "再请求" : "协助", systemImage: queued ? "clock" : "sparkles") }.buttonStyle(DotButtonStyle()).disabled(queued)
                }
                HStack {
                    Text(syncText).font(.system(size: 10)).foregroundStyle(muted)
                    Spacer()
                    Button(action: next) {
                        Label("\(index + 1)/\(max(pending, 1))  下一条", systemImage: "chevron.right")
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(mint)
                    }.buttonStyle(.plain).disabled(pending < 2)
                }
            } else {
                Spacer()
                Image(systemName: "checkmark.seal").font(.system(size: 42, weight: .light)).foregroundStyle(mint).frame(maxWidth: .infinity)
                Text("暂时没有待办").font(.system(size: 22, weight: .semibold)).foregroundStyle(textColor).frame(maxWidth: .infinity)
                Text("有重要的事情，我再来提醒你。").font(.system(size: 13)).foregroundStyle(muted).frame(maxWidth: .infinity)
                Spacer()
                Text(syncText).font(.system(size: 11)).foregroundStyle(muted)
            }
        }
        .padding(22)
        .frame(width: 372, height: queued ? 420 : 335)
        .background(
            RoundedRectangle(cornerRadius: 26).fill(
                LinearGradient(colors: [gradientStart, ink], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(mint.opacity(0.22), lineWidth: 1))
    }
    private func reminderText(_ r: Reminder) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(r.title).font(.system(size: 23,weight: .semibold)).foregroundStyle(textColor)
                .fixedSize(horizontal: false,vertical: true).accessibilityAddTraits(.isHeader)
            Text(r.body).font(.system(size: 13)).foregroundStyle(muted).lineSpacing(4)
                .fixedSize(horizontal: false,vertical: true)
        }
    }
}

struct InboxDashboard: View {
    let ready: [Reminder]
    let deferred: [Reminder]
    let completedCount: Int
    var assistance: [String: AssistanceStatus] = [:]
    let syncText: String
    let interval: TimeInterval
    var windowLabel = "08:00–22:00"
    var paused = false
    var openSettings: () -> Void = {}
    var demoMode = false
    @State var query: String = ""
    @State var selectedCategory: String = ""
    var searchChanged: (String, String) -> Void = { _,_ in }
    private var categories: [String] { Array(Set((ready + deferred).map(\.category))).sorted() }
    private var filteredReady: [Reminder] { ready.filter { $0.matches(query, category: selectedCategory) } }
    private var filteredDeferred: [Reminder] { deferred.filter { $0.matches(query, category: selectedCategory) } }
    var create: () -> Void = {}
    var openHistory: () -> Void = {}
    var select: (Reminder) -> Void
    var setInterval: (TimeInterval) -> Void
    var pause: () -> Void
    var close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("你的待办").font(.system(size: 25, weight: .bold)).foregroundStyle(textColor)
                    Text("DotBubble · 只提醒真正重要的事").font(.system(size: 12)).foregroundStyle(muted)
                }
                Spacer()
                Button(action: create) {
                    Label("新建", systemImage: "plus").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(accentText).padding(.horizontal, 12).padding(.vertical, 9)
                        .background(mint, in: RoundedRectangle(cornerRadius: 10))
                }.buttonStyle(.plain).accessibilityLabel("新建个人待办")
                Button(action: openSettings) { Image(systemName: "gearshape").foregroundStyle(muted).padding(7) }.buttonStyle(.plain).accessibilityLabel("提醒设置")
                Button(action: close) { Image(systemName: "xmark").foregroundStyle(muted).padding(8) }.buttonStyle(.plain)
            }
            HStack(spacing: 9) {
                stat("待处理", count: ready.count, icon: "tray.full", tint: mint)
                stat("稍后", count: deferred.count, icon: "clock", tint: .orange)
                Button(action: openHistory) {
                    stat("已处理  ·  查看", count: completedCount, icon: "checkmark.circle", tint: muted)
                }.buttonStyle(.plain).accessibilityLabel("已处理历史")
            }
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").foregroundStyle(muted)
                    if demoMode { Text("搜索待办").foregroundStyle(muted); Spacer() }
                    else { TextField("搜索标题、备注", text: $query).textFieldStyle(.plain).foregroundStyle(textColor).accessibilityLabel("搜索待办") }
                    if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(muted) }.buttonStyle(.plain) }
                }.font(.system(size: 12)).padding(9).background(surface, in: RoundedRectangle(cornerRadius: 9))
                if demoMode { CapsuleLabel(symbol: "line.3.horizontal.decrease", text: "全部分类") }
                else {
                    Picker("分类筛选", selection: $selectedCategory) {
                        Text("全部分类").tag("")
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }.labelsHidden().frame(width: 118)
                }
            }
            if demoMode {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(filteredReady, id: \.id) { r in row(r, deferred: false) }
                }
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 9) {
                        if filteredReady.isEmpty && filteredDeferred.isEmpty {
                            Text(query.isEmpty && selectedCategory.isEmpty ? "没有需要立即处理的事项。" : "没有匹配的待办，可清除搜索或分类筛选。").font(.system(size: 13)).foregroundStyle(muted).padding(.vertical, 16)
                        }
                        ForEach(filteredReady, id: \.id) { r in row(r, deferred: false) }
                        if !filteredDeferred.isEmpty {
                            Text("稍后提醒").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted).padding(.top, 7)
                            ForEach(filteredDeferred, id: \.id) { r in row(r, deferred: true) }
                        }
                    }
                }
            }
            Rectangle().fill(divider).frame(height: 1)
            HStack {
                if demoMode {
                    Label("每 30 分钟", systemImage: "timer").foregroundStyle(textColor).font(.system(size: 13))
                } else {
                    Menu {
                        ForEach(NotificationPreferences.intervals,id:\.self) { minutes in
                            Button("每 \(minutes) 分钟") { setInterval(TimeInterval(minutes*60)) }
                        }
                    } label: {
                        Label("每 \(Int(interval / 60)) 分钟", systemImage: "timer")
                    }.menuStyle(.borderlessButton).frame(maxWidth: 150)
                        .foregroundStyle(textColor)
                }
                Spacer()
                Button(paused ? "恢复提醒" : "暂停一小时", action: pause).buttonStyle(.plain).foregroundStyle(mint).font(.system(size: 12, weight: .medium))
            }
            Text(syncText + "  ·  " + windowLabel).foregroundStyle(muted).font(.system(size: 10))
        }.padding(24)
            .frame(width: 405, height: 580)
            .onChange(of: query) { _ in searchChanged(query, selectedCategory) }
            .onChange(of: selectedCategory) { _ in searchChanged(query, selectedCategory) }
            .background(RoundedRectangle(cornerRadius: 26).fill(ink))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(mint.opacity(0.20), lineWidth: 1))
        }
    func stat(_ label: String, count: Int, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: icon).foregroundStyle(tint).font(.system(size: 14, weight: .medium))
            Text("\(count)").font(.system(size: 24, weight: .semibold, design: .rounded)).foregroundStyle(textColor)
            Text(label).font(.system(size: 11)).foregroundStyle(muted)
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(surface, in: RoundedRectangle(cornerRadius: 14))
    }
    func row(_ r: Reminder, deferred: Bool) -> some View {
        Button(action: { select(r) }) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 4).fill(deferred ? Color.orange.opacity(0.65) : mint)
                    .frame(width: 4, height: 33)
                VStack(alignment: .leading, spacing: 4) {
                    Text(r.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(textColor).lineLimit(2)
                    HStack(spacing: 5) {
                        Text(r.category)
                        if r.source == "local:manual" { Text("· 本地").foregroundStyle(mint) }
                        if r.priorityValue == 2 { Image(systemName: "flag.fill").foregroundStyle(.orange) }
                        if assistance[r.id] == .queued { Image(systemName: "clock.badge.checkmark").foregroundStyle(.orange).accessibilityLabel("等待协助") }
                        if assistance[r.id] == .handled { Image(systemName: "checkmark.bubble.fill").foregroundStyle(mint).accessibilityLabel("助手已回应") }
                        if let label = r.dueLabel() { Text(label).foregroundStyle((r.due ?? .distantFuture) < Date() ? .orange : muted).lineLimit(1) }
                    }.font(.system(size: 11)).foregroundStyle(muted)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .medium)).foregroundStyle(muted)
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(surface, in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(.plain)
    }
}

struct SettingsDashboard: View {
    @State var preferences: NotificationPreferences
    let paused: Bool
    var launchStatus = "未设置"
    var configureLogin: () -> Void = {}
    var openPet: () -> Void = {}
    var save: (NotificationPreferences) -> Void
    var pauseFor: (TimeInterval?) -> Void
    var back: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button(action: back) { Image(systemName: "chevron.left").foregroundStyle(mint).padding(9) }.buttonStyle(.plain).accessibilityLabel("返回待办")
                VStack(alignment: .leading, spacing: 4) {
                    Text("提醒设置").font(.system(size: 24, weight: .bold)).foregroundStyle(textColor)
                    Text("让气泡适应你的节奏").font(.system(size: 11)).foregroundStyle(muted)
                }
                Spacer()
            }
            Toggle("自动弹出提醒", isOn: $preferences.automatic).toggleStyle(.switch).font(.system(size: 14))
            VStack(alignment: .leading, spacing: 9) {
                Text("提醒间隔").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
                Picker("提醒间隔", selection: $preferences.interval) {
                    ForEach(NotificationPreferences.intervals, id: \.self) { Text("每 \($0) 分钟").tag($0) }
                }.labelsHidden().frame(maxWidth:.infinity,alignment:.leading)
                Text("每日允许弹出的时间").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
                HStack {
                    Picker("开始", selection: $preferences.activeStart) { ForEach(0..<24, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) } }
                    Picker("结束", selection: $preferences.activeEnd) { ForEach(0..<24, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) } }
                }
                Text(preferences.windowLabel + " · 相同时间表示全天").font(.system(size: 10)).foregroundStyle(muted)
                Text("一句话气泡停留时间").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
                Picker("停留时间", selection: $preferences.popupSeconds) {
                    ForEach(NotificationPreferences.durations, id: \.self) { Text("\($0) 秒").tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
            }.padding(14).background(surface, in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment:.leading,spacing:9) {
                Toggle("偶尔自言自语",isOn:$preferences.chatter).toggleStyle(.switch).font(.system(size:12))
                Toggle("闲时眨眼、动一动",isOn:$preferences.idleMotion).toggleStyle(.switch).font(.system(size:12))
                Text("闲聊与真实任务分开，不会创建或改变待办。").font(.system(size:10)).foregroundStyle(muted)
            }
            Button { openPet() } label: {
                HStack { Image(systemName:"pawprint.fill").foregroundStyle(mint); Text("自定义桌宠形象").foregroundStyle(textColor); Spacer(); Image(systemName:"chevron.right").foregroundStyle(muted) }.font(.system(size:12,weight:.semibold)).padding(8)
            }.buttonStyle(.plain).background(surface,in:RoundedRectangle(cornerRadius:9))
            HStack {
                Text("界面外观").font(.system(size: 12, weight: .semibold)).foregroundStyle(muted)
                Spacer()
                Picker("界面外观", selection: $preferences.appearance) {
                    Text("深色").tag("dark"); Text("浅色").tag("light"); Text("跟随系统").tag("system")
                }.pickerStyle(.segmented).labelsHidden().frame(width: 200)
            }
            HStack {
                Text(paused ? "当前已暂停提醒" : "临时暂停").font(.system(size: 12)).foregroundStyle(muted)
                Spacer()
                Menu(paused ? "恢复或调整" : "暂停一段时间") {
                    Button("暂停 1 小时") { pauseFor(3600) }
                    Button("暂停 4 小时") { pauseFor(14400) }
                    Button("恢复提醒") { pauseFor(nil) }
                }.frame(width: 142)
            }
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("登录时自动启动").font(.system(size: 12,weight: .semibold)).foregroundStyle(textColor)
                    Text(launchStatus).font(.system(size: 10)).foregroundStyle(muted)
                }
                Spacer()
                Button("管理") { configureLogin() }.buttonStyle(.plain).foregroundStyle(mint)
            }.padding(9).background(surface, in: RoundedRectangle(cornerRadius: 9))
            Spacer(minLength: 0)
            Button("保存设置") { save(preferences) }.buttonStyle(DotButtonStyle(primary: true))
        }.padding(24).frame(width: 405,height: 655)
        .background(RoundedRectangle(cornerRadius: 26).fill(ink))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(mint.opacity(0.20), lineWidth: 1))
    }
}

struct PetAppearanceDashboard: View {
    var skin: PetSkin
    var preview: PetImage?
    var choose: () -> Void
    var toggle: (Bool) -> Void
    var remove: () -> Void
    var resize: (Int) -> Void
    var back: () -> Void
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack(spacing:8) {
                Button(action:back) { Image(systemName:"chevron.left").foregroundStyle(mint).padding(9) }.buttonStyle(.plain).accessibilityLabel("返回提醒设置")
                VStack(alignment:.leading,spacing:4) {
                    Text("我的桌宠").font(.system(size:24,weight:.bold)).foregroundStyle(textColor)
                    Text("把喜欢的角色带到桌面").font(.system(size:12)).foregroundStyle(muted)
                }
                Spacer()
            }
            VStack(spacing:10) {
                ZStack {
                    RoundedRectangle(cornerRadius:18).fill(surface)
                    if skin.enabled, let preview {
                        Image(nsImage:preview.still).resizable().scaledToFit().frame(width:CGFloat(skin.size),height:CGFloat(skin.size))
                    } else { CompanionOrb().scaleEffect(1.45).frame(width:76,height:76) }
                }.frame(height:128)
                Text(skin.enabled && preview != nil ? "自定义形象 · "+(preview?.format ?? "") : "默认小机器人")
                    .font(.system(size:12,weight:.semibold)).foregroundStyle(textColor)
            }.frame(maxWidth:.infinity)
            Button("导入图片 / GIF",action:choose).buttonStyle(DotButtonStyle(primary:true))
            HStack(spacing:8) {
                Button("默认机器人") { toggle(false) }.buttonStyle(DotButtonStyle(primary:!skin.enabled)).disabled(!skin.enabled)
                Button("已导入形象") { toggle(true) }.buttonStyle(DotButtonStyle(primary:skin.enabled)).disabled(preview == nil || skin.enabled).opacity(preview == nil ? 0.45 : 1)
            }
            VStack(alignment:.leading,spacing:8) {
                Text("自定义形象大小").font(.system(size:12,weight:.semibold)).foregroundStyle(muted)
                HStack(spacing:6) {
                    ForEach(PetSkin.sizes,id:\.self) { size in
                        Button { resize(size) } label: {
                            Text("\(size) 点")
                                .font(.system(size:12,weight:skin.size == size ? .bold : .medium))
                                .foregroundStyle(skin.size == size ? accentText : textColor)
                                .frame(maxWidth:.infinity).padding(.vertical,9)
                                .background(skin.size == size ? mint : surface,in:RoundedRectangle(cornerRadius:8))
                        }.buttonStyle(.plain)
                         .accessibilityLabel("形象大小 \(size) 点")
                         .accessibilityAddTraits(skin.size == size ? .isSelected : [])
                    }
                }
                Text("建议透明背景 PNG 或 GIF；PNG/JPG/GIF ≤ 10 MB。动画遵循闲时动作与系统减少动态效果设置。")
                    .font(.system(size:11)).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
            HStack {
                Text("图片仅保存在本机，不会上传。").font(.system(size:10)).foregroundStyle(muted)
                Spacer()
                if preview != nil { Button("移除已导入图片",action:remove).buttonStyle(.plain).font(.system(size:10)).foregroundStyle(mint) }
            }
        }.padding(24).frame(width:405,height:525)
        .background(RoundedRectangle(cornerRadius:26).fill(ink))
        .overlay(RoundedRectangle(cornerRadius:26).strokeBorder(mint.opacity(0.20),lineWidth:1))
    }
}
struct WelcomeDashboard: View {
    var openInbox: () -> Void
    var openSettings: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Image(systemName: "sparkle").font(.system(size: 29, weight: .medium)).foregroundStyle(mint).padding(14).background(mint.opacity(0.10), in: RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading,spacing: 4) {
                    Text("欢迎使用 DotBubble").font(.system(size: 21,weight: .bold)).foregroundStyle(textColor)
                    Text("一个在桌面陪伴你的待办助手").font(.system(size: 11)).foregroundStyle(muted)
                }
                Spacer()
            }
            intro("circle.dotted","点开气泡","点击看待办；拖动到舒服的位置。")
            intro("plus.circle","添加自己的事项","设置优先级、提醒时间和计划日期。")
            intro("sparkles","需要帮忙时请求协助","只有连接的助手处理队列后，才会收到回应。")
            intro("lock.shield","本地优先","提醒存储在本机，应用不直接发送邮件或调用付费 AI。")
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Button("调整设置", action: openSettings).buttonStyle(DotButtonStyle())
                Button("开始使用", action: openInbox).buttonStyle(DotButtonStyle(primary: true))
            }
        }.padding(24).frame(width: 405,height: 455)
        .background(RoundedRectangle(cornerRadius: 26).fill(ink))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(mint.opacity(0.20), lineWidth: 1))
    }
    private func intro(_ icon: String,_ title: String,_ body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(mint).font(.system(size: 19)).frame(width: 28)
            VStack(alignment: .leading,spacing: 4) {
                Text(title).font(.system(size: 13,weight: .semibold)).foregroundStyle(textColor)
                Text(body).font(.system(size: 12)).foregroundStyle(muted).fixedSize(horizontal: false,vertical: true)
            }; Spacer()
        }
    }
}

struct HistoryDashboard: View {
    let entries: [HistoryEntry]
    let available: Set<String>
    var back: () -> Void
    var restore: (String) -> Void
    @State private var query = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button(action: back) { Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold)).foregroundStyle(mint).padding(10) }.buttonStyle(.plain).accessibilityLabel("返回待办")
                VStack(alignment: .leading, spacing: 4) {
                    Text("已处理历史").font(.system(size: 24, weight: .bold)).foregroundStyle(textColor)
                    Text("恢复误标的事项 · 保留处理记录").font(.system(size: 11)).foregroundStyle(muted)
                }
                Spacer()
                Text("\(entries.count)").font(.system(size: 20, weight: .bold)).foregroundStyle(mint)
            }
            TextField("搜索历史", text: $query).textFieldStyle(.plain).padding(11).background(surface, in: RoundedRectangle(cornerRadius: 10)).foregroundStyle(textColor)
            ScrollView {
                VStack(spacing: 9) {
                    if entries.filter({ $0.reminder.matches(query, category: "") }).isEmpty {
                        Text("暂无匹配的已处理事项。").foregroundStyle(muted).padding(18)
                    }
                    ForEach(entries.filter { $0.reminder.matches(query, category: "") }) { entry in
                        HStack(alignment: .center, spacing: 10) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(mint.opacity(0.7))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(entry.reminder.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(textColor).lineLimit(2)
                                Text(entry.completedAt?.formatted(.dateTime.month().day().hour().minute()) ?? "旧版记录 · 时间未知").font(.system(size: 10)).foregroundStyle(muted)
                            }
                            Spacer()
                            if available.contains(entry.id) {
                                Button { restore(entry.id) } label: { Label("恢复", systemImage: "arrow.uturn.backward").font(.system(size: 11, weight: .semibold)).foregroundStyle(mint) }.buttonStyle(.plain)
                                    .accessibilityLabel("恢复 " + entry.reminder.title)
                            } else { Text("来源已移除").font(.system(size: 10)).foregroundStyle(muted) }
                        }.padding(12).background(surface, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
            Text("已处理只代表本地标记，并非外部提交完成。").font(.system(size: 11)).foregroundStyle(muted)
        }.padding(24).frame(width: 405, height: 493)
          .background(RoundedRectangle(cornerRadius: 26).fill(ink))
          .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(mint.opacity(0.20), lineWidth: 1))
      }
}

struct ManualEditor: View {
    let existing: Reminder?
    var onSave: (String, String, String, Date?, Int?, Date?) throws -> Void
    var onDelete: () throws -> Void
    var onCancel: () -> Void
    @State private var title: String
    @State private var notes: String
    @State private var category: String
    @State private var hasDue: Bool
    @State private var due: Date
    @State private var priority: Int
    @State private var hasStart: Bool
    @State private var start: Date
    @State private var errorText: String? = nil
    @State private var deleting = false
    @FocusState private var titleFocused: Bool
    private let categories = ["个人", "学习", "工作", "生活", "日程", "其他"]
    init(existing: Reminder?, onSave: @escaping (String, String, String, Date?, Int?, Date?) throws -> Void,
         onDelete: @escaping () throws -> Void, onCancel: @escaping () -> Void) {
        self.existing = existing; self.onSave = onSave; self.onDelete = onDelete; self.onCancel = onCancel
        _title = State(initialValue: existing?.title ?? "")
        _notes = State(initialValue: existing?.body ?? "")
        _category = State(initialValue: existing?.category ?? "个人")
        _hasDue = State(initialValue: existing?.due != nil)
        _due = State(initialValue: existing?.due ?? Date().addingTimeInterval(3600))
        _priority = State(initialValue: existing?.priorityValue ?? 1)
        _hasStart = State(initialValue: existing?.startsAt != nil)
        _start = State(initialValue: existing?.startsAt ?? Date().addingTimeInterval(900))
    }
    private var valid: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && title.count <= 120 && notes.count <= 1000 }
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(existing == nil ? "新建待办" : "编辑待办").font(.system(size: 24, weight: .bold)).foregroundStyle(textColor)
                    Text("个人事项默认保存在这台 Mac").font(.system(size: 11)).foregroundStyle(muted)
                }
                Spacer()
                Button(action: onCancel) { Image(systemName: "xmark").foregroundStyle(muted).padding(8) }.buttonStyle(.plain)
            }
            Rectangle().fill(divider).frame(height: 1)
            Text("事项名称").font(.system(size: 12, weight: .semibold)).foregroundStyle(muted)
            TextField("例如：复习英语课的笔记", text: $title)
                .textFieldStyle(.plain).font(.system(size: 15)).foregroundStyle(textColor)
                .padding(11).background(surface, in: RoundedRectangle(cornerRadius: 10)).focused($titleFocused)
                .accessibilityLabel("事项名称")
            HStack {
                Text("备注").font(.system(size: 12, weight: .semibold)).foregroundStyle(muted)
                Spacer()
                Text("\(notes.count)/1000").font(.system(size: 10)).foregroundStyle(muted)
            }
            TextEditor(text: $notes).font(.system(size: 13)).foregroundStyle(textColor)
                .scrollContentBackground(.hidden).padding(6).frame(height: 75)
                .background(surface, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel("备注")
            HStack {
                Text("分类").font(.system(size: 12, weight: .semibold)).foregroundStyle(muted)
                Spacer()
                Picker("分类", selection: $category) {
                    ForEach(Array(Set(categories + [category])).sorted(), id: \.self) { c in Text(c).tag(c) }
                }.labelsHidden().frame(width: 132)
            }
            HStack {
                Text("优先级").font(.system(size: 12, weight: .semibold)).foregroundStyle(muted)
                Spacer()
                Picker("优先级", selection: $priority) {
                    Text("低").tag(0); Text("普通").tag(1); Text("高").tag(2)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 190)
            }
            HStack {
                Toggle("设置计划截止", isOn: $hasDue).toggleStyle(.switch).font(.system(size: 12))
                Spacer()
            }
            if hasDue {
                DatePicker("日期和时间", selection: $due, displayedComponents: [.date, .hourAndMinute]).labelsHidden()
                    .font(.system(size: 12))
            } else {
                Text("没有日期限制 · 仍会进入待办清单").font(.system(size: 11)).foregroundStyle(muted)
            }
            HStack {
                Toggle("延迟到指定时间开始提醒", isOn: $hasStart).toggleStyle(.switch).font(.system(size: 12))
                Spacer()
            }
            if hasStart { DatePicker("开始提醒时间", selection: $start, displayedComponents: [.date, .hourAndMinute]).labelsHidden().font(.system(size: 12)) }
            if let errorText { Text(errorText).font(.system(size: 11)).foregroundStyle(.orange).lineLimit(2) }
            Spacer(minLength: 0)
            if deleting {
                HStack(spacing: 8) {
                    Button("保留") { deleting = false }.buttonStyle(DotButtonStyle())
                    Button("确认删除") {
                        do { try onDelete() } catch { errorText = error.localizedDescription; deleting = false }
                    }.buttonStyle(DotButtonStyle(primary: true))
                }
            } else {
                HStack(spacing: 8) {
                    if existing != nil {
                        Button { deleting = true } label: { Image(systemName: "trash").frame(width: 35, height: 40).foregroundStyle(.orange) }
                            .buttonStyle(.plain).accessibilityLabel("删除此待办")
                    }
                    Button("取消", action: onCancel).buttonStyle(DotButtonStyle())
                    Button("保存待办") {
                        do { try onSave(title, notes, category, hasDue ? due : nil, priority, hasStart ? start : nil) } catch { errorText = error.localizedDescription }
                    }.buttonStyle(DotButtonStyle(primary: true)).disabled(!valid).opacity(valid ? 1 : 0.4)
                }
            }
        }.padding(24).frame(width: 405, height: 575)
            .background(RoundedRectangle(cornerRadius: 26).fill(ink))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(mint.opacity(0.22), lineWidth: 1))
                .onAppear { titleFocused = true }
    }
}

enum OrbDrag {
    static func moved(from: NSPoint, to: NSPoint) -> Bool {
        abs(to.x-from.x)+abs(to.y-from.y) > 4
    }
    static func origin(initial: NSPoint, mouseStart: NSPoint, current: NSPoint) -> NSPoint {
        NSPoint(x: initial.x + current.x - mouseStart.x, y: initial.y + current.y - mouseStart.y)
    }
}
// This image view is purely decorative: the parent keeps all mouse and drag events.
final class PetImageView: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
final class BubbleView: NSView {
    var onClick: (() -> Void)?
    var onDragEnd: (() -> Void)?
    private var startMouse: NSPoint?
    private var startOrigin: NSPoint?
    private var didDrag = false
    var count = 0 { didSet { setAccessibilityLabel("DotBubble，\(count) 项待办") } }
    var speaking = false { didSet { needsDisplay = true } }
    var pose: OrbPose = .normal { didSet { needsDisplay = true; layoutPet() } }
    private var pet: PetImage?
    private let petView = PetImageView(frame:.zero)
    private var motionAllowed = true
    private var petAnimated = false
    func configurePet(_ skin: PetImage?, motion: Bool) {
        pet = skin; motionAllowed = motion
        petView.animates = false; petAnimated = false
        petView.image = skin?.still; petView.isHidden = skin == nil
        updatePetPlayback()
        layoutPet(); needsDisplay = true
    }
    func setPetMotion(_ allowed: Bool) {
        motionAllowed = allowed; updatePetPlayback()
    }
    private func updatePetPlayback() {
        let animate = pet?.animated == true && motionAllowed && !isInteracting && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard animate != petAnimated else { return }
        petAnimated = animate
        petView.animates = false
        petView.image = animate ? pet?.image : pet?.still
        petView.animates = animate
    }
    private func layoutPet() {
        let offset: CGFloat = pose == .bob && !speaking ? 1.8 : 0
        petView.frame = bounds.insetBy(dx:2,dy:2).offsetBy(dx:0,dy:offset)
    }
    override func layout() { super.layout(); layoutPet() }
    var isInteracting: Bool { startMouse != nil }
    override init(frame: NSRect) {
        super.init(frame: frame)
        petView.imageScaling = .scaleProportionallyUpOrDown
        petView.imageFrameStyle = .none; petView.isHidden = true
        petView.setAccessibilityElement(false)
        addSubview(petView)
        setAccessibilityElement(true); setAccessibilityRole(.button)
        setAccessibilityLabel("DotBubble，0 项待办")
        setAccessibilityHelp("点击打开待办；按住拖动改变位置")
    }
    required init?(coder: NSCoder) { super.init(coder: coder) }
    override func accessibilityPerformPress() -> Bool { onClick?(); return true }
    // Own all mouse events directly. SwiftUI subviews and the inactive-window first click
    // previously could intercept an attempted drag.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func resetCursorRects() { addCursorRect(bounds,cursor:.openHand) }
    override func draw(_ dirtyRect: NSRect) {
        guard pet == nil else { return }
        let b = bounds.insetBy(dx:3,dy:3).offsetBy(dx:0,dy:pose == .bob && !speaking ? 1.8 : 0)
        let circle = NSBezierPath(ovalIn:b)
        let top = NSColor(srgbRed:0.20,green:0.36,blue:0.30,alpha:1)
        let bottom = NSColor(srgbRed:0.055,green:0.12,blue:0.11,alpha:1)
        NSGradient(starting:top,ending:bottom)?.draw(in:circle,angle:-50)
        let green = NSColor(srgbRed:0.60,green:0.96,blue:0.78,alpha:speaking ? 0.95 : 0.45)
        green.setStroke(); circle.lineWidth=1.2; circle.stroke()
        NSColor(srgbRed:0.68,green:0.99,blue:0.83,alpha:1).setFill()
        let glance: CGFloat = pose == .glanceLeft ? -2.7 : pose == .glanceRight ? 2.7 : 0
        for offset in [-5.75,5.75] {
            let blink = pose == .blink && !speaking
            let eye = NSRect(x:b.midX+offset-2.25+glance,y:b.midY+(blink ? 3 : 0),width:4.5,height:blink ? 1.6 : 7)
            NSBezierPath(roundedRect:eye,xRadius:2.25,yRadius:blink ? 0.8 : 2.25).fill()
        }
        let mouthY=b.midY-5
        if speaking {
            NSBezierPath(ovalIn:NSRect(x:b.midX-2.5,y:mouthY-2,width:5,height:4)).fill()
        } else {
            let smile=NSBezierPath(); smile.move(to:NSPoint(x:b.midX-3.5,y:mouthY))
            smile.curve(to:NSPoint(x:b.midX+3.5,y:mouthY),controlPoint1:NSPoint(x:b.midX-1.6,y:mouthY-3),controlPoint2:NSPoint(x:b.midX+1.6,y:mouthY-3))
            NSColor(srgbRed:0.68,green:0.99,blue:0.83,alpha:1).setStroke(); smile.lineWidth=1.3; smile.lineCapStyle = .round; smile.stroke()
        }
    }
    override func mouseDown(with event: NSEvent) {
        pose = .normal
        startMouse = NSEvent.mouseLocation; startOrigin = window?.frame.origin; didDrag = false
        updatePetPlayback()
        NSCursor.closedHand.set()
    }
    private func moveIfDragged() {
        guard let startMouse, let startOrigin, let window else { return }
        let current = NSEvent.mouseLocation
        if OrbDrag.moved(from:startMouse,to:current) { didDrag = true }
        if didDrag { window.setFrameOrigin(OrbDrag.origin(initial:startOrigin,mouseStart:startMouse,current:current)) }
    }
    override func mouseDragged(with event: NSEvent) { moveIfDragged() }
    override func mouseUp(with event: NSEvent) {
        guard startMouse != nil else { return }
        moveIfDragged()
        let dragged = didDrag
        startMouse = nil; startOrigin = nil; didDrag = false
        updatePetPlayback()
        NSCursor.openHand.set()
        if dragged { onDragEnd?() } else { onClick?() }
    }
}

final class DotApp: NSObject, NSApplicationDelegate {
    let inbox = Inbox()
    var orb: BubbleWindow!
    var badge: BubbleView!
    var card: BubbleWindow?
    var item: NSStatusItem!
    var active: Reminder?
    var pausedUntil: Date {
        get { UserDefaults.standard.object(forKey: "pausedUntil") as? Date ?? .distantPast }
        set { UserDefaults.standard.set(newValue, forKey: "pausedUntil") }
    }
    var preferences = NotificationPreferences.load()
    var petSkin = PetSkin.load()
    var petImage: PetImage?
    var timer: Timer?
    var idleTimer: Timer?
    var lastSpeechAt = Date.distantPast
    var nextChatter = Date().addingTimeInterval(35)
    var chatterBag = [String]()
    var lastChatter = ""
    var nextPop: Date {
        get { UserDefaults.standard.object(forKey: "nextPop") as? Date ?? .distantPast }
        set { UserDefaults.standard.set(newValue, forKey: "nextPop") }
    }
    var panelSize = NSSize(width: 405, height: 580)
    var interval: TimeInterval {
        get { TimeInterval(preferences.interval * 60) }
        set { preferences.interval = Int(newValue / 60); preferences.save(); nextPop = Date().addingTimeInterval(newValue) }
    }
    func applyAppearance() {
        switch preferences.appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "system": NSApp.appearance = nil
        default: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
    var dashboardQuery = ""
    var dashboardCategory = ""
    var lastReadyIDs: [String] = []
    var lastHelp: [String: AssistanceStatus] = [:]
    var lastSyncLabel = ""
    var detailWasAutomatic = false
    var mode: String = "closed"
    var presentation = UUID()
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("--lively-start") {
            preferences.interval = 3; preferences.automatic = true
            preferences.chatter = true; preferences.idleMotion = true; preferences.save()
            nextPop = Date().addingTimeInterval(20)
            nextChatter = Date().addingTimeInterval(40)
        }
        applyAppearance()
        let area = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let x = UserDefaults.standard.object(forKey: "orbX") as? Double ?? area.maxX-62
        let y = UserDefaults.standard.object(forKey: "orbY") as? Double ?? area.minY+94
        petImage = petSkin.data.flatMap { try? PetImage($0) }
        let desired = NSRect(x: x, y: y, width: petSkin.displaySize, height: petSkin.displaySize)
        let chosen = PanelPlacement.closest(NSPoint(x: desired.midX, y: desired.midY), areas: NSScreen.screens.map(\.visibleFrame))
        orb = makePanel(rect: PanelPlacement.clamp(desired, to: chosen))
        orb.becomesKeyOnlyIfNeeded = true
        badge = BubbleView(frame: NSRect(x:0,y:0,width:orb.frame.width,height:orb.frame.height))
        badge.autoresizingMask = [.width,.height]
        badge.configurePet(petSkin.enabled ? petImage : nil,motion:preferences.idleMotion)
        badge.onClick = { [weak self] in self?.toggle() }
        badge.onDragEnd = { [weak self] in self?.savePosition() }
        orb.contentView = badge
        orb.orderFrontRegardless()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "sparkle", accessibilityDescription: "DotBubble")
        let menu = NSMenu()
        menu.addItem(withTitle: "打开全部待办", action: #selector(userDashboard), keyEquivalent: "o")
        menu.addItem(withTitle: "新建个人待办", action: #selector(createManual), keyEquivalent: "n")
        menu.addItem(withTitle: "提醒设置", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(withTitle: "自定义桌宠形象", action: #selector(openPetAppearance), keyEquivalent: "")
        menu.addItem(withTitle: "暂停气泡 1 小时", action: #selector(pause), keyEquivalent: "")
        menu.addItem(withTitle: "恢复提醒", action: #selector(resume), keyEquivalent: "")
        menu.addItem(withTitle: "预览一句话提醒", action: #selector(previewSpeech), keyEquivalent: "")
        menu.addItem(withTitle: "使用指南", action: #selector(openWelcome), keyEquivalent: "")
        menu.addItem(withTitle: "打开 ChatGPT", action: #selector(openChat), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 DotBubble", action: #selector(quit), keyEquivalent: "q")
        for menuItem in menu.items { menuItem.target = self }
        item.menu = menu
        if CommandLine.arguments.contains("--pet-settings") { openPetAppearance() }
        else if CommandLine.arguments.contains("--dashboard") { openDashboard() }
        else if CommandLine.arguments.contains("--preview-speech") { previewSpeech() }
        // The dashboard and onboarding are always opt-in; a normal launch leaves only the orb.
        refresh()
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wakeFromSleep), name: NSWorkspace.didWakeNotification, object: nil)
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer!, forMode: .common)
        scheduleIdlePose(after:4)
    }
    func scheduleIdlePose(after seconds: TimeInterval = Double.random(in: 8...22)) {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval:seconds,repeats:false) { [weak self] _ in
            guard let self else { return }
            if self.preferences.idleMotion && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion &&
                self.mode == "closed" && !self.badge.isInteracting {
                let pose: OrbPose = self.petSkin.enabled ? .bob : ([.blink,.blink,.glanceLeft,.glanceRight,.bob].randomElement() ?? .blink)
                self.badge.pose = pose
                DispatchQueue.main.asyncAfter(deadline:.now()+(pose == .blink ? 0.20 : 0.75)) { [weak self] in self?.badge.pose = .normal }
            }
            self.scheduleIdlePose()
        }
        if let idleTimer { RunLoop.main.add(idleTimer,forMode:.common) }
    }
    func nextChatterLine() -> String {
        if chatterBag.isEmpty {
            chatterBag = CompanionPolicy.lines.shuffled()
            if chatterBag.last == lastChatter && chatterBag.count > 1 { chatterBag.swapAt(0,chatterBag.count-1) }
        }
        let line = chatterBag.popLast() ?? "我在这儿。"
        lastChatter = line; return line
    }
    func savePosition() {
        guard orb != nil else { return }
        let area = PanelPlacement.closest(NSPoint(x: orb.frame.midX, y: orb.frame.midY), areas: NSScreen.screens.map(\.visibleFrame))
        orb.setFrame(PanelPlacement.clamp(orb.frame, to: area), display: true)
        UserDefaults.standard.set(orb.frame.minX, forKey: "orbX")
        UserDefaults.standard.set(orb.frame.minY, forKey: "orbY")
        if mode == "speech" { dismiss() }
        else { card?.setFrame(position(width: panelSize.width, height: panelSize.height), display: true) }
    }
    @objc func screenChanged() { savePosition() }
    @objc func wakeFromSleep() {
        // Resume calmly; never replay a backlog of missed notifications.
        nextPop = max(nextPop, Date().addingTimeInterval(30))
        nextChatter = Date().addingTimeInterval(Double.random(in: CompanionPolicy.chatterRange))
        savePosition()
        refresh()
    }
    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate(); idleTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
    func makePanel(rect: NSRect) -> BubbleWindow {
        let w = BubbleWindow(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.isFloatingPanel = true; w.level = .floating
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        w.hidesOnDeactivate = false; w.isOpaque = false; w.isReleasedWhenClosed = false
        w.isExcludedFromWindowsMenu = true; w.backgroundColor = .clear; w.hasShadow = true
        return w
    }
    func refresh() {
        badge.setPetMotion(preferences.idleMotion)
        let previous = inbox.reminders
        inbox.reload(); let ready = inbox.pending(); badge.count = ready.count
        let help = inbox.helpSnapshot()
        let helpChanged = lastHelp != help
        lastHelp = help
        let changed = lastReadyIDs != ready.map(\.id)
        lastReadyIDs = ready.map(\.id)
        let sync = inbox.syncLabel()
        let syncChanged = sync != lastSyncLabel; lastSyncLabel = sync
        if previous != inbox.reminders || changed || helpChanged || syncChanged {
            if mode == "dashboard" { openDashboard() }
            else if let r = active, !inbox.reminders.contains(where: { $0.id == r.id }) { dismiss() }
            else if !detailWasAutomatic, let r = active, let actual = inbox.reminders.first(where: { $0.id == r.id }), helpChanged || actual != r || syncChanged {
                show(actual, automatic: false, recordShown: false)
            }
        }
        let now = Date(), hour = Calendar.current.component(.hour,from:now)
        guard preferences.automatic, now >= pausedUntil,
            NotificationPreferences.allowed(hour:hour,start:preferences.activeStart,end:preferences.activeEnd),
            card == nil, !badge.isInteracting, CompanionPolicy.maySpeak(now:now,last:lastSpeechAt) else { return }
        if now >= nextPop,
           let r = inbox.nextCompanion(now:now,minimumRepeat:CompanionPolicy.repeatGap(for:preferences.interval)) {
            show(r,automatic:true); nextPop = now.addingTimeInterval(interval)
            nextChatter = now.addingTimeInterval(Double.random(in:CompanionPolicy.chatterRange))
        } else if preferences.chatter && now >= nextChatter {
            let line = nextChatterLine()
            let sample = Reminder(id:"companion-chatter",title:line,body:"",category:"陪伴")
            showSpeech(sample,recordShown:false,preview:true)
            nextChatter = now.addingTimeInterval(Double.random(in:CompanionPolicy.chatterRange))
        }
    }
    func syncText() -> String {
        return inbox.syncLabel()
    }
    func toggle() {
        inbox.reload()
        if mode == "speech" { userDashboard() }
        else if card != nil { dismiss() }
        else { userDashboard() }
    }
    @objc func userDashboard() {
        openDashboard()
        NSApp.activate(ignoringOtherApps: true); card?.makeKeyAndOrderFront(nil)
    }
    func position(width: CGFloat, height: CGFloat) -> NSRect {
        let area = PanelPlacement.closest(NSPoint(x: orb.frame.midX, y: orb.frame.midY), areas: NSScreen.screens.map(\.visibleFrame))
        return PanelPlacement.card(near: orb.frame, width: width, height: height, area: area)
    }
    func render<V: View>(_ view: V, width: CGFloat, height: CGFloat, automatic: Bool, placedAt: NSRect? = nil) {
        let fresh = card == nil
        panelSize = NSSize(width: width, height: height)
        let rect = placedAt ?? position(width: width,height: height)
        badge.speaking = mode == "speech"
        let w = card ?? makePanel(rect: rect)
        let epoch = UUID()
        presentation = epoch
        // Scroll oversized content on a small display without clipping action buttons.
        let root = GeometryReader { geometry in
            if geometry.size.width + 0.5 < width || geometry.size.height + 0.5 < height {
                ScrollView([.vertical, .horizontal], showsIndicators: true) { view }
            } else { view }
        }.onExitCommand { [weak self] in self?.dismiss() }
        let host = NSHostingView(rootView: root)
        host.frame = NSRect(x: 0,y: 0,width: rect.width,height: rect.height)
        host.autoresizingMask = [.width, .height]
        w.setFrame(rect, display: false)
        w.contentView = host
        card = w
        if fresh {
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                w.alphaValue = 1; w.orderFrontRegardless()
            } else {
                w.alphaValue = 0; w.orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { ctx in ctx.duration = 0.18; w.animator().alphaValue = 1 }
            }
        } else {
            w.alphaValue = 1; w.orderFrontRegardless()
        }
        if automatic {
            DispatchQueue.main.asyncAfter(deadline: .now()+Double(preferences.popupSeconds)) { [weak self] in
                if self?.presentation == epoch { self?.dismiss() }
            }
        }
    }
    @objc func previewSpeech() {
        let sample = Reminder(id: "preview-only", title: "嘿，今天还有什么需要我帮忙吗？", body: "这是简短提醒的预览。", category: "预览")
        showSpeech(sample, recordShown: false, preview: true)
    }
    func showSpeech(_ r: Reminder, recordShown: Bool, preview: Bool = false) {
        active = preview ? nil : r
        mode = "speech"; detailWasAutomatic = true
        lastSpeechAt = Date(); badge.pose = .normal
        let area = PanelPlacement.closest(NSPoint(x: orb.frame.midX,y: orb.frame.midY),areas:NSScreen.screens.map(\.visibleFrame))
        let placement = PanelPlacement.speech(near:orb.frame,width:254,height:76,area:area)
        let view = SpeechBubble(text:r.speechText,tail:placement.tail,anchor:placement.anchor,width:placement.rect.width,height:placement.rect.height,
            open:{ [weak self] in
                guard let self else { return }
                if preview { self.userDashboard() }
                else { self.show(r,automatic:false,recordShown:false) }
            })
        render(view,width:placement.rect.width,height:placement.rect.height,automatic:true,placedAt:placement.rect)
        if recordShown { inbox.shown(r.id) }
    }
    func show(_ r: Reminder?, automatic: Bool, recordShown: Bool = true) {
        if automatic, let r { showSpeech(r,recordShown:recordShown); return }
        active = r; mode = "detail"; detailWasAutomatic = false
        let list = inbox.pending()
        let index = list.firstIndex(where: { $0.id == r?.id }) ?? 0
        let queued = inbox.pendingHelpIDs().contains(r?.id ?? "")
        let view = ReminderCard(reminder: r, pending: list.count, index: index, syncText: syncText(), queued: queued,
            handled: inbox.helpStatus(for: r?.id ?? "") == .handled,
            openResponse: { [weak self] in self?.openChat() },
            copyRequest: { [weak self] in guard let self, let r else { return false }; return self.copyAssistancePrompt(r) },
            edit: r.flatMap { entry in inbox.isManual(entry) ? { [weak self] in self?.openEditor(entry) } : nil },
            openInbox: { [weak self] in self?.userDashboard() }, close: { [weak self] in self?.dismiss() },
            done: { [weak self] in self?.complete() }, snooze: { [weak self] seconds in self?.snooze(seconds) },
            request: { [weak self] in self?.requestHelp() }, next: { [weak self] in self?.nextReminder() })
        render(view, width: 372, height: queued ? 420 : 335, automatic: automatic)
        if recordShown, let r { inbox.shown(r.id) }
    }
    @objc func openDashboard() {
        inbox.reload(); active = nil; mode = "dashboard"
        let ready = inbox.pending()
        let deferred = inbox.deferred()
        if !(ready + deferred).contains(where: { $0.category == dashboardCategory }) { dashboardCategory = "" }
        let count = inbox.history().count
        lastReadyIDs = ready.map(\.id); lastHelp = inbox.helpSnapshot(); lastSyncLabel = inbox.syncLabel()
        let view = InboxDashboard(ready: ready, deferred: deferred, completedCount: count, assistance: lastHelp, syncText: syncText(), interval: interval,
            windowLabel: preferences.windowLabel, paused: pausedUntil > Date(),
            openSettings: { [weak self] in self?.openSettings() },
            query: dashboardQuery, selectedCategory: dashboardCategory,
            searchChanged: { [weak self] query, cat in self?.dashboardQuery = query; self?.dashboardCategory = cat },
            create: { [weak self] in self?.openEditor(nil) },
            openHistory: { [weak self] in self?.openHistory() },
            select: { [weak self] r in self?.show(r, automatic: false) },
            setInterval: { [weak self] seconds in self?.interval = seconds; self?.openDashboard() },
            pause: { [weak self] in
                guard let self else { return }
                if self.pausedUntil > Date() { self.pausedUntil = .distantPast; self.openDashboard() }
                else { self.pause() }
            }, close: { [weak self] in self?.dismiss() })
        render(view, width: 405, height: 580, automatic: false)
    }
    @objc func openWelcome() {
        active = nil; mode = "welcome"
        UserDefaults.standard.set(true, forKey: "onboardingSeen")
        let view = WelcomeDashboard(openInbox: { [weak self] in self?.userDashboard() }, openSettings: { [weak self] in self?.openSettings() })
        render(view,width: 405,height: 455,automatic: false)
    }
    func loginStatus() -> String {
        switch SMAppService.mainApp.status {
        case .enabled: return "开启 · macOS 登录项"
        case .requiresApproval: return "等待你在系统设置确认"
        case .notRegistered: return "关闭 · 默认不启用"
        case .notFound: return "当前安装形式不支持"
        @unknown default: return "状态未知"
        }
    }
    func manageLogin() {
        let service = SMAppService.mainApp
        let alert = NSAlert()
        alert.messageText = "登录时自动启动"
        alert.informativeText = "这是可选设置。开启后，macOS 登录时运行 DotBubble；也可随时关闭。"
        if service.status == .enabled { alert.addButton(withTitle: "关闭自动启动") }
        else if service.status == .requiresApproval { alert.addButton(withTitle: "打开系统设置") }
        else { alert.addButton(withTitle: "开启自动启动") }
        alert.addButton(withTitle: "取消")
        alert.addButton(withTitle: "系统登录项设置")
        let choice = alert.runModal()
        do {
            if choice == .alertFirstButtonReturn {
                if service.status == .enabled { try service.unregister() }
                else if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                else { try service.register() }
            } else if choice == .alertThirdButtonReturn { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            let errorAlert = NSAlert(); errorAlert.messageText = "自动启动设置未成功"; errorAlert.informativeText = error.localizedDescription; errorAlert.runModal()
        }
        openSettings()
    }
    @objc func openSettings() {
        active = nil; mode = "settings"
        let view = SettingsDashboard(preferences: preferences, paused: pausedUntil > Date(),
            launchStatus: loginStatus(), configureLogin: { [weak self] in self?.manageLogin() },
            openPet: { [weak self] in self?.openPetAppearance() },
            save: { [weak self] p in self?.preferences = p; p.save(); self?.applyAppearance(); self?.badge.setPetMotion(p.idleMotion); self?.nextPop = Date().addingTimeInterval(Double(p.interval*60)); self?.openDashboard() },
            pauseFor: { [weak self] seconds in self?.pausedUntil = seconds.map { Date().addingTimeInterval($0) } ?? .distantPast; self?.openSettings() },
            back: { [weak self] in self?.openDashboard() })
        render(view, width: 405, height: 655, automatic: false)
    }
    @objc func openPetAppearance() {
        active = nil; mode = "pet"
        let view = PetAppearanceDashboard(skin:petSkin,preview:petImage,
            choose:{ [weak self] in self?.choosePetImage() },
            toggle:{ [weak self] enabled in
                guard let self, !enabled || self.petImage != nil else { return }
                var changed = self.petSkin; changed.enabled = enabled; self.updatePetSkin(changed)
            },remove:{ [weak self] in
                guard let self else { return }
                self.updatePetSkin(PetSkin(enabled:false,size:self.petSkin.size,data:nil))
            },resize:{ [weak self] size in
                guard let self, PetSkin.sizes.contains(size) else { return }
                var changed = self.petSkin; changed.size = size; self.updatePetSkin(changed)
            },back:{ [weak self] in self?.openSettings() })
        render(view,width:405,height:525,automatic:false)
        NSApp.activate(ignoringOtherApps:true); card?.makeKeyAndOrderFront(nil)
    }
    func choosePetImage() {
        let picker = NSOpenPanel()
        picker.title = "选择桌宠形象"
        picker.prompt = "使用这张图片"
        picker.allowedContentTypes = [.png,.jpeg,.gif]
        picker.canChooseFiles = true; picker.canChooseDirectories = false; picker.allowsMultipleSelection = false
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let imported = try PetSkin.imported(from:url,size:petSkin.size)
            updatePetSkin(imported)
        } catch { petError(error) }
    }
    func petError(_ error: Error) {
        let alert = NSAlert(); alert.messageText = "无法更换桌宠形象"
        alert.informativeText = error.localizedDescription; alert.runModal()
    }
    func updatePetSkin(_ next: PetSkin) {
        do {
            let image = try next.data.map { try PetImage($0) }
            try next.save()
            petSkin = next; petImage = image
            badge.configurePet(next.enabled ? image : nil,motion:preferences.idleMotion)
            let current = orb.frame, side = next.displaySize
            let desired = NSRect(x:current.midX-side/2,y:current.midY-side/2,width:side,height:side)
            let area = PanelPlacement.closest(NSPoint(x:current.midX,y:current.midY),areas:NSScreen.screens.map(\.visibleFrame))
            orb.setFrame(PanelPlacement.clamp(desired,to:area),display:true)
            savePosition()
            openPetAppearance()
        } catch { petError(error) }
    }
    func openHistory() {
        active = nil; mode = "history"
        let view = HistoryDashboard(entries: inbox.history(), available: Set(inbox.reminders.map(\.id)),
            back: { [weak self] in self?.openDashboard() },
            restore: { [weak self] id in self?.inbox.restore(id); self?.badge.count = self?.inbox.pending().count ?? 0; self?.openDashboard() })
        render(view, width: 405, height: 493, automatic: false)
        card?.makeKeyAndOrderFront(nil)
    }
    @objc func createManual() { openEditor(nil) }
    func openEditor(_ existing: Reminder?) {
        active = nil; mode = "editor"
        let view = ManualEditor(existing: existing, onSave: { [weak self] title, notes, category, due, priority, start in
            guard let self else { return }
            try self.inbox.saveManual(id: existing?.id, title: title, body: notes, category: category, due: due, priority: priority, startsAt: start)
            self.badge.count = self.inbox.pending().count
            self.openDashboard()
        }, onDelete: { [weak self] in
            guard let self, let existing else { return }
            try self.inbox.deleteManual(existing.id)
            self.badge.count = self.inbox.pending().count
            self.openDashboard()
        }, onCancel: { [weak self] in self?.openDashboard() })
        render(view, width: 405, height: 575, automatic: false)
        NSApp.activate(ignoringOtherApps: true)
        card?.makeKeyAndOrderFront(nil)
    }
    func nextReminder() {
        let list = inbox.pending()
        guard !list.isEmpty else { show(nil, automatic: false); return }
        let i = list.firstIndex(where: { $0.id == active?.id }) ?? -1
        show(list[(i+1) % list.count], automatic: false)
    }
    func dismiss() { presentation = UUID(); card?.orderOut(nil); card = nil; active = nil; mode = "closed"; badge?.speaking = false }
    func complete() { if let r = active { inbox.complete(r.id) }; badge.count = inbox.pending().count; openDashboard() }
    func snooze(_ seconds: TimeInterval) { if let r = active { inbox.snooze(r.id, seconds: seconds) }; badge.count = inbox.pending().count; openDashboard() }
    func requestHelp() {
        guard let r = active, !inbox.pendingHelpIDs().contains(r.id) else { return }
        do {
            try inbox.requestHelp(r)
            show(r, automatic: false, recordShown:false)
        } catch { let alert = NSAlert(); alert.messageText = "无法记录协助请求"; alert.informativeText = error.localizedDescription; alert.runModal() }
    }
    func copyAssistancePrompt(_ reminder: Reminder) -> Bool {
        // Explicit click only: do not auto-paste/send or change any request state.
        guard let prompt = inbox.assistancePrompt(for: reminder) else { return false }
        let board = NSPasteboard.general
        board.clearContents()
        return board.setString(prompt,forType:.string)
    }
    @objc func openChat() { if let url = URL(string: "https://chatgpt.com/") { NSWorkspace.shared.open(url) } }
    @objc func pause() { pausedUntil = Date().addingTimeInterval(3600); dismiss() }
    @objc func resume() { pausedUntil = .distantPast; nextPop = Date(); refresh() }
    @objc func quit() { NSApplication.shared.terminate(nil) }
}

// Synthetic original blob used only by the self-test and optional preview renderer.
func testPetBytes(animated: Bool) throws -> Data {
    let output = NSMutableData()
    let kind = animated ? UTType.gif.identifier : UTType.png.identifier
    guard let dest = CGImageDestinationCreateWithData(output,kind as CFString,animated ? 2 : 1,nil) else {
        throw PetImage.error("Cannot create test fixture")
    }
    if animated { CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary) }
    for i in 0..<(animated ? 2 : 1) {
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data:nil,width:64,height:64,bitsPerComponent:8,bytesPerRow:256,space:cs,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw PetImage.error("Cannot create test frame")
        }
        let y = CGFloat(8+i*3)
        context.setFillColor(red:0.98,green:0.80,blue:0.51,alpha:1)
        context.fillEllipse(in:CGRect(x:8,y:y,width:48,height:44))
        context.setFillColor(red:0.2,green:0.13,blue:0.08,alpha:1)
        context.fillEllipse(in:CGRect(x:22,y:y+23,width:4,height:5))
        context.fillEllipse(in:CGRect(x:38,y:y+23,width:4,height:5))
        context.fillEllipse(in:CGRect(x:29,y:y+14,width:6,height:3))
        guard let frame = context.makeImage() else { throw PetImage.error("Cannot render test frame") }
        let options: CFDictionary? = animated ? [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.20]] as CFDictionary : nil
        CGImageDestinationAddImage(dest,frame,options)
    }
    guard CGImageDestinationFinalize(dest) else { throw PetImage.error("Cannot encode test image") }
    return output as Data
}

@MainActor
func renderSampleViews(to folder: URL) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    func write<V: View>(_ view: V, named name: String) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let cgImage = renderer.cgImage else { throw CocoaError(.fileWriteUnknown) }
        let bitmap = NSBitmapImageRep(cgImage: cgImage)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: folder.appendingPathComponent(name))
    }
    NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
    let sample = Reminder(id: "sample-1", title: "今天的学习计划完成了吗？", body: "留出 20 分钟整理笔记，或者让你的助手帮你梳理下一步。", category: "学习")
    let later = Reminder(id: "manual:sample-2", title: "确认明天的会议安排", body: "打开日程，检查时间和地点。", category: "日程", source: "local:manual")
    let mail = Reminder(id: "sample-3", title: "有一封邮件需要回复", body: "可以先请助手拟一份回复，再决定是否发送。", category: "邮件")
    let blank: () -> Void = {}
    try write(HStack(spacing:4) {
        SpeechBubble(text:"昨天的性格测试，你做了吗？",tail:.right,anchor:38,width:254,height:76,open:blank)
        CompanionOrb(speaking:true)
    }.padding(6).environment(\.colorScheme,.dark),named:"speech.png")
    try write(HStack(spacing:4) {
        SpeechBubble(text:"Did you finish today's study plan?",tail:.right,anchor:38,width:254,height:76,open:blank)
        CompanionOrb(speaking:true)
    }.padding(6).environment(\.colorScheme,.dark),named:"speech-en.png")
    try write(CompanionOrb().padding(6).environment(\.colorScheme,.dark),named:"orb.png")
    let testSkin = PetSkin(enabled:true,size:80,data:try testPetBytes(animated:true))
    try write(PetAppearanceDashboard(skin:testSkin,preview:try PetImage(testSkin.data!),choose:blank,toggle:{_ in},remove:blank,resize:{_ in},back:blank).environment(\.colorScheme,.dark),named:"pet-appearance.png")
    try write(ReminderCard(reminder: sample, pending: 3, index: 0, syncText: "示例数据", queued: false, demoMode: true,
        openInbox: blank, close: blank, done: blank, snooze: { _ in }, request: blank, next: blank).environment(\.colorScheme, .dark), named: "card.png")
    try write(ReminderCard(reminder: sample, pending: 3, index: 0, syncText: "示例数据", queued: true, demoMode: true,
        openInbox: blank, close: blank, done: blank, snooze: { _ in }, request: blank, next: blank).environment(\.colorScheme, .dark), named: "help-queued.png")
    try write(InboxDashboard(ready: [sample,later,mail], deferred: [], completedCount: 2, syncText: "示例数据", interval: 1800, demoMode: true,
        select: { _ in }, setInterval: { _ in }, pause: blank, close: blank).environment(\.colorScheme, .dark), named: "inbox.png")
    NSApplication.shared.appearance = NSAppearance(named: .aqua)
    try write(InboxDashboard(ready: [sample,later,mail], deferred: [], completedCount: 2, syncText: "示例数据", interval: 1800, demoMode: true,
        select: { _ in }, setInterval: { _ in }, pause: blank, close: blank).environment(\.colorScheme, .light), named: "inbox-light.png")
}
if let index = CommandLine.arguments.firstIndex(of: "--render-demo"), index + 1 < CommandLine.arguments.count {
    try MainActor.assumeIsolated {
        try renderSampleViews(to: URL(fileURLWithPath: CommandLine.arguments[index+1], isDirectory: true))
    }
} else if CommandLine.arguments.contains("--self-test") {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("dotbubble-test-" + UUID().uuidString)
    setenv("DOTBUBBLE_HOME", dir.path, 1)
    defer { try? FileManager.default.removeItem(at: dir) }
    try AppPaths.prepare()
    // New skin storage must remain independent of reminder state and source files.
    precondition(PetSkin.load() == PetSkin() && PetSkin().displaySize == 48)
    let png = try testPetBytes(animated:false), gif = try testPetBytes(animated:true)
    let still = try PetImage(png), moving = try PetImage(gif)
    precondition(still.format == "PNG" && !still.animated && moving.format == "GIF" && moving.animated)
    let view = BubbleView(frame:NSRect(x:0,y:0,width:80,height:80))
    view.configurePet(moving,motion:true)
    let imageView = view.subviews.compactMap { $0 as? PetImageView }.first!
    precondition(!imageView.isHidden && imageView.image != nil && imageView.hitTest(NSPoint(x:20,y:20)) == nil)
    if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { precondition(imageView.animates) }
    view.setPetMotion(false); precondition(!imageView.animates)
    view.configurePet(nil,motion:false); precondition(imageView.isHidden && imageView.image == nil)

    let source = dir.appendingPathComponent("sample.gif"); try gif.write(to:source)
    var skin = try PetSkin.imported(from:source,size:80); try skin.save()
    try FileManager.default.removeItem(at:source)
    precondition(PetSkin.load() == skin && skin.displaySize == 80)
    skin.enabled = false; try skin.save()
    precondition(PetSkin.load() == skin && skin.displaySize == 48 && skin.data != nil)
    skin.enabled = true; skin.size = 96; try skin.save()
    precondition(PetSkin.load() == skin && skin.displaySize == 96)
    let bad = dir.appendingPathComponent("bad.gif"); try Data("invalid".utf8).write(to:bad)
    do { _ = try PetSkin.imported(from:bad,size:64); preconditionFailure("Accepted corrupt skin") }
    catch { precondition(PetSkin.load() == skin) }
    let resized = PanelPlacement.clamp(NSRect(x:1400,y:4,width:96,height:96),to:NSRect(x:0,y:0,width:1440,height:900))
    precondition(resized.maxX <= 1440 && resized.minY >= 0)
    try PetSkin().save(); precondition(PetSkin.load() == PetSkin())
    try Data("bad skin".utf8).write(to:AppPaths.skin); precondition(PetSkin.load() == PetSkin())
    print("PASS: PNG/GIF validation, private skin persistence, source independence, restore/default, resize, corruption fallback")
    let a = Reminder(id: "a", title: "Test", body: "Synthetic only", due: Date().addingTimeInterval(600))
    let b = Reminder(id: "b", title: "Later", body: "Synthetic only")
    let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
    try encoder.encode([a,b,a]).write(to: AppPaths.feed)
    let legacyDecoder = JSONDecoder(); legacyDecoder.dateDecodingStrategy = .iso8601
    let legacy = try legacyDecoder.decode(Reminder.self, from: Data(#"{"id":"legacy","title":"Old","body":"Example"}"#.utf8))
    precondition(legacy.category == "提醒" && legacy.priorityValue == 1)
    let inbox = Inbox()
    precondition(inbox.pending().map(\.id) == ["a","b"])
    inbox.shown("a"); precondition(inbox.next()?.id == "b"); precondition(inbox.nextCompanion(minimumRepeat:360)?.id == "b")
    inbox.snooze("b", seconds: 60); precondition(inbox.pending().map(\.id) == ["a"])
    inbox.complete("a"); precondition(Inbox().pending().isEmpty)
    try inbox.requestHelp(b)
    try inbox.requestHelp(b)
    precondition(Inbox().pendingHelpIDs() == ["b"])
    let requestFiles = try FileManager.default.contentsOfDirectory(at: AppPaths.requests, includingPropertiesForKeys: nil)
    precondition(requestFiles.count == 1 && inbox.helpStatus(for: b.id) == .queued)
    let request = inbox.helpEvents(in: AppPaths.requests).first!
    let copied = inbox.assistancePrompt(for: b)!
    precondition(copied.contains("DotBubble 协助编号: "+request.id))
    precondition(copied == inbox.assistancePrompt(for: b) && inbox.helpStatus(for: b.id) == .queued)
    precondition(inbox.assistancePrompt(for: a) == nil)
    try FileManager.default.createDirectory(at: AppPaths.handled, withIntermediateDirectories: true)
    try FileManager.default.moveItem(at: requestFiles[0], to: AppPaths.handled.appendingPathComponent(requestFiles[0].lastPathComponent))
    precondition(inbox.helpStatus(for: b.id) == .handled)
    precondition(inbox.assistancePrompt(for: b) == nil)
    try inbox.requestHelp(b)
    precondition(inbox.helpStatus(for: b.id) == .queued)
    let copiedAgain = inbox.assistancePrompt(for: b)!
    precondition(copied != copiedAgain && !copiedAgain.contains(request.id))
    precondition(inbox.helpEvents(in: AppPaths.requests).count == 1)
    print("PASS: explicit copied help identity, unchanged queue on copy, acknowledged state, fresh retry identity")
    let local = try inbox.saveManual(title: "  Personal reminder  ", body: "Notes", category: "学习", due: nil)
    precondition(local.id.hasPrefix(Inbox.manualPrefix) && local.title == "Personal reminder")
    precondition(Inbox().pending().map(\.id) == [local.id])
    let edited = try inbox.saveManual(id: local.id, title: "Edited", body: "Updated", category: "工作", due: Date(timeIntervalSince1970: 1900000000))
    precondition(edited.id == local.id && Inbox().reminders.first(where: { $0.id == local.id }) == edited)
    // An external producer may replace the entire feed, without touching manual data.
    try encoder.encode([Reminder(id: "c", title: "New feed", body: "Synthetic only")]).write(to: AppPaths.feed, options: .atomic)
    inbox.reload()
    precondition(Set(inbox.reminders.map(\.id)) == [local.id, "c"])
    try inbox.deleteManual(local.id)
    precondition(Inbox().reminders.map(\.id) == ["c"])
    precondition(CompanionPolicy.repeatGap(for:3) == 360)
    precondition(CompanionPolicy.repeatGap(for:1) == 120)
    precondition(CompanionPolicy.maySpeak(now:Date(timeIntervalSince1970:100),last:Date(timeIntervalSince1970:50)))
    precondition(!CompanionPolicy.maySpeak(now:Date(timeIntervalSince1970:100),last:Date(timeIntervalSince1970:70)))
    precondition(Set(CompanionPolicy.lines).count == CompanionPolicy.lines.count)
    precondition(!OrbDrag.moved(from:NSPoint(x:10,y:10),to:NSPoint(x:12,y:11)))
    precondition(OrbDrag.moved(from:NSPoint(x:10,y:10),to:NSPoint(x:40,y:18)))
    precondition(OrbDrag.origin(initial:NSPoint(x:100,y:100),mouseStart:NSPoint(x:10,y:10),current:NSPoint(x:40,y:18)) == NSPoint(x:130,y:108))
    let simulationArea = NSRect(x: 0,y: 0,width: 1440,height: 900)
    let speechOnLeft = PanelPlacement.speech(near:NSRect(x:1380,y:100,width:48,height:48),width:254,height:76,area:simulationArea)
    precondition(speechOnLeft.tail == .right && simulationArea.contains(speechOnLeft.rect) && speechOnLeft.rect.maxX < 1380)
    let speechOnRight = PanelPlacement.speech(near:NSRect(x:10,y:100,width:48,height:48),width:254,height:76,area:simulationArea)
    precondition(speechOnRight.tail == .left && simulationArea.contains(speechOnRight.rect))
    let speechNarrow = PanelPlacement.speech(near:NSRect(x:130,y:5,width:48,height:48),width:254,height:76,area:NSRect(x:0,y:0,width:300,height:600))
    precondition(speechNarrow.tail == .bottom && speechNarrow.rect.minY >= 53)
    let compact = Reminder(id:"x",title:"  Example\n reminder   ",body:"Body")
    precondition(compact.speechText == "Example reminder")
    precondition(Reminder(id:"x",title:"Example",body:"Details").assistancePrompt(for:request) == nil)
    let left = NSRect(x: -1440, y: 0, width: 1440, height: 800)
    let right = NSRect(x: 0, y: 0, width: 1200, height: 700)
    precondition(PanelPlacement.closest(NSPoint(x: -500, y: 100), areas: [left,right]) == left)
    let small = NSRect(x: -350, y: 0, width: 350, height: 300)
    let safe = PanelPlacement.card(near: NSRect(x: -30, y: 40, width: 64, height: 64), width: 405, height: 575, area: small)
    precondition(small.contains(safe) && safe.height <= small.height-24)
    precondition(right.contains(PanelPlacement.clamp(NSRect(x: 2000, y: -100, width: 64, height: 64), to: right)))
    precondition(NotificationPreferences.allowed(hour: 23, start: 22, end: 7))
    precondition(!NotificationPreferences.allowed(hour: 12, start: 22, end: 7))
    precondition(NotificationPreferences.allowed(hour: 12, start: 8, end: 8))
    precondition(!NotificationPreferences.allowed(hour: 22, start: 8, end: 22))
    let prefs = UserDefaults(suiteName: "dotbubble-test-" + UUID().uuidString)!
    let custom = NotificationPreferences(interval: 120, activeStart: 10, activeEnd: 23, popupSeconds: 30, automatic: false, chatter: false, idleMotion: false)
    custom.save(prefs); precondition(NotificationPreferences.load(prefs) == custom)
    let now = Date()
    let future = try inbox.saveManual(title: "Future", body: "Wait until start", category: "学习", due: now.addingTimeInterval(7200), priority: 2, startsAt: now.addingTimeInterval(3600))
    let high = try inbox.saveManual(title: "High Priority", body: "Searchable", category: "工作", due: nil, priority: 2)
    precondition(inbox.pending(now: now).first?.id == high.id)
    precondition(inbox.deferred(now: now).contains { $0.id == future.id })
    precondition(inbox.pending(now: now.addingTimeInterval(3601)).contains { $0.id == future.id })
    precondition(high.matches("searchable", category: "工作") && !high.matches("searchable", category: "学习"))
    inbox.complete(high.id); precondition(inbox.history().first?.id == high.id)
    let reopened = Inbox(); precondition(reopened.history().first?.id == high.id && !reopened.pending().contains { $0.id == high.id })
    reopened.restore(high.id); precondition(!reopened.state.completed.contains(high.id))
    precondition(reopened.pending().contains { $0.id == high.id } && !reopened.history().contains { $0.id == high.id })
    try encoder.encode(SyncHeartbeat(checkedAt: now, status: "ok")).write(to: AppPaths.heartbeat)
    precondition(inbox.syncLabel(now: now).contains("最近同步"))
    precondition(inbox.syncLabel(now: now.addingTimeInterval(4*3600)).contains("暂停"))
    try Data("invalid-feed".utf8).write(to: AppPaths.feed)
    let beforeFeedError = inbox.reminders; inbox.reload()
    precondition(inbox.reminders == beforeFeedError && inbox.syncLabel().contains("异常"))
    // Invalid manual data is surfaced, not silently replaced.
    try Data("invalid-json".utf8).write(to: AppPaths.manual)
    do {
        _ = try inbox.saveManual(title: "Must not overwrite", body: "", category: "个人", due: nil)
        preconditionFailure("Damaged manual file was overwritten")
    } catch { precondition((try? String(contentsOf: AppPaths.manual, encoding: .utf8)) == "invalid-json") }
    try Data("invalid-state".utf8).write(to: AppPaths.state)
    let corrupt = Inbox()
    corrupt.complete(high.id)
    precondition((try? String(contentsOf: AppPaths.state, encoding: .utf8)) == "invalid-state")
    print("PASS: legacy feed, ordering, priority, future start, search, cooldown, fair repeat, chatter timing, snooze, manual CRUD, history/restore, help lifecycle, sync health, corrupt storage protection, settings and screen geometry")
} else {
    let app = NSApplication.shared
    let delegate = DotApp()
    app.delegate = delegate
    app.run()
}
