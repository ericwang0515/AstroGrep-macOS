import Foundation

/// 搜尋引擎：走訪檔案、並行比對、產生結果與進度
public struct SearchEngine: Sendable {
    public init() {}

    /// 單一檔案的處理結果（內部使用）
    private enum FileOutcome: Sendable {
        case result(FileResult)
        case noMatch
        case skipped
        case unreadable
        case cancelled
    }

    /// 執行搜尋。`onResult` 與 `onProgress` 會在引擎的背景任務中被依序呼叫，
    /// 呼叫端可自行切回主執行緒更新 UI。
    /// - Returns: 搜尋摘要（含錯誤訊息，若有）
    public func run(
        options: SearchOptions,
        onResult: @escaping @Sendable (FileResult) async -> Void,
        onProgress: @escaping @Sendable (SearchProgress) async -> Void
    ) async -> SearchSummary {
        let start = Date()
        var summary = SearchSummary()

        // 驗證資料夾
        let expandedPath = (options.path as NSString).expandingTildeInPath
        var isDirectory: ObjCBool = false
        guard !expandedPath.isEmpty,
              FileManager.default.fileExists(atPath: expandedPath, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            summary.errorMessage = "找不到資料夾：\(options.path)"
            summary.elapsed = Date().timeIntervalSince(start)
            return summary
        }
        guard !options.pattern.isEmpty else {
            summary.errorMessage = "請輸入搜尋字串。"
            summary.elapsed = Date().timeIntervalSince(start)
            return summary
        }

        // 建立比對器（正規表示式無效時在這裡就失敗）
        let matcher: LineMatcher
        do {
            matcher = try LineMatcher(pattern: options.pattern, useRegex: options.useRegex,
                                      caseSensitive: options.caseSensitive, wholeWord: options.wholeWord)
        } catch {
            summary.errorMessage = "正規表示式無效：\(error.localizedDescription)"
            summary.elapsed = Date().timeIntervalSince(start)
            return summary
        }

        var resolved = options
        resolved.path = expandedPath
        let walk = FileWalker.collectWithStats(options: resolved)
        let files = walk.entries
        summary.totalFiles = files.count
        summary.excludedItems = walk.excludedCount

        var progress = SearchProgress()
        progress.total = files.count
        await onProgress(progress)

        // 限制同時處理的檔案數，避免一次開啟過多檔案
        let concurrency = max(2, min(8, ProcessInfo.processInfo.activeProcessorCount))
        var nextIndex = 0

        await withTaskGroup(of: FileOutcome.self) { group in
            func addTask(_ index: Int) {
                let entry = files[index]
                group.addTask {
                    Self.searchFile(entry, options: resolved, matcher: matcher)
                }
            }

            while nextIndex < concurrency && nextIndex < files.count {
                addTask(nextIndex)
                nextIndex += 1
            }

            while let outcome = await group.next() {
                if Task.isCancelled {
                    group.cancelAll()
                    summary.cancelled = true
                    break
                }
                summary.scannedFiles += 1
                switch outcome {
                case .result(let fileResult):
                    summary.matchedFiles += 1
                    summary.totalMatches += fileResult.matchCount
                    progress.matchedFiles = summary.matchedFiles
                    progress.totalMatches = summary.totalMatches
                    await onResult(fileResult)
                case .skipped:
                    summary.skippedFiles += 1
                case .unreadable:
                    summary.unreadableFiles += 1
                case .noMatch, .cancelled:
                    break
                }
                progress.scanned = summary.scannedFiles
                await onProgress(progress)

                if Task.isCancelled {
                    group.cancelAll()
                    summary.cancelled = true
                    break
                }
                if nextIndex < files.count {
                    addTask(nextIndex)
                    nextIndex += 1
                }
            }
        }

        summary.elapsed = Date().timeIntervalSince(start)
        return summary
    }

    // MARK: - 單檔搜尋

    private static func searchFile(_ entry: FileEntry, options: SearchOptions, matcher: LineMatcher) -> FileOutcome {
        if Task.isCancelled { return .cancelled }
        guard let data = try? Data(contentsOf: entry.url, options: [.mappedIfSafe]) else {
            return .unreadable
        }
        guard let decoded = EncodingDetector.decode(data: data, preferred: options.encoding, allowBinary: !options.skipBinary) else {
            return .skipped
        }
        if Task.isCancelled { return .cancelled }

        let lines = splitLines(decoded.text)
        let path = entry.url.path
        let fileName = entry.url.lastPathComponent
        let directory = entry.url.deletingLastPathComponent().path

        // 否定搜尋（Negation）：整份檔案都沒有任何一行符合，才算結果
        if options.negate {
            for (index, line) in lines.enumerated() {
                if !matcher.matchRanges(in: line).isEmpty { return .noMatch }
                if index & 0xFF == 0 && Task.isCancelled { return .cancelled }
            }
            // 預覽顯示檔案開頭內容（無高亮），最多 200 行
            let previewCount = min(lines.count, 200)
            let preview: [DisplayLine] = (0..<previewCount).map {
                DisplayLine(lineNumber: $0 + 1, text: lines[$0], isMatch: false, matchRanges: [])
            }
            let negated = FileResult(
                path: path, fileName: fileName, directory: directory,
                size: entry.size, modified: entry.modified,
                matchCount: 0, matchLineNumbers: [], lines: preview,
                encodingName: decoded.encodingName
            )
            return .result(negated)
        }

        var matchIndices: [Int] = []
        var rangesByIndex: [Int: [TextRange]] = [:]

        for (index, line) in lines.enumerated() {
            let ranges = matcher.matchRanges(in: line)
            if !ranges.isEmpty {
                matchIndices.append(index)
                rangesByIndex[index] = ranges
            }
            // 每處理一段就檢查是否被取消
            if index & 0xFF == 0 && Task.isCancelled { return .cancelled }
        }
        guard !matchIndices.isEmpty else { return .noMatch }

        // 只顯示檔名（Show File Names Only）：不產生預覽行，速度較快
        if options.showFileNamesOnly {
            let namesOnly = FileResult(
                path: path, fileName: fileName, directory: directory,
                size: entry.size, modified: entry.modified,
                matchCount: matchIndices.count,
                matchLineNumbers: matchIndices.map { $0 + 1 },
                lines: [], encodingName: decoded.encodingName
            )
            return .result(namesOnly)
        }

        // 依上下文範圍合併重疊區段，產生預覽行（不重複）
        let matchSet = Set(matchIndices)
        let before = max(0, options.contextBefore)
        let after = max(0, options.contextAfter)
        var displayLines: [DisplayLine] = []
        var lastEmitted = -1
        let lineCount = lines.count

        for index in matchIndices {
            let windowStart = max(0, index - before)
            let windowEnd = min(lineCount - 1, index + after)
            let from = max(windowStart, lastEmitted + 1)
            guard from <= windowEnd else { continue }
            for j in from...windowEnd {
                displayLines.append(DisplayLine(
                    lineNumber: j + 1,
                    text: lines[j],
                    isMatch: matchSet.contains(j),
                    matchRanges: rangesByIndex[j] ?? []
                ))
            }
            lastEmitted = windowEnd
        }

        let result = FileResult(
            path: path,
            fileName: fileName,
            directory: directory,
            size: entry.size,
            modified: entry.modified,
            matchCount: matchIndices.count,
            matchLineNumbers: matchIndices.map { $0 + 1 },
            lines: displayLines,
            encodingName: decoded.encodingName
        )
        return .result(result)
    }

    /// 將文字切成行（支援 \r\n、\n、\r；檔案結尾的換行不算額外一行）
    /// 以 Unicode scalar 逐字掃描，避免 Swift 把 "\r\n" 視為單一 grapheme 而漏判。
    static func splitLines(_ text: String) -> [String] {
        guard !text.isEmpty else { return [] }
        var lines: [String] = []
        var current = String.UnicodeScalarView()
        let scalars = text.unicodeScalars
        var i = scalars.startIndex
        while i < scalars.endIndex {
            let scalar = scalars[i]
            if scalar == "\r" || scalar == "\n" {
                // CRLF 視為單一換行
                let next = scalars.index(after: i)
                if scalar == "\r", next < scalars.endIndex, scalars[next] == "\n" {
                    i = next
                }
                lines.append(String(current))
                current.removeAll(keepingCapacity: true)
            } else {
                current.append(scalar)
            }
            i = scalars.index(after: i)
        }
        // 結尾不是換行時，補上最後一行
        if !current.isEmpty || lines.isEmpty {
            lines.append(String(current))
        }
        return lines
    }
}
