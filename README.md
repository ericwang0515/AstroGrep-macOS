# AstroGrep for macOS

以原生 SwiftUI 重寫的 macOS 版 **AstroGrep**（原本是 Windows 上的圖形化 grep 工具）。
介面依照原版截圖復刻：左側橘色標題搜尋面板、右側結果清單＋預覽、底部統計狀態列，
以及 Exclusions／Options／Print／About 對話框；App 圖示也沿用原版的橘色望遠鏡圖示。

- 僅支援 **Apple Silicon（arm64）**
- 需要 **macOS 14 以上**
- 無第三方套件依賴

[![☕ Buy me a coffee](https://img.shields.io/badge/%E2%98%95%20Buy%20me%20a%20coffee-PayPal-00457C?logo=paypal&logoColor=white)](https://paypal.me/ericwang0515)

![主視窗](docs/screenshot.png)

> **English summary** — AstroGrep for macOS is a native SwiftUI reimplementation of the Windows grep utility [AstroGrep](https://astrogrep.sourceforge.net/). It reproduces the original interface (search panel, results list, preview pane, Exclusions/Options/Print/About dialogs, orange binoculars icon) and adds macOS conveniences such as editor integration at a specific line, Word Wrap with horizontal scrolling, and configurable exclusions. Apple Silicon (arm64) only, macOS 14 or later. Licensed under GPL-3.0. Reimplementation by ericwang0515@gmail.com. Support the project: [☕ Buy me a coffee](https://paypal.me/ericwang0515) via PayPal.

## 安裝（從 GitHub Releases）

1. 到 [Releases](https://github.com/ericwang0515/AstroGrep-macOS/releases) 下載最新版的 `AstroGrep-<version>-arm64.zip`
2. 解壓縮後把 `AstroGrep.app` 拖進 `/Applications`
3. 第一次開啟時，由於 App 是 ad-hoc 簽章、未經 Apple 公證，macOS 會阻擋。請到「系統設定 → 隱私權與安全性」按「仍要開啟」，或先執行：

```bash
xattr -dr com.apple.quarantine /Applications/AstroGrep.app
```

需求：Apple Silicon（arm64）、macOS 14 以上（不支援 Intel Mac）。

## 介面與功能

### 左側搜尋面板（AstroGrep Search）

- **Search Path**：可輸入或下拉最近使用的路徑，右側資料夾按鈕可瀏覽選擇，也可把資料夾拖進欄位
- **File Types**：可輸入 `*.swift;*.md` 等樣式（`*.*` 代表所有檔案），下拉可選檔案類型群組或開啟管理視窗
- **Search Text**：可輸入搜尋字串，下拉可選最近使用過的搜尋字串
- **Search／Cancel**：Search 右側箭頭提供 Clear Results、清除最近記錄；搜尋中可按 Cancel 中止

### Search Options

- **Regular Expressions**：正規表示式（ICU 語法）
- **Case Sensitive**、**Whole Word**
- **Search Subfolders**：遞迴子資料夾
- **Show File Names Only**：只列出符合的檔名，不產生預覽內容（速度較快，右側只顯示清單）
- **Negation**：列出「不含」搜尋字串的檔案（預覽顯示檔案開頭內容）
- **Show all results after search**：勾選時等搜尋結束才一次顯示全部結果；取消則即時顯示
- **Context Lines**：符合行前後顯示的上下文行數
- **Exclusions**：開啟排除規則視窗

### 結果清單與預覽

- 清單欄位：Name、Located In、File Extension、Date Modified、Size、Count；點欄位標題可排序
- **拖曳欄寬**：拖曳標頭分隔線可左右調整欄寬（滑鼠移上去會顯示左右調整游標與提示線），調整後的寬度會記住；在分隔線上雙擊可把相鄰欄位重設為預設寬度；Located In 會自動吸收剩餘空間
- 依副檔名顯示不同小圖示（swift／xml／json／html／docx／csv／圖片…）
- 選取檔案後下方預覽：粗體等寬路徑、灰色行號與上下文行、符合行黑色粗體、符合文字橘底白字
- **開啟檔案**：
  - **右上結果清單**：單擊選取、**雙擊**以編輯器開啟並跳到第一個符合行；右鍵也有 Open with Default Program／Open in Editor／Show in Finder／Copy Path／Copy Matching Lines／Export Results
  - **右下預覽區**：**雙擊任一行**即以編輯器開啟該檔案並跳到**該行行號**（上下文行也可）；右鍵有 Open in Editor／Open with Default Program／Copy Line
  - 也可用 **⌘O（Search ▸ Open Selected File）** 開啟目前選取的結果；未設定編輯器時一律以系統預設程式開啟
  - 編輯器指令範本會先拆成參數、代入 `{file}`／`{line}`／`{dir}` 後再逐個參數加 shell 引號（例如 `code -g "{file}:{line}"` → `code -g '/path/file:42'`），路徑含空白或單引號也不會多出引號
  - 編輯器指令執行失敗時（例如 CLI 未安裝而出現 `command not found`）會跳出提示顯示 shell 錯誤訊息，並提供「Open with Default App」按鈕可改用預設程式開啟，不再無聲失敗
- ⌘G／⇧⌘G：在目前檔案的符合行之間跳轉並捲動到該行
- **Word Wrap**：View ▸ Word Wrap（⌥⌘W）可即時切換預覽長行是否自動換行（與 Options ▸ Results 的「Wrap long lines in preview」是同一個設定）；View ▸ Show Line Numbers 可切換行號
  - 關閉 Word Wrap 時長行不截斷，預覽區可**水平捲動**檢視完整內容；開啟時自動折行，只垂直捲動

### 狀態列

- 左側狀態：Ready／Searching...／Search Finished／Search Cancelled／Search Failed
- 右側統計格：Total（已掃描檔案）、File（符合檔案）、Exclusions（被排除規則或解碼略過的數量，黃底）、Error（無法讀取，紅底）

### Exclusions 視窗

![Exclusions](docs/screenshot-exclusions.png)

- 表格欄位：Enabled／Category／Type／Value／Options，點 Enabled 標頭可全部啟用或停用
- 預設清單與原版相同：排除 `.msi .sys .ppt .gif .jpg .jpeg .png .bmp .class .chm` 與 `.git .hg .svn .cvs .metadata .settings` 資料夾；另有停用中的 Size、Is Binary、Date Modified、Is ReadOnly、Extension `.zip` 規則
- **Add…／Edit…／Delete／Restore Defaults／OK／Cancel**
  - Category：File／Directory
  - Type：Extension、Name、Size、Is Binary、Date Modified、Is ReadOnly
  - Options：Equals／Greater Than
  - Size 支援 `1 KB`、`2.5 MB`、`1024` 等寫法；Date Modified 支援 `2/11/2010 4:08:51 PM`、`2026-12-29 17:00` 等格式

### Options 視窗（Tools ▸ Options…，⌘,）

![Options](docs/screenshot-options.png)

- **General**：最近使用路徑的保存數量、離開時保存搜尋選項、搜尋有排除或錯誤時顯示提示
- **File Encoding**：預設編碼（Auto Detect、UTF-8、UTF-16、Big5、GB18030、Shift-JIS、EUC-KR、Windows-1252、ISO-8859-1）
- **Text Editors**：編輯器指令範本（`{file}`、`{line}`、`{dir}`），可套用 VS Code／Cursor／Sublime Text／Zed／MacVim／TextEdit
- **Results**：預覽是否顯示行號、是否自動換行（Word Wrap，也可從 View 選單或 ⌥⌘W 切換）
- **Plugins**：目前無外掛（PDF／Office 等規劃於日後版本）

### Print 對話框（⌘P）

![Print](docs/screenshot-print.png)

- 輸出類型：All（全部結果）、Selected Items（目前選取的檔案）、File List（只列檔案路徑）
- Print 開啟 macOS 列印面板；Page Setup 開啟頁面設定

### About 視窗（AstroGrep ▸ About AstroGrep）

![About](docs/screenshot-about.png)

包含原版風格的橘色望遠鏡標誌、版本資訊、macOS 復刻者署名（`ericwang0515@gmail.com`，可點擊開啟郵件程式）與 AstroGrep Home Page／GNU License 連結。

## 操作方式

| 動作 | 快捷鍵 |
| --- | --- |
| 開始搜尋 | ⌘↩ |
| 停止搜尋 | ⌘. |
| 開啟選取的檔案（編輯器／預設程式） | ⌘O（或雙擊結果） |
| Word Wrap 切換 | ⌥⌘W（View ▸ Word Wrap） |
| 下一個／上一個符合 | ⌘G／⇧⌘G |
| 列印 | ⌘P |
| Options | ⌘, |

- 在 Search Path 或 Search Text 欄按 Enter 也會開始搜尋
- 視窗標題會顯示「搜尋路徑 - AstroGrep」

## 建置與執行

需求：Xcode 16 以上（Swift 6 工具鏈）、macOS 14 以上、Apple Silicon。

```bash
./scripts/package.sh        # 編譯 release，產生 dist/AstroGrep.app 與 dist/AstroGrep-0.1.1-arm64.zip
open dist/AstroGrep.app
./scripts/test.sh           # 執行單元測試（58 個）
```

> 打包好的 `AstroGrep.app` 是 ad-hoc 簽章、未經公證。專案放在 SMB 網路磁碟上時，直接雙擊會由系統以 App Translocation 從隨機唯讀路徑執行（功能正常，但每次路徑不同）；
> 想正常安裝請把 `dist/AstroGrep-0.1.1-arm64.zip` 解壓到本機後，將 `AstroGrep.app` 拖進 `/Applications`。
> 若第一次開啟被 Gatekeeper 阻擋，請到「系統設定 → 隱私權與安全性」按「仍要打開」，或先執行 `xattr -dr com.apple.quarantine /Applications/AstroGrep.app`。

> **為什麼腳本都帶 `--disable-index-store` 與 `--scratch-path`？**
> 本專案目前放在 SMB 網路磁碟上，SwiftPM 的 index store 與 codesign 在 SMB 上會因 xattr 而失敗，
> 所以建置產物改放在本機暫存資料夾（預設 `$TMPDIR/AstroGrepBuild`，可用 `ASTROGREP_SCRATCH` 覆寫），
> 打包腳本也會先在本機組裝、簽章後再複製到 `dist/`。
> 若搬到本機磁碟，直接 `swift build`、`swift test` 即可。

### 開發執行

```bash
SCRATCH="${ASTROGREP_SCRATCH:-${TMPDIR:-/tmp}/AstroGrepBuild}"
swift run --disable-index-store --scratch-path "$SCRATCH" AstroGrep
```

### 開發用煙霧測試

不開視窗、直接以真實 UI 執行一次搜尋，把畫面快照與匯出結果寫到檔案（不會寫入真實設定）：

```bash
SCRATCH="${ASTROGREP_SCRATCH:-${TMPDIR:-/tmp}/AstroGrepBuild}"
ASTROGREP_NO_SAVE=1 ASTROGREP_SMOKE_DIR=/path/to/sample ASTROGREP_SMOKE_PATTERN=test \
ASTROGREP_SMOKE_OUT="$TMPDIR/smoke.png" "$SCRATCH/debug/AstroGrep"
```

- 輸出：`smoke.png`、`smoke.csv`、`smoke.html`、`smoke.txt`
- `ASTROGREP_SMOKE_FLAGS=namesonly,negation,regex,nobuffer,wholeword,casesensitive,nowrap,nolinenumbers`：以不同搜尋選項截圖
- `ASTROGREP_SMOKE_SELECT=long_line.txt`：指定要選取預覽的檔名
- `ASTROGREP_SMOKE_COLUMNS=220,70,150,110,70`：指定結果清單五個固定欄寬（Name、File Extension、Date Modified、Size、Count）
- `ASTROGREP_SMOKE_VIEW=exclusions|options|about|print|groups|ruleeditor`：改抓各對話框的快照
- `ASTROGREP_SMOKE_ACTION=editor-fail|editor-ok|editor-args`：測試編輯器指令失敗提示、成功時不提示，以及參數引號處理（輔助腳本會把實際收到的參數寫到 `ASTROGREP_SMOKE_OUT`）

## 專案結構

```
Package.swift
LICENSE                      GNU General Public License v3.0
Sources/
  AstroGrepCore/            搜尋核心（無 UI 相依，可單元測試）
    SearchOptions.swift     搜尋選項（Regex、否定搜尋、只列檔名、排除條件…）
    Models.swift            結果模型（FileResult、DisplayLine…）
    Matcher.swift           以行為單位的比對器 LineMatcher
    EncodingDetector.swift  編碼偵測與解碼、二進位判斷
    Glob.swift              樣式比對（*、?）與檔案類型正規化（*.* → 全部）
    FileWalker.swift        目錄走訪（排除規則、隱藏檔、套件、大小／日期／唯讀）
    SearchEngine.swift      並行搜尋、上下文合併、否定搜尋、只列檔名、進度與取消
  AstroGrep/                SwiftUI App
    AstroGrepApp.swift      App 進入點、選單（File／View／Search／Tools…）與快捷鍵
    AppModel.swift          中央狀態、搜尋任務、排除規則、匯出／列印／開啟動作
    Persistence.swift       設定模型、排除規則（ExclusionRule）與讀寫
    Views/                  MainView、SearchPanelView、ResultsTableView、PreviewView、StatusBarView、
                            ExclusionsView、OptionsView、PrintDialogView、AboutView、GroupManagerView、
                            WinTheme（原版配色）、WinControls（Windows 風格核取方塊／按鈕／下拉框／數字微調器）
    Utilities/              Exporter、Printer、EditorLauncher、LineHighlighter、Formatters
    SmokeTest.swift         開發用煙霧測試
Tests/AstroGrepCoreTests/   單元測試（58 個）
scripts/
  package.sh                打包 AstroGrep.app 與 zip
  test.sh                   執行測試
  make_icon.swift           以向量重繪原版橘色望遠鏡圖示
```

## 設定檔

`~/Library/Application Support/AstroGrep/settings.json`

包含搜尋欄位、選項、檔案類型群組、排除規則、編輯器指令、最近使用記錄等。
「Save search options on exit.」取消勾選時，下次啟動不會還原搜尋欄位（排除規則等一般設定仍會保存）。

## 已知限制

- 僅建置 arm64，不支援 Intel Mac
- 介面固定為淺色外觀（與原版截圖一致），不跟隨系統深色模式
- 正規表示式使用 ICU（NSRegularExpression），與 .NET 正規表示式有少數語法差異
- 無 BOM 的 UTF-16 偵測只支援以 ASCII 為主的文字（依 NUL 位元組分布判斷）
- 編碼自動偵測為啟發式，遇到少見編碼請在 Options ▸ File Encoding 手動指定
- PDF、Word、Excel、媒體標籤等外掛尚未實作
- 原版 Windows 專屬功能（右鍵選單整合、桌面／開始功能表捷徑、多語系介面）未實作
- 原版預設排除清單不含 `node_modules`；需要時請在 Exclusions 自行新增 Directory／Name `node_modules`

## ☕ 贊助

如果這個工具對你有幫助，歡迎 [☕ Buy me a coffee](https://paypal.me/ericwang0515) via PayPal。

## 授權與致謝

- 本專案以 **GNU General Public License v3.0** 釋出，全文見 [LICENSE](LICENSE)。
- 原版 AstroGrep 由 Theodore Ward 與 Curtis Beard 開發，採 GNU General Public License v3；本專案為 macOS 版乾淨室重寫，未使用原版程式碼，但介面設計、預設排除清單與 App 圖示皆沿用原版。
- macOS 復刻：ericwang0515@gmail.com
- AstroGrep Home Page：<https://astrogrep.sourceforge.net/>
