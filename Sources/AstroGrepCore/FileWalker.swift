import Foundation

/// 走訪目錄後找到的一個候選檔案
public struct FileEntry: Sendable, Hashable {
    public let url: URL
    public let size: Int64
    public let modified: Date
}

/// 走訪結果：符合的檔案清單，以及被排除規則擋下的項目數（供狀態列 Exclusions 顯示）
public struct WalkResult: Sendable {
    public let entries: [FileEntry]
    public let excludedCount: Int
}

/// 依 SearchOptions 走訪目錄，回傳符合類型與排除規則的檔案清單
public enum FileWalker {
    public static func collect(options: SearchOptions) -> [FileEntry] {
        collectWithStats(options: options).entries
    }

    public static func collectWithStats(options: SearchOptions) -> WalkResult {
        let fm = FileManager.default
        let rootPath = (options.path as NSString).expandingTildeInPath
        let root = URL(fileURLWithPath: rootPath, isDirectory: true)
        guard let rootValues = try? root.resourceValues(forKeys: [.isDirectoryKey]),
              rootValues.isDirectory == true else {
            return WalkResult(entries: [], excludedCount: 0)
        }

        let typePatterns = options.fileTypes.map(Glob.normalizeFileType).filter { !$0.isEmpty }
        let allTypes = typePatterns.isEmpty || typePatterns.contains("*")
        let excludedDirs = options.excludedDirs.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let excludedFiles = options.excludedFiles.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        // 最大檔案大小：一般上限與排除規則的 Size 規則取較嚴格者
        var maxSize = Int64(options.maxFileSize)
        if options.excludedSizeOverBytes > 0 {
            let ruleLimit = Int64(options.excludedSizeOverBytes)
            maxSize = maxSize > 0 ? min(maxSize, ruleLimit) : ruleLimit
        }

        let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey]
        var entries: [FileEntry] = []
        var excludedCount = 0
        // 以堆疊進行深度優先走訪，遇到排除目錄直接剪枝
        var stack: [URL] = [root]

        while let dir = stack.popLast() {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys, options: []) else { continue }
            for item in items {
                let name = item.lastPathComponent
                let hidden = name.hasPrefix(".")
                guard let values = try? item.resourceValues(forKeys: Set(keys)) else { continue }
                if values.isSymbolicLink == true { continue }

                if values.isDirectory == true {
                    // 不進入套件（.app、.rtfd 等）與符號連結
                    if values.isPackage == true { continue }
                    if hidden && !options.includeHidden { continue }
                    if Glob.matchesAny(name, patterns: excludedDirs) {
                        excludedCount += 1
                        continue
                    }
                    if options.recursive { stack.append(item) }
                    continue
                }

                guard values.isRegularFile == true else { continue }
                if hidden && !options.includeHidden { continue }
                if Glob.matchesAny(name, patterns: excludedFiles) {
                    excludedCount += 1
                    continue
                }
                if !allTypes && !Glob.matchesAny(name, patterns: typePatterns) { continue }

                let size = Int64(values.fileSize ?? 0)
                if maxSize > 0 && size > maxSize {
                    excludedCount += 1
                    continue
                }
                let modified = values.contentModificationDate ?? Date()
                // 排除修改時間晚於指定時間的檔案
                if let cutoff = options.excludedModifiedAfter, modified > cutoff {
                    excludedCount += 1
                    continue
                }
                // 排除唯讀（不可寫入）的檔案
                if options.excludeReadOnly && !fm.isWritableFile(atPath: item.path) {
                    excludedCount += 1
                    continue
                }

                entries.append(FileEntry(url: item, size: size, modified: modified))
            }
        }

        // 依路徑排序，讓結果順序穩定
        entries.sort { $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending }
        return WalkResult(entries: entries, excludedCount: excludedCount)
    }
}
