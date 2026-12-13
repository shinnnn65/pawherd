import CoreServices
import CryptoKit
import Darwin
import Foundation

/// Zero-copy, reusable-buffer UTF-8 byte scanner for Agent JSONL logs.
enum ByteTokenScanner {
    struct ScanChunkResult: Equatable {
        let tokens: Int
        let committedOffset: UInt64
        let committedTokens: Int
    }

    static let claudeKeys: [[UInt8]] = [
        Array("\"input_tokens\":".utf8),
        Array("\"output_tokens\":".utf8)
    ]
    static let totalTokensKeys: [[UInt8]] = [
        Array("\"totalTokens\":".utf8)
    ]

    private static let chunkSize = 65_536
    private static let colonByte: UInt8 = 0x3A // ':'
    private static let newlineByte: UInt8 = 0x0A // '\n'
    private static let closeBraceByte: UInt8 = 0x7D // '}'

    /// Scans a JSONL file from `startOffset` using a reusable 64 KB buffer.
    /// `committedOffset` advances to the byte right after the last newline `\n`
    /// so subsequent incremental scans resume cleanly at line boundaries.
    static func scanAdditiveKeys(
        filePath: String,
        startOffset: UInt64 = 0,
        keys: [[UInt8]]
    ) -> ScanChunkResult {
        guard !keys.isEmpty, let fh = FileHandle(forReadingAtPath: filePath) else {
            return ScanChunkResult(tokens: 0, committedOffset: startOffset, committedTokens: 0)
        }
        defer { try? fh.close() }

        if startOffset > 0 {
            do {
                try fh.seek(toOffset: startOffset)
            } catch {
                return ScanChunkResult(tokens: 0, committedOffset: startOffset, committedTokens: 0)
            }
        }

        let maxKeyLen = keys.map(\.count).max() ?? 16
        let maxCarryWithoutNewline = maxKeyLen + 32
        let bufferCapacity = chunkSize * 2

        var buffer = [UInt8](repeating: 0, count: bufferCapacity)
        var carryLen = 0
        var fileStartOffset = startOffset
        var committedOffset = startOffset
        var committedTokens = 0
        var currentLineTokens = 0

        let fd = fh.fileDescriptor
        while true {
            let maxToRead = min(chunkSize, bufferCapacity - carryLen)
            if maxToRead <= 0 { break }
            let bytesRead: Int = buffer.withUnsafeMutableBytes { raw in
                guard let base = raw.baseAddress else { return 0 }
                while true {
                    let n = Darwin.read(fd, base.advanced(by: carryLen), maxToRead)
                    if n < 0 && errno == EINTR { continue }
                    return max(0, n)
                }
            }
            if bytesRead == 0 { break }

            let totalLen = carryLen + bytesRead
            let lastNewline = buffer[0..<totalLen].lastIndex(of: newlineByte)

            if let nl = lastNewline {
                let completeEnd = nl + 1
                let matched = sumKeys(in: buffer, start: 0, end: completeEnd, keys: keys)
                committedTokens += currentLineTokens + matched
                currentLineTokens = 0
                committedOffset = fileStartOffset + UInt64(completeEnd)

                let rem = totalLen - completeEnd
                if rem > 0 {
                    buffer.withUnsafeMutableBytes { raw in
                        guard let base = raw.baseAddress else { return }
                        memmove(base, base.advanced(by: completeEnd), rem)
                    }
                }
                carryLen = rem
                fileStartOffset = committedOffset
            } else {
                // Single very long line without '\n': scan safe prefix, keep tail as carry.
                let safeScanEnd = max(0, totalLen - maxCarryWithoutNewline)
                if safeScanEnd > 0 {
                    currentLineTokens += sumKeys(in: buffer, start: 0, end: safeScanEnd, keys: keys)
                    let rem = totalLen - safeScanEnd
                    buffer.withUnsafeMutableBytes { raw in
                        guard let base = raw.baseAddress else { return }
                        memmove(base, base.advanced(by: safeScanEnd), rem)
                    }
                    carryLen = rem
                    fileStartOffset += UInt64(safeScanEnd)
                } else {
                    carryLen = totalLen
                }
            }
        }

        var trailingTokens = currentLineTokens
        if carryLen > 0 {
            trailingTokens += sumKeys(in: buffer, start: 0, end: carryLen, keys: keys)
        }

        return ScanChunkResult(
            tokens: committedTokens + trailingTokens,
            committedOffset: committedOffset,
            committedTokens: committedTokens
        )
    }

    /// Scans `buffer[start..<end]` for `<key><digits>` using vectorized `memchr` on `:` (`0x3A`).
    @inline(__always)
    private static func sumKeys(in buffer: [UInt8], start: Int, end: Int, keys: [[UInt8]]) -> Int {
        guard end > start else { return 0 }
        var total = 0
        buffer.withUnsafeBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return }
            var idx = start
            while idx < end {
                guard let hit = memchr(base.advanced(by: idx), Int32(colonByte), end - idx) else {
                    break
                }
                let colonIdx = base.distance(to: hit.assumingMemoryBound(to: UInt8.self))
                let digitStart = colonIdx + 1
                if digitStart < end {
                    let firstDigit = base[digitStart]
                    if firstDigit >= 0x30 && firstDigit <= 0x39 {
                        var matchedKey = false
                        for key in keys {
                            let prefixLen = key.count - 1 // excluding trailing ':'
                            guard colonIdx >= prefixLen else { continue }
                            let keyStart = colonIdx - prefixLen
                            if matchesBytes(base.advanced(by: keyStart), key: key, count: prefixLen) {
                                matchedKey = true
                                break
                            }
                        }
                        if matchedKey {
                            var value = 0
                            var cursor = digitStart
                            while cursor < end {
                                let b = base[cursor]
                                guard b >= 0x30 && b <= 0x39 else { break }
                                let (mul, overflow1) = value.multipliedReportingOverflow(by: 10)
                                let (sum, overflow2) = mul.addingReportingOverflow(Int(b - 0x30))
                                if !overflow1 && !overflow2 {
                                    value = sum
                                }
                                cursor += 1
                            }
                            total = total &+ value
                            idx = cursor
                            continue
                        }
                    }
                }
                idx = digitStart
            }
        }
        return total
    }

    @inline(__always)
    private static func matchesBytes(_ ptr: UnsafePointer<UInt8>, key: [UInt8], count: Int) -> Bool {
        for i in 0..<count {
            if ptr[i] != key[i] { return false }
        }
        return true
    }

    // MARK: - Codex tail scanner

    private static let codexAnchor = Array("\"total_token_usage\":{".utf8)
    private static let codexInputPrefix = Array("\"input_tokens\":".utf8)
    private static let codexCachedPrefix = Array(",\"cached_input_tokens\":".utf8)
    private static let codexTotalKey = Array("\"total_tokens\":".utf8)

    static func scanCodexTokens(filePath: String) -> Int {
        guard let fh = FileHandle(forReadingAtPath: filePath) else { return 0 }
        defer { try? fh.close() }
        let fileSize = (try? fh.seekToEnd()) ?? 0
        guard fileSize > 0 else { return 0 }

        for tailBytes: UInt64 in [1 << 20, 16 << 20] {
            let offset = fileSize > tailBytes ? fileSize - tailBytes : 0
            do {
                try fh.seek(toOffset: offset)
                let data = try fh.readToEnd() ?? Data()
                if let tokens = parseLastCodexUsage(in: data) {
                    return tokens
                }
            } catch {
                return 0
            }
            if offset == 0 { break }
        }
        return 0
    }

    static func parseLastCodexUsage(in data: Data) -> Int? {
        guard !data.isEmpty else { return nil }
        let anchorData = Data(codexAnchor)
        var searchEnd = data.endIndex
        while searchEnd > data.startIndex {
            guard let range = data.range(of: anchorData, options: .backwards, in: data.startIndex..<searchEnd) else {
                return nil
            }
            if let value = data.withUnsafeBytes({ raw -> Int? in
                guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return nil }
                let count = raw.count
                var cursor = range.upperBound

                // Must match: "input_tokens":(\d+),"cached_input_tokens":(\d+)
                guard cursor + codexInputPrefix.count < count,
                      matchesBytes(base.advanced(by: cursor), key: codexInputPrefix, count: codexInputPrefix.count) else {
                    return nil
                }
                cursor += codexInputPrefix.count
                guard let (_, afterInput) = parseDigits(base, from: cursor, end: count) else { return nil }
                cursor = afterInput

                guard cursor + codexCachedPrefix.count < count,
                      matchesBytes(base.advanced(by: cursor), key: codexCachedPrefix, count: codexCachedPrefix.count) else {
                    return nil
                }
                cursor += codexCachedPrefix.count
                guard let (cachedIn, afterCached) = parseDigits(base, from: cursor, end: count) else { return nil }
                cursor = afterCached

                // Search up to closing '}' for "total_tokens":(\d+)
                let keyLen = codexTotalKey.count
                while cursor < count {
                    let b = base[cursor]
                    if b == closeBraceByte { return nil }
                    if b == 0x22 && cursor + keyLen < count,
                       matchesBytes(base.advanced(by: cursor), key: codexTotalKey, count: keyLen) {
                        if let (total, _) = parseDigits(base, from: cursor + keyLen, end: count) {
                            return max(0, total - cachedIn)
                        }
                    }
                    cursor += 1
                }
                return nil
            }) {
                return value
            }
            searchEnd = range.lowerBound
        }
        return nil
    }

    @inline(__always)
    private static func parseDigits(_ base: UnsafePointer<UInt8>, from start: Int, end: Int) -> (Int, Int)? {
        var cursor = start
        var value = 0
        var hasDigits = false
        while cursor < end {
            let b = base[cursor]
            guard b >= 0x30 && b <= 0x39 else { break }
            hasDigits = true
            let (mul, o1) = value.multipliedReportingOverflow(by: 10)
            let (sum, o2) = mul.addingReportingOverflow(Int(b - 0x30))
            if !o1 && !o2 { value = sum }
            cursor += 1
        }
        return hasDigits ? (value, cursor) : nil
    }
}

/// Privacy-preserving persistent index of scanned log files.
/// Keys are SHA-256 digests of file paths; only numeric metadata is stored.
final class ScanIndexStore {
    struct Entry: Codable, Equatable {
        var inode: UInt64
        var fileSize: UInt64
        var mtimeSec: Double
        var committedOffset: UInt64
        var committedTokens: Int
        var totalTokens: Int
    }

    static var defaultURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("PawHerd", isDirectory: true)
            .appendingPathComponent("scan-index-v1.json")
    }

    private let indexURL: URL?
    private var entries: [String: Entry] = [:]
    private var touchedKeys = Set<String>()
    private var dirty = false

    init(indexURL: URL? = ScanIndexStore.defaultURL) {
        self.indexURL = indexURL
        load()
    }

    func beginPass() {
        touchedKeys.removeAll(keepingCapacity: true)
    }

    func finishPassAndSave() {
        let staleKeys = entries.keys.filter { !touchedKeys.contains($0) }
        if !staleKeys.isEmpty {
            for k in staleKeys { entries.removeValue(forKey: k) }
            dirty = true
        }
        saveIfNeeded()
    }

    func entry(forHashedKey key: String) -> Entry? {
        touchedKeys.insert(key)
        return entries[key]
    }

    func setEntry(_ entry: Entry, forHashedKey key: String) {
        touchedKeys.insert(key)
        if entries[key] != entry {
            entries[key] = entry
            dirty = true
        }
    }

    func saveIfNeeded() {
        guard dirty, let indexURL else { return }
        dirty = false
        let dir = indexURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }

    static func hashKey(for path: String) -> String {
        let digest = SHA256.hash(data: Data(path.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func load() {
        guard let indexURL, let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([String: Entry].self, from: data) else {
            return
        }
        entries = decoded
    }
}

/// Watches existing local Agent session roots via CoreServices FSEvents (strictly read-only).
final class AgentDirectoryWatcher {
    private let queue = DispatchQueue(label: "pawherd.fsevents", qos: .utility)
    private let onChange: ([String]) -> Void
    private var stream: FSEventStreamRef?
    private var debounceWork: DispatchWorkItem?
    private var watchedPaths: [String] = []
    private var pendingPaths: Set<String> = []

    init(roots: [String], onChange: @escaping ([String]) -> Void) {
        self.onChange = onChange
        restart(watching: roots)
    }

    deinit {
        stop()
    }

    func restart(watching roots: [String]) {
        let fm = FileManager.default
        let existing = roots.filter { fm.fileExists(atPath: $0) }.sorted()
        guard existing != watchedPaths || stream == nil else { return }
        stop()
        watchedPaths = existing
        guard !existing.isEmpty else { return }

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes)
        guard let created = FSEventStreamCreate(
            kCFAllocatorDefault,
            { _, info, numEvents, eventPathsPtr, _, _ in
                guard let info else { return }
                let watcher = Unmanaged<AgentDirectoryWatcher>.fromOpaque(info).takeUnretainedValue()
                let paths = Unmanaged<CFArray>.fromOpaque(eventPathsPtr).takeUnretainedValue() as? [String] ?? []
                if numEvents > 0, !paths.isEmpty {
                    watcher.scheduleDebounce(paths: paths)
                } else {
                    watcher.scheduleDebounce(paths: watcher.watchedPaths)
                }
            },
            &context,
            existing as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            4.0,
            flags
        ) else {
            return
        }
        stream = created
        FSEventStreamSetDispatchQueue(created, queue)
        FSEventStreamStart(created)
    }

    func stop() {
        debounceWork?.cancel()
        debounceWork = nil
        pendingPaths.removeAll(keepingCapacity: true)
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            self.stream = nil
        }
    }

    private func scheduleDebounce(paths: [String]) {
        for p in paths { pendingPaths.insert(p) }
        debounceWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let changed = Array(self.pendingPaths)
            self.pendingPaths.removeAll(keepingCapacity: true)
            self.onChange(changed)
        }
        debounceWork = work
        queue.asyncAfter(deadline: .now() + 3.0, execute: work)
    }
}
