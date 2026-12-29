import AppKit
import AstroGrepCore

/// 以編輯器（或系統預設程式）開啟檔案並跳到指定行
@MainActor
enum EditorLauncher {
    /// 常用編輯器指令範本
    static let presets: [(name: String, command: String)] = [
        ("Visual Studio Code", "code -g \"{file}:{line}\""),
        ("Cursor", "cursor -g \"{file}:{line}\""),
        ("Sublime Text", "subl \"{file}:{line}\""),
        ("Zed", "zed \"{file}:{line}\""),
        ("MacVim", "open -a MacVim \"{file}\""),
        ("TextEdit", "open -a TextEdit \"{file}\""),
    ]

    /// 開啟檔案。
    /// - Parameters:
    ///   - template: 編輯器指令範本；留空代表以系統預設程式開啟
    ///   - onFailure: 無法開啟時（找不到指令、指令回傳非 0、沒有可用的預設程式）在主執行緒回呼錯誤訊息
    static func open(result: FileResult, line: Int, template: String, onFailure: @escaping @MainActor (String) -> Void) {
        let url = URL(fileURLWithPath: result.path)
        let command = template.trimmingCharacters(in: .whitespacesAndNewlines)

        // 未設定編輯器：以系統預設程式開啟
        if command.isEmpty {
            if !NSWorkspace.shared.open(url) {
                onFailure("Could not open \"\(result.fileName)\".\nmacOS could not find an application to open this file. Set an editor command in Tools ▸ Options ▸ Text Editors.")
            }
            return
        }

        // 將範本拆成參數、代入變數後再逐個參數加上 shell 引號。
        // 不能直接把 shell 引號塞進 "{file}" 裡，否則會變成 "'/path/file':12" 這種帶引號的錯誤檔名。
        guard let script = script(template: command, filePath: result.path, directory: result.directory, line: line) else {
            onFailure("The editor command is empty.")
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        // 使用登入 shell，讓 PATH（Homebrew、nvm 等）與終端機一致
        process.arguments = ["-lc", script]
        let errorPipe = Pipe()
        process.standardError = errorPipe
        process.standardOutput = Pipe()
        process.standardInput = FileHandle.nullDevice

        // 指令結束後檢查結果：失敗時把 shell 的錯誤訊息回報給使用者，不再無聲無息
        process.terminationHandler = { proc in
            // 先讀完 stderr，避免 pipe 緩衝區不足造成阻塞
            let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let stderr = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard proc.terminationStatus != 0 else { return }
            var detail = stderr.isEmpty ? "The editor command exited with status \(proc.terminationStatus)." : stderr
            // 只保留有用的最後幾行（zsh 有時會多印提示）
            let lines = detail.split(separator: "\n").map(String.init)
            if lines.count > 4 { detail = lines.suffix(4).joined(separator: "\n") }
            let message = """
            Could not open "\(result.fileName)" in the editor.

            \(detail)

            Check the command in Tools ▸ Options ▸ Text Editors, or leave it empty to use the default application.
            """
            Task { @MainActor in
                onFailure(message)
            }
        }

        do {
            try process.run()
        } catch {
            onFailure("Could not run the editor command: \(error.localizedDescription)")
        }
    }

    // MARK: - 指令範本解析

    /// 產生要交給 zsh -lc 執行的命令字串。
    /// 例如 `code -g "{file}:{line}"`、檔案 `/tmp/it's a test.txt`、行號 42
    /// → `'code' '-g' '/tmp/it'\''s a test.txt:42'`
    static func script(template: String, filePath: String, directory: String, line: Int) -> String? {
        let tokens = tokenize(template)
        guard !tokens.isEmpty else { return nil }
        let lineText = String(max(1, line))
        let substituted = tokens.map { token in
            token
                .replacingOccurrences(of: "{file}", with: filePath)
                .replacingOccurrences(of: "{dir}", with: directory)
                .replacingOccurrences(of: "{line}", with: lineText)
        }
        return substituted.map(shellQuote).joined(separator: " ")
    }

    /// 將範本拆成參數：支援單引號、雙引號與反斜線跳脫；引號只用來分組，不會留在參數內容裡。
    static func tokenize(_ template: String) -> [String] {
        let chars = Array(template)
        var tokens: [String] = []
        var current = ""
        var hasToken = false
        var quote: Character?
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if let q = quote {
                if ch == q {
                    quote = nil
                } else if ch == "\\" && q == "\"" && i + 1 < chars.count,
                          ["\"", "\\", "$", "`"].contains(chars[i + 1]) {
                    // 雙引號內只處理 \" \\ \$ \` 這四種跳脫，其餘反斜線保留（例如 printf "%s\n"）
                    current.append(chars[i + 1])
                    i += 1
                    hasToken = true
                } else {
                    current.append(ch)
                    hasToken = true
                }
            } else {
                switch ch {
                case "\\":
                    if i + 1 < chars.count {
                        current.append(chars[i + 1])
                        i += 1
                    } else {
                        current.append("\\")
                    }
                    hasToken = true
                case "\"", "'":
                    quote = ch
                    hasToken = true
                case " ", "\t", "\n", "\r":
                    if hasToken {
                        tokens.append(current)
                        current = ""
                        hasToken = false
                    }
                default:
                    current.append(ch)
                    hasToken = true
                }
            }
            i += 1
        }
        if hasToken { tokens.append(current) }
        return tokens
    }

    /// 以單引號包住單一參數，避免空白、引號與其他特殊字元被 shell 解析
    static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
