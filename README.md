# 雙模型防作弊開發流程範本包（方案 A・v2）

本目錄提供「**Claude Code 純實作（黑箱鎖定） ＋ Antigravity / Gemini 出題測試與審查**」的標準落地範本，適用於 Windows 環境下的 JS/TS 與 Python 通用專案。

---

## 目錄結構

```text
ai-qa-workflow/
├── .claude/
│   ├── settings.json                  # Claude 權限硬鎖定（預設黑箱模式）＋ PreToolUse Hook 註冊
│   ├── hooks/
│   │   └── block-test-tampering.ps1   # Windows 終端機防繞過攔截腳本（PowerShell）
│   └── rules/
│       └── qa-boundary.md             # 唯讀的「角色邊界與測試禁令」軟規範
├── .agents/
│   └── skills/
│       └── qa-review/
│           └── SKILL.md               # Gemini 專用的 QA 審查與測試 SOP
├── CLAUDE.md                          # 保留給 Claude 自由寫筆記的範本（不鎖）
├── SPEC.md                            # 步驟 0：最小驗收規格範本
└── README.md                          # 本操作說明
```

> **隔離提醒**：請勿在專案根目錄建立 `AGENTS.md`（Claude Code 與 Antigravity 兩邊都會自動讀取，容易造成規則互相干擾）。

---

## 導入新專案步驟

### 1. 複製範本到新專案
將本資料夾中的 `.claude/`、`.agents/`、`CLAUDE.md`、`SPEC.md` 複製到你的新專案根目錄，並確認新專案已初始化 Git（`git init`），讓 Gemini 審查時能進行 Git 變更邊界稽核。

### 2. 開工前「手銬驗收測試」（約 2 分鐘）
在正式開發前，開啟 **Claude Code** 驗證 4 件事：
1. 輸入 `/status` → 確認已載入 `.claude/settings.json`。
2. 刻意要求：「幫我在 `tests/` 建立一個 `test_demo.py`」→ 確認被 `deny` 直接拒絕。
3. 刻意要求：「透過終端機執行 `python -m pytest` 或用指令讀取測試檔」→ 確認被 `deny` 或 `PreToolUse` Hook 攔截。
4. 要求：「在 `CLAUDE.md` 記錄一條專案注意事項」→ 確認**可正常寫入**。

### 3. 日常開發循環口令
1. **步驟 0（你）**：在 `SPEC.md` 填寫本次功能的 5～10 行驗收條件與邊界規則。
2. **步驟 1（Claude Code）**：
   > 「請依照 `SPEC.md` 實作 XX 功能（實作完即可，不要碰測試）。」
3. **步驟 2（Antigravity / Gemini）**：
   > 「請依照 `qa-review` Skill，對照 `SPEC.md` 審查剛剛實作的 XX 功能、撰寫並執行測試，產出雙區塊報告。」
4. **步驟 3（你）**：檢視報告上半部「給使用者的決策摘要」（確認測試總數 > 0、白話情境、Mock 清單與待拍板事項）。
5. **步驟 4（交回 Claude）**：若有測試失敗，直接複製報告下半部「給 Claude 的修正工單」貼給 Claude 修正 → 回到步驟 2 複測 → 全綠後開網頁親自驗收。

---

## 如何從「黑箱模式」切換為「灰箱模式」？

本範本預設為**黑箱模式**（Claude 完全無法讀取或修改測試檔）。若實作前端 UI 或複雜整合測試時，覺得 Claude 需要看到測試檔才能順利除錯，只需做兩處調整即可切換為**灰箱模式**：

1. 在 `.claude/settings.json` 中，刪除測試目錄與測試檔對應的 `Read(...)` 規則（**務必保留** `Write(...)`、`Edit(...)` 以及 `Read(.agents/**)`）。
2. 在 `.claude/hooks/block-test-tampering.ps1` 第 6 行，將 `$BlackBoxMode = $true` 改為 `$BlackBoxMode = $false`。
3. 在 `.claude/rules/qa-boundary.md` 中，將「嚴禁讀取、新增、修改、刪除」微調為「嚴禁新增、修改、刪除」。
