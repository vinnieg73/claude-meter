import Foundation

/// One model response, as Claude Code logged it.
struct Turn: Codable {
    /// message id + request id; a turn is written once per content block
    let key: String
    let at: Date
    let project: String
    let model: String
    let session: String
    let input: Int
    let output: Int
    let cacheRead: Int
    let write5m: Int
    let write1h: Int
    let fast: Bool
    /// A subagent's turn (a helper the session started), not the session's own loop: its spend counts with
    /// the session's, but its model isn't the session's (`Meter.recentBySession`).
    let sidechain: Bool
    /// API-list-price equivalent. Derived, not stored, so a pricing change reaches cached turns.
    let cost: Double
    /// On Fable, the model with a weekly limit of its own. Derived too.
    let fable: Bool

    var cacheWrite: Int { write5m + write1h }
    var tokens: Int { input + output + cacheRead + cacheWrite }

    init(key: String, at: Date, project: String, model: String, session: String, input: Int,
         output: Int, cacheRead: Int, write5m: Int, write1h: Int, fast: Bool, sidechain: Bool = false) {
        self.key = key
        self.at = at
        self.project = project
        self.model = model
        self.session = session
        self.input = input
        self.output = output
        self.cacheRead = cacheRead
        self.write5m = write5m
        self.write1h = write1h
        self.fast = fast
        self.sidechain = sidechain
        cost = Pricing.cost(model: model, input: input, output: output, cacheRead: cacheRead,
                            write5m: write5m, write1h: write1h, fast: fast)
        fable = Pricing.bare(model).lowercased().contains("fable")
    }

    /// The same turn with the larger of each count. Copies written mid-stream carry a partial
    /// output count; the later ones carry the final one.
    func merged(with other: Turn) -> Turn {
        Turn(key: key, at: at, project: project, model: model, session: session,
             input: max(input, other.input), output: max(output, other.output),
             cacheRead: max(cacheRead, other.cacheRead), write5m: max(write5m, other.write5m),
             write1h: max(write1h, other.write1h), fast: fast || other.fast, sidechain: sidechain)
    }

    func grows(_ other: Turn) -> Bool {
        other.output > output || other.input > input || other.cacheRead > cacheRead
            || other.write5m > write5m || other.write1h > write1h
            || (other.fast && !fast) // a later copy may be the first to say it ran in fast mode
    }

    private enum CodingKeys: String, CodingKey {
        case key, at, project, model, session, input, output, cacheRead, write5m, write1h, fast, sidechain
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(key: try c.decode(String.self, forKey: .key),
                  at: try c.decode(Date.self, forKey: .at),
                  project: try c.decode(String.self, forKey: .project),
                  model: try c.decode(String.self, forKey: .model),
                  session: try c.decode(String.self, forKey: .session),
                  input: try c.decode(Int.self, forKey: .input),
                  output: try c.decode(Int.self, forKey: .output),
                  cacheRead: try c.decode(Int.self, forKey: .cacheRead),
                  write5m: try c.decode(Int.self, forKey: .write5m),
                  write1h: try c.decode(Int.self, forKey: .write1h),
                  fast: try c.decode(Bool.self, forKey: .fast),
                  sidechain: try c.decodeIfPresent(Bool.self, forKey: .sidechain) ?? false)
    }
}

/// Tails the Claude Code transcripts. Keeps a byte offset per file so each refresh reads only
/// what was appended, and caches what it has read so a relaunch starts warm.
/// Only touched from one serial queue.
final class LogIndex: @unchecked Sendable {
    /// Claude Code keeps its config in ~/.claude unless CLAUDE_CONFIG_DIR moves it. Resolved,
    /// because the directory walk returns nothing when the folder itself is a symlink. Worked out on
    /// this queue, not at launch (asking the login shell can take seconds), and kept once the shell
    /// has answered; until then ~/.claude stands in and the shell is asked again at the next walk.
    private var root: URL {
        if let settledRoot { return settledRoot }
        let base = ShellEnv.claudeConfigDir
            .map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
        let url = base.appendingPathComponent("projects").resolvingSymlinksInPath()
        if ShellEnv.settled { settledRoot = url }
        return url
    }
    private var settledRoot: URL?
    /// The time the 8-day horizon counts back from: now, or the replay's newest reading.
    var clock: () -> Date = Date.init
    /// A weekly window never reaches back further than this.
    private let horizon: TimeInterval = 8 * 86400
    /// Turns before this were never read. A window that began earlier has spend the index can't see,
    /// so it can't teach a cap.
    private(set) var coveredFrom = Date.distantPast

    /// How far each file has been read, and which file it was: a transcript replaced in place
    /// has a new inode and is read again from the start.
    private struct Mark: Codable {
        var offset: UInt64
        var inode: UInt64
        /// The file's first bytes when last read: a file rewritten in place keeps its inode,
        /// and may have regrown past the offset before the next look.
        var head: Data?
    }

    private static func head(of path: String) -> Data? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        return try? handle.read(upToCount: 64)
    }

    private var marks: [String: Mark] = [:]
    /// Where each turn sits in `turns`, by key. A turn is written once per content block, so a
    /// later copy updates the one already held instead of being counted again.
    private var position: [String: Int] = [:]
    private var projectOfCwd: [String: String] = [:]
    private var projectOfSession: [String: String] = [:]
    private var customTitles: [String: String] = [:]
    private var agentNames: [String: String] = [:]
    /// The desktop app's titles, refound with the transcripts once a minute.
    private let desktop = DesktopTitles()
    private var desktopNames = DesktopTitles.Names()
    /// Uptime, not the wall clock: setting the clock back would otherwise pause these.
    private var lastSaved: TimeInterval = -.infinity
    /// Recent transcripts, refound once a minute.
    private var known: [String] = []
    private var lastDiscovery: TimeInterval = -.infinity
    private static let skipped: Set<String> = ["tool-results", "memory"]
    /// Set when a turn arrives earlier than the one before it (files are read in no set order).
    private var unsorted = false
    private var dirty = false

    private(set) var turns: [Turn] = []

    private static let usageMarker = Data("\"usage\"".utf8)
    private static let assistantMarker = Data("\"assistant\"".utf8)
    private static let titleMarker = Data("\"custom-title\"".utf8)
    private static let agentMarker = Data("\"agent-name\"".utf8)
    private let decoder = JSONDecoder()
    private let isoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private let iso = ISO8601DateFormatter()

    /// What the app calls each session: its desktop app title, else its own title, else the desktop
    /// app's summary of its last turn (a Remote Control session the app never titled), else its project.
    var sessionNames: [String: String] {
        var names = projectOfSession
        names.merge(desktopNames.summaries.filter { names[$0.key] != nil }) { $1 }
        names.merge(agentNames) { $1 }
        names.merge(customTitles) { $1 }
        names.merge(desktopNames.titles.filter { names[$0.key] != nil }) { $1 }
        return names
    }

    /// Reads whatever was appended since the last call. Returns true if turns were added or
    /// updated. Checks only the recent transcripts it knows about; the full tree is walked
    /// once a minute to find new ones, since walking it is most of what a refresh would cost.
    @discardableResult
    func refresh() -> Bool {
        let now = clock()
        let cutoff = now.addingTimeInterval(-horizon)
        let uptime = ProcessInfo.processInfo.systemUptime
        if uptime - lastDiscovery > 60 {
            // Moved on with a walk of the tree, not every refresh: it says what the files found cover.
            coveredFrom = max(coveredFrom, cutoff)
            discover(cutoff: cutoff)
            desktopNames = desktop.refresh()
            lastDiscovery = uptime
        }
        var changed = false

        for path in known {
            var info = stat()
            guard stat(path, &info) == 0 else { continue }
            let mtime = Date(timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec))
            guard mtime > cutoff else { continue }
            let url = URL(fileURLWithPath: path)
            let size = UInt64(info.st_size)
            let inode = UInt64(info.st_ino)
            var mark = marks[path] ?? Mark(offset: 0, inode: inode)
            // Replaced (new inode), rewritten shorter, or rewritten in place (a different start):
            // read it again from the top; `position` absorbs the repeats.
            if mark.inode != inode || size < mark.offset { mark = Mark(offset: 0, inode: inode) }
            guard size > mark.offset else {
                marks[path] = mark
                continue
            }
            // A mark from before heads were kept (nil) can't vouch for the file either: read it again once.
            if mark.offset > 0, Self.head(of: path) != mark.head {
                mark = Mark(offset: 0, inode: inode)
            }
            if read(url, from: mark.offset, inode: inode, cutoff: cutoff, now: now) { changed = true }
        }

        if changed {
            let before = turns.count
            turns.removeAll { $0.at < cutoff }
            let reorder = unsorted || turns.count < before
            if unsorted {
                turns.sort { $0.at < $1.at }
                unsorted = false
            }
            if reorder { reindex() }
            dirty = true
        }
        return changed
    }

    private func reindex() {
        position = Dictionary(turns.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Transcripts touched within the horizon. Tool-result dumps and memory folders hold
    /// no transcripts and are most of the tree, so they are skipped whole. Also drops what
    /// no longer matters: marks for files gone quiet, names for sessions no longer held.
    private func discover(cutoff: Date) {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isSymbolicLinkKey]
        var found: [String] = []
        // The walk doesn't follow symlinks, so a symlinked project folder is walked on its own;
        // `visited` stops a link that points back into the tree from looping.
        var pending = [root]
        var visited: Set<String> = []
        while let top = pending.popLast() {
            guard visited.insert(top.path).inserted,
                  let files = FileManager.default.enumerator(at: top, includingPropertiesForKeys: keys) else { continue }
            for case let url as URL in files {
                if Self.skipped.contains(url.lastPathComponent) {
                    files.skipDescendants()
                    continue
                }
                let values = try? url.resourceValues(forKeys: Set(keys))
                if values?.isSymbolicLink == true {
                    let target = url.resolvingSymlinksInPath()
                    var isDir: ObjCBool = false
                    if FileManager.default.fileExists(atPath: target.path, isDirectory: &isDir), isDir.boolValue {
                        pending.append(target)
                        continue
                    }
                }
                guard url.pathExtension == "jsonl", let mtime = values?.contentModificationDate,
                      mtime > cutoff else { continue }
                found.append(url.resolvingSymlinksInPath().path)
            }
        }
        known = Array(Set(found))

        let live = Set(found)
        let sessions = Set(turns.map(\.session)).union(found.map { Self.session(of: URL(fileURLWithPath: $0)) })
        let before = marks.count + projectOfSession.count + customTitles.count + agentNames.count
        marks = marks.filter { live.contains($0.key) }
        projectOfSession = projectOfSession.filter { sessions.contains($0.key) }
        customTitles = customTitles.filter { sessions.contains($0.key) }
        agentNames = agentNames.filter { sessions.contains($0.key) }
        if marks.count + projectOfSession.count + customTitles.count + agentNames.count < before { dirty = true }
        // Repos come and go (a git init, a deleted checkout); look them up afresh now and then.
        projectOfCwd.removeAll(keepingCapacity: true)
    }

    private func read(_ url: URL, from start: UInt64, inode: UInt64, cutoff: Date, now: Date) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: start)) != nil else { return false }

        // A subagent's own transcript (`<session>/subagents/…`): its turns are the session's helpers', not its loop's.
        let helper = url.pathComponents.contains("subagents")
        // Chunked, so the first scan of a few hundred MB of logs never sits in memory at once.
        var changed = false
        var offset = start
        var pending = Data()
        while true {
            let chunk: Data? = autoreleasepool { try? handle.read(upToCount: 4 << 20) }
            guard let chunk, !chunk.isEmpty else { break }
            pending.append(chunk)
            var lineStart = pending.startIndex
            while let newline = pending[lineStart...].firstIndex(of: 0x0A) {
                let line = pending[lineStart..<newline]
                lineStart = newline + 1
                if line.range(of: Self.usageMarker) != nil, line.range(of: Self.assistantMarker) != nil {
                    autoreleasepool {
                        let found = parseTurns(Data(line), sidechain: helper)
                            ?? Self.tail(of: line).flatMap { parseTurns($0, sidechain: helper) }
                        for turn in found ?? [] where turn.at >= cutoff {
                            if keep(turn) { changed = true }
                        }
                    }
                } else if line.count < 4096,
                          line.range(of: Self.titleMarker) != nil || line.range(of: Self.agentMarker) != nil {
                    parseTitle(Data(line))
                }
            }
            offset += UInt64(lineStart - pending.startIndex)
            pending = Data(pending[lineStart...])
        }
        // A partial last line is left for the next pass.
        marks[url.path] = Mark(offset: offset, inode: inode, head: Self.head(of: url.path))
        return changed
    }

    /// A line that won't parse may be a write cut short with the next line appended straight after it:
    /// the last line start inside it is that next line, whole.
    private static let lineStart = Data("{\"parentUuid\"".utf8)
    private static func tail(of line: Data) -> Data? {
        guard let r = line.range(of: lineStart, options: .backwards), r.lowerBound > line.startIndex else { return nil }
        return Data(line[r.lowerBound...])
    }

    /// Adds a new turn, or folds a later copy into the one already held. True if anything changed.
    private func keep(_ turn: Turn) -> Bool {
        if let i = position[turn.key], i < turns.count, turns[i].key == turn.key {
            guard turns[i].grows(turn) else { return false }
            turns[i] = turns[i].merged(with: turn)
            return true
        }
        if let last = turns.last, turn.at < last.at { unsorted = true }
        position[turn.key] = turns.count
        turns.append(turn)
        return true
    }

    /// The line's turn, and one more for each advisor call inside it (1.4). An advisor call is a second model
    /// (Opus, say) consulted mid-turn: Claude Code logs it as an iteration of type `advisor_message` with its
    /// own model, outside the line's totals, and Anthropic bills it at that model's rates. They were never
    /// counted: 473 calls, $537, between Oct 7 and Dec 8, 2026. Each is a turn of its own under the same
    /// session, marked as a helper's so the row keeps its own model. Nil when the line isn't a turn.
    /// Internal for the replay's synthetic checks.
    func parseTurns(_ line: Data, sidechain: Bool) -> [Turn]? {
        guard let entry = try? decoder.decode(LogLine.self, from: line),
              let main = parseTurn(entry, sidechain: sidechain) else { return nil }
        var turns = [main]
        for (i, part) in (entry.message?.usage?.iterations ?? []).enumerated() where part.isAdvisor {
            guard let model = part.model, !part.isEmpty else { continue }
            let write1h = part.cache_creation?.ephemeral_1h_input_tokens ?? 0
            let write5m = part.cache_creation?.ephemeral_5m_input_tokens ?? max(0, (part.cache_creation_input_tokens ?? 0) - write1h)
            turns.append(Turn(key: main.key + "|advisor\(i)", at: main.at, project: main.project, model: model, session: main.session,
                              input: part.input_tokens ?? 0, output: part.output_tokens ?? 0,
                              cacheRead: part.cache_read_input_tokens ?? 0, write5m: write5m, write1h: write1h,
                              fast: part.speed == "fast", sidechain: true))
        }
        return turns
    }

    /// `sidechain`: the file is a subagent's (`<session>/subagents/…`), whatever its lines say.
    private func parseTurn(_ entry: LogLine, sidechain: Bool) -> Turn? {
        guard entry.type == "assistant",
              let message = entry.message, var usage = message.usage,
              let model = message.model, model != "<synthetic>",
              let stamp = entry.timestamp,
              let stamped = isoFrac.date(from: stamp) ?? iso.date(from: stamp) else { return nil }
        // A clock that ran ahead leaves lines dated in the future; they happened by now at the latest.
        // The real now, not `clock()`: the replay's clock stops at its newest reading, and turns logged
        // after it keep their own times.
        let at = min(stamped, Date())
        // Some versions logged the counts only per iteration, leaving the totals at zero. The session's own
        // iterations only: an advisor's is another model's, counted as its own turn (`parseTurns`).
        if usage.isEmpty, let iterations = usage.iterations?.filter({ !$0.isAdvisor }), !iterations.isEmpty {
            usage = iterations.reduce(into: LogLine.Usage()) { $0.add($1) }
        }

        // Without a message id, the request id and time stand in, so a re-read can't count it twice.
        let key = (message.id ?? "t:\(stamp)|\(entry.sessionId ?? "")") + "|" + (entry.requestId ?? "")
        let project = project(for: entry.cwd ?? "")
        let session = entry.sessionId ?? "?"
        projectOfSession[session] = project

        let write1h = usage.cache_creation?.ephemeral_1h_input_tokens ?? 0
        let writeAll = usage.cache_creation_input_tokens ?? 0
        let write5m = usage.cache_creation?.ephemeral_5m_input_tokens ?? max(0, writeAll - write1h)
        return Turn(key: key, at: at, project: project, model: model, session: session,
                    input: usage.input_tokens ?? 0, output: usage.output_tokens ?? 0,
                    cacheRead: usage.cache_read_input_tokens ?? 0, write5m: write5m,
                    write1h: write1h, fast: usage.speed == "fast", sidechain: sidechain || entry.isSidechain == true)
    }

    private func parseTitle(_ line: Data) {
        guard let entry = try? decoder.decode(TitleLine.self, from: line),
              let session = entry.sessionId else { return }
        if entry.type == "custom-title", let title = entry.customTitle, !title.isEmpty {
            customTitles[session] = title
        } else if entry.type == "agent-name", let name = entry.agentName, !name.isEmpty {
            agentNames[session] = name
        }
    }

    /// Names a working directory by its repo, so `Surge/web/src` counts as Surge.
    private func project(for cwd: String) -> String {
        if let known = projectOfCwd[cwd] { return known }
        guard !cwd.isEmpty, cwd != "/" else { return "unknown" }
        var path = cwd
        if let r = path.range(of: "/.claude/worktrees/") { path = String(path[..<r.lowerBound]) }
        var dir = URL(fileURLWithPath: path)
        var name = dir.lastPathComponent
        // Checking for .git on an unreachable network volume can hang the scan; name it by folder.
        let remote = path.hasPrefix("/Volumes/") || path.hasPrefix("/net/")
        while !remote && dir.path != "/" && dir.path != NSHomeDirectory() {
            if FileManager.default.fileExists(atPath: dir.appendingPathComponent(".git").path) {
                name = dir.lastPathComponent
                break
            }
            dir.deleteLastPathComponent()
        }
        projectOfCwd[cwd] = name
        return name
    }

    /// `<session>.jsonl`, or anything under `<session>/subagents/`: a subagent, or a workflow's
    /// agents at `<session>/subagents/workflows/wf_…/agent-x.jsonl`.
    private static func session(of url: URL) -> String {
        let parts = url.pathComponents
        if let i = parts.lastIndex(of: "subagents"), i > 0 { return parts[i - 1] }
        return url.deletingPathExtension().lastPathComponent
    }

    // MARK: Cache

    private struct IndexCache: Codable {
        /// 2: turns keep their largest copy; files are tracked by inode.
        /// 3: turns say whether a subagent wrote them (`Turn.sidechain`); an older cache can't, so it is read again.
        /// 4: advisor calls are turns too (`parseTurns`); an older cache has none of them.
        static let version = 4
        var version = IndexCache.version
        var marks: [String: Mark]
        var turns: [Turn]
        var projectOfSession: [String: String]
        var customTitles: [String: String]
        var agentNames: [String: String]
    }

    private static let cacheURL: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ClaudeMeter/index.plist")

    /// Picks up where the last run stopped. A missing or older cache just means a full scan.
    func loadCache() {
        guard let data = try? Data(contentsOf: Self.cacheURL),
              let cache = try? PropertyListDecoder().decode(IndexCache.self, from: data),
              cache.version == IndexCache.version else { return }
        let cutoff = clock().addingTimeInterval(-horizon)
        marks = cache.marks // every cache this accepts (4) postdates `head` (0.8.3), so a mark has one unless its file couldn't be read
        turns = cache.turns.filter { $0.at >= cutoff }.sorted { $0.at < $1.at }
        reindex()
        projectOfSession = cache.projectOfSession
        customTitles = cache.customTitles
        agentNames = cache.agentNames
        lastSaved = ProcessInfo.processInfo.systemUptime
    }

    /// Writes at most every five minutes unless forced (on quit).
    func saveCache(force: Bool = false) {
        let uptime = ProcessInfo.processInfo.systemUptime
        guard dirty || force, force || uptime - lastSaved > 300 else { return }
        let cache = IndexCache(marks: marks, turns: turns, projectOfSession: projectOfSession,
                               customTitles: customTitles, agentNames: agentNames)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        if let data = try? encoder.encode(cache) {
            try? FileManager.default.createDirectory(at: Self.cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            // Only a cache that was written is clean; one that wasn't is tried again at the next save.
            if (try? data.write(to: Self.cacheURL, options: .atomic)) != nil { dirty = false }
            lastSaved = uptime
        }
    }
}

/// The few fields of a transcript line this app reads.
private struct LogLine: Decodable {
    let type: String?
    let timestamp: String?
    let requestId: String?
    let sessionId: String?
    let cwd: String?
    let isSidechain: Bool?
    let message: Message?

    struct Message: Decodable {
        let id: String?
        let model: String?
        let usage: Usage?
    }

    struct Usage: Decodable {
        var input_tokens: Int?
        var output_tokens: Int?
        var cache_read_input_tokens: Int?
        var cache_creation_input_tokens: Int?
        var cache_creation: CacheCreation?
        var speed: String?
        var iterations: [Usage]?
        /// On an iteration: "message" for the session's own loop, "advisor_message" for an advisor call,
        /// which also names the model that answered it.
        var type: String?
        var model: String?

        var isAdvisor: Bool { type == "advisor_message" }

        var isEmpty: Bool {
            (input_tokens ?? 0) + (output_tokens ?? 0) + (cache_read_input_tokens ?? 0)
                + (cache_creation_input_tokens ?? 0) == 0
        }

        mutating func add(_ other: Usage) {
            input_tokens = (input_tokens ?? 0) + (other.input_tokens ?? 0)
            output_tokens = (output_tokens ?? 0) + (other.output_tokens ?? 0)
            cache_read_input_tokens = (cache_read_input_tokens ?? 0) + (other.cache_read_input_tokens ?? 0)
            cache_creation_input_tokens = (cache_creation_input_tokens ?? 0) + (other.cache_creation_input_tokens ?? 0)
            // Each part's own split: one without the 5m/1h breakdown wrote its total at 5 minutes, as
            // `parseTurn` reads a whole turn, rather than adding nothing to a breakdown that now exists.
            let other1h = other.cache_creation?.ephemeral_1h_input_tokens ?? 0
            let other5m = other.cache_creation?.ephemeral_5m_input_tokens
                ?? max(0, (other.cache_creation_input_tokens ?? 0) - other1h)
            var cc = cache_creation ?? CacheCreation()
            cc.ephemeral_5m_input_tokens = (cc.ephemeral_5m_input_tokens ?? 0) + other5m
            cc.ephemeral_1h_input_tokens = (cc.ephemeral_1h_input_tokens ?? 0) + other1h
            cache_creation = cc
            if other.speed == "fast" { speed = "fast" }
        }
    }

    struct CacheCreation: Decodable {
        var ephemeral_5m_input_tokens: Int?
        var ephemeral_1h_input_tokens: Int?
    }
}

/// A session's title, as the desktop app or the user set it.
private struct TitleLine: Decodable {
    let type: String?
    let sessionId: String?
    let customTitle: String?
    let agentName: String?
}
