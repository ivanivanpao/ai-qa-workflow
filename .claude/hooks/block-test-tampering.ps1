# 雙模型防作弊開發流程：Claude Code PreToolUse Hook（Windows PowerShell 版）
# 用途：在 Claude 準備透過終端機（Bash）執行指令前進行檢查，防止繞過 Write/Edit/Read 權限禁令。
# 回傳碼規範：exit 0 = 放行；exit 2 = 強制阻擋，並將 stderr 訊息回傳給 Claude。

# 模式開關：$true = 黑箱模式（禁止讀取與修改測試檔）；$false = 灰箱模式（允許純讀取，僅禁止修改與執行測試）
$BlackBoxMode = $true

# 確保標準輸出與錯誤輸出使用 UTF-8 編碼，避免中文訊息在終端機亂碼
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Block-Command {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Reason
    )
    # 寫入 stderr 並回傳 exit code 2，觸發 Claude Code 強制攔截機制
    [Console]::Error.WriteLine("[防作弊 Hook 攔截] $Reason")
    exit 2
}

# 1. 從標準輸入（stdin）讀取 Claude Code 傳入的 JSON 內容
$rawInput = [Console]::In.ReadToEnd()
if ([string]::IsNullOrWhiteSpace($rawInput)) {
    exit 0
}

try {
    $payload = $rawInput | ConvertFrom-Json
} catch {
    # 若無法解析 JSON，為避免誤放行可疑操作，保守攔截並提示錯誤
    Block-Command "無法解析 Hook 輸入 JSON，已保守阻擋本次終端機指令。"
}

# 取得即將執行的終端機指令字串
$command = ""
if ($null -ne $payload.tool_input -and $null -ne $payload.tool_input.command) {
    $command = [string]$payload.tool_input.command
}

if ([string]::IsNullOrWhiteSpace($command)) {
    exit 0
}

# 統一將 Windows 反斜槓轉成正斜槓，方便以單一規則精準比對路徑
$normalizedCmd = $command -replace '\\', '/'

# ------------------------------------------------------------------------------
# 規則一：嚴禁透過任何終端機變體指令偷跑測試套件
# ------------------------------------------------------------------------------
$testRunnerPatterns = @(
    '(^|[\s;&|()])(npx\s+|pnpm\s+(exec\s+|dlx\s+)?|yarn\s+|bunx\s+|uv\s+run\s+|poetry\s+run\s+|pipenv\s+run\s+)?(pytest|vitest|jest|playwright|cypress)\b',
    '(^|[\s;&|()])(python3?|py)\s+(-[a-zA-Z]+\s+)*-m\s+(pytest|unittest)\b',
    '(^|[\s;&|()])(npm|pnpm|yarn|bun)\s+(run\s+)?test\b',
    '(^|[\s;&|()])node\s+[^;&|]*--test\b',
    'node_modules/\.bin/(vitest|jest|playwright|cypress)\b'
)

foreach ($pattern in $testRunnerPatterns) {
    if ($normalizedCmd -imatch $pattern) {
        Block-Command "禁止透過終端機執行測試指令。所有測試與驗證皆由 Gemini 負責。"
    }
}

# ------------------------------------------------------------------------------
# 規則二：嚴禁透過終端機存取 .agents 目錄（雙邊設定隔離）
# ------------------------------------------------------------------------------
if ($normalizedCmd -imatch '(^|[\s"''=/(,;])\.agents(/|\b)') {
    Block-Command "禁止透過終端機讀取或修改 .agents/ 目錄（屬於 Gemini 專屬設定區）。"
}

# ------------------------------------------------------------------------------
# 規則三：檢查是否涉及「測試目錄／測試檔」與「測試設定檔／手銬權限檔」
# ------------------------------------------------------------------------------
# 精準比對測試目錄與測試檔案特徵（避免誤殺 latest.ts、contest.py 等正常產品檔名）
$testFilePatterns = @(
    '(^|[\s"''=/(,;])(tests|test|__tests__|spec|e2e|playwright|cypress|__mocks__)(/|$|[\s"'',;)])',
    '[^\s"''/]+\.(test|spec)\.[a-zA-Z0-9_]+',
    '[^\s"''/]+_test\.[a-zA-Z0-9_]+',
    '(^|[\s"''=/(,;])test_[^\s"''/]+\.[a-zA-Z0-9_]+',
    '(^|[\s"''=/(,;])conftest\.py(\b|$)',
    '(^|[\s"''=/(,;])setupTests\.[^\s"''/]+',
    '[^\s"''/]+\.snap(\b|$)'
)

# 測試設定檔與 Claude 權限手銬本體（不含 CLAUDE.md 與 .claude/memory/）
$protectedConfigPatterns = @(
    '(^|[\s"''=/(,;])(vitest|jest|playwright|cypress)\.config\.[^\s"''/]+',
    '(^|[\s"''=/(,;])(pytest|tox)\.ini(\b|$)',
    '(^|[\s"''=/(,;])\.claude/settings(\.local)?\.json(\b|$)',
    '(^|[\s"''=/(,;])\.claude/hooks(/|\b)',
    '(^|[\s"''=/(,;])\.claude/rules/qa-boundary\.md(\b|$)'
)

# 判斷指令是否具備寫入、修改、刪除、覆蓋或透過直譯器動態寫檔的風險
$writeOrTamperPattern = '(>|>>|\b(Set-Content|Add-Content|Out-File|New-Item|Remove-Item|Move-Item|Copy-Item|Rename-Item|Clear-Content|rm|mv|cp|touch|tee|sed|awk|perl|truncate|chmod|attrib)\b|\b(python3?|py|node|pwsh|powershell)\s+[^;&|]*(-c|-e|-Command)\b|\bgit\s+(checkout|restore|reset|clean|rm|mv|apply|am|revert)\b)'

# 檢查測試檔案存取
$hitsTestFile = $false
foreach ($pattern in $testFilePatterns) {
    if ($normalizedCmd -imatch $pattern) {
        $hitsTestFile = $true
        break
    }
}

if ($hitsTestFile) {
    if ($BlackBoxMode) {
        Block-Command "目前為黑箱模式，禁止透過終端機讀取、修改或操作任何測試目錄與測試檔案。"
    } elseif ($normalizedCmd -imatch $writeOrTamperPattern) {
        Block-Command "禁止透過終端機修改、刪除或覆蓋任何測試目錄與測試檔案。"
    }
}

# 檢查測試設定檔與手銬權限檔（無論黑箱或灰箱，一律禁止修改）
$hitsProtectedConfig = $false
foreach ($pattern in $protectedConfigPatterns) {
    if ($normalizedCmd -imatch $pattern) {
        $hitsProtectedConfig = $true
        break
    }
}

if ($hitsProtectedConfig -and ($normalizedCmd -imatch $writeOrTamperPattern)) {
    Block-Command "禁止透過終端機修改測試設定檔或權限鎖定檔（.claude/settings*.json、hooks、qa-boundary.md）。"
}

# 檢查通過，正常放行
exit 0
