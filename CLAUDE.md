# 專案開發筆記（CLAUDE.md）

> 此檔案保持可寫，專門供 Claude Code 記錄本專案的架構摘要、環境注意事項與踩雷紀錄。  
> 角色邊界與測試禁令已獨立存放在唯讀規則檔 `.claude/rules/qa-boundary.md`，請勿更動權限設定。

## 專案概述
- **專案名稱**：（導入新專案後填寫）
- **技術棧**：（例如：TypeScript + Vue / React / Node.js / Python FastAPI）
- **最小驗收規格位置**：`SPEC.md`

## 常用開發指令（非測試類）
- 安裝相依：（例如 `pnpm install` / `uv sync`）
- 啟動開發伺服器：（例如 `pnpm dev` / `uvicorn app.main:app --reload`）
- 建置或型別檢查：（例如 `pnpm build`）

## 專案注意事項與決策紀錄
- （在此累積記錄開發過程中需要注意的架構慣例與避坑事項）
