# workflow-marketing — Tiến độ & Kết quả

> Lần cập nhật gần nhất: 2026-07-10
> Tổng: **8 pass / 0 fail / 0 skip / 11 pending** (19 task)

## 1. Tiến độ qua các lần làm

| Lần | Pass | Fail | Skip | Pending | Thay đổi chính |
|---|---|---|---|---|---|
| Baseline (2026-07-10) | 0 | 0 | 0 | 19 | PLAN.md chốt xong, chia task |
| Iter 1 (2026-07-10) | 8 | 0 | 0 | 11 | Xong toàn bộ nhóm A: Postgres+pgvector chạy, n8n chuyển sang Postgres (healthz OK), schema+seed đã nạp (3 projects), prompts + backup + docs |
| Iter 2 (2026-07-11) | 8 | 0 | 0 | 11 | Dựng khung 5 workflow nhóm C và import vào n8n thành công (list:workflow xác nhận). Chưa tính Pass vì chưa test runtime — cần credential nhóm B |
| Iter 3 (2026-07-11) | 8 | 0 | 0 | 11 | Gắn id cố định vào JSON (import = update, không trùng — đã verify); WF0 thêm nhánh embedding Gemini 768-dim → project_chunks (xoá TODO embedding); viết docs/SETUP-CREDENTIALS.md hướng dẫn nhóm B; cập nhật CLAUDE.md |
| Mục tiêu MVP | ≥ 16 | 0 | ≤ 3 | 0 | P1 + WF0 chạy end-to-end, P2 chạy với tester |

## 2. Trạng thái từng task

### Nhóm A — Hạ tầng (Claude làm được ngay)

| # | Tên task | Mô tả ngắn | Trạng thái |
|---|---|---|---|
| A1 | Thêm Postgres + pgvector vào compose | Container Postgres dùng chung: database `n8n` (cho n8n) và `marketing` (dữ liệu dự án). | Pass |
| A2 | Chuyển n8n sang Postgres | Cấu hình env `DB_TYPE=postgresdb` để n8n bỏ SQLite. Đã verify healthz 200. | Pass |
| A3 | Thêm cloudflared tunnel vào compose | Service đã thêm (profile `tunnel`). Kích hoạt cần token từ B4. | Pass — chờ B4 để kích hoạt |
| A4 | Viết migration SQL schema | `db/migrations/001-schema.sql` — đã chạy thành công trên DB `marketing`. | Pass |
| A5 | Viết seed demo | `db/seed-demo.sql` — 3 dự án hư cấu đã nạp (2 approved, 1 draft để test cơ chế duyệt). | Pass |
| A6 | Script backup Postgres | `scripts/backup.ps1` — dump 2 DB, giữ 7 bản. Chưa đăng ký Task Scheduler (owner quyết định). | Pass |
| A7 | Viết prompts/ | `p1-writer.md`, `p2-agent.md` (guardrail đầy đủ theo PLAN §4), `wf0-extract.md`. | Pass |
| A8 | Cập nhật README + CLAUDE.md | Đã phản ánh kiến trúc Postgres/tunnel/prompts/db + lệnh vận hành. | Pass |

### Nhóm B — Tài khoản & credential (owner phải tự làm, Claude hướng dẫn)

| # | Tên task | Mô tả ngắn | Trạng thái |
|---|---|---|---|
| B1 | Tạo Telegram bot | Qua @BotFather, lấy bot token, nhập credential vào n8n. | Pending |
| B2 | Lấy Anthropic + Gemini API key | console.anthropic.com và aistudio.google.com, nhập credential vào n8n. | Pending |
| B3 | Cấu hình Facebook app | Cấp quyền pages_*, lấy long-lived page token, subscribe webhook `feed` + `messages` trỏ về tunnel. | Pending |
| B4 | Tạo Cloudflare tunnel token | Cần cho A3 — tài khoản Cloudflare miễn phí. | Pending |

### Nhóm C — Workflows n8n

| # | Tên task | Mô tả ngắn | Trạng thái |
|---|---|---|---|
| C1 | `error-handler` | Error workflow chung: bắt lỗi mọi workflow → báo Telegram. | Pending — khung đã import vào n8n, logic đủ; chờ credential Telegram (B1) để test |
| C2 | `wf0-data-ingest` | Dán URL dự án → scrape → Haiku trích xuất → owner duyệt Telegram → ghi DB + embedding Gemini. | Pending — khung đã import (đã có nhánh embedding); còn TODO: tải ảnh; chờ B1/B2 để test |
| C3–C5 | `p1-post-pipeline` (gộp draft+approve+publish) | Form yêu cầu → dữ liệu approved → Opus soạn → duyệt Telegram → đăng/reject. | Pending — khung đã import; còn TODO: đính ảnh, vòng soạn lại khi reject; chờ B1/B2/B3 để test |
| C6 | `p2-page-agent` | Webhook comment/Messenger → Sonnet trả lời theo guardrail; câu khó → báo owner. | Pending — khung đã import; RAG tạm thay bằng truyền toàn bộ projects approved; chờ B1–B4 để test |
| C7 | `monitor-stuck-posts` | Schedule 08:00 quét bài kẹt (`approved` >24h chưa đăng, `pending_approval` >48h). | Pending — khung đã import, logic đủ; chờ credential Postgres+Telegram để test |

### Nhóm D — Phát hành

| # | Tên task | Mô tả ngắn | Trạng thái |
|---|---|---|---|
| D1 | Export + sanitize + commit đầu tiên | Export workflow JSON, kiểm checklist secret, commit toàn bộ lên git. | Pending |
| D2 | Meta App Review cho P2 | Xin Advanced Access để agent phục vụ khách thật (video demo + mô tả). | **Blocked** — cần C6 chạy ổn với tester trước |

## 3. Phân tích lỗi (gom theo root cause)

*(chưa có — sẽ cập nhật khi thực thi)*

## 4. Việc cần làm tiếp

| Ưu tiên | Việc | Tác dụng |
|---|---|---|
| P0 | Nhóm A (A1–A8) | Nền cho mọi workflow; Claude làm được ngay không cần chờ |
| P1 | Nhóm B (owner) | Mở khoá toàn bộ nhóm C |
| P2 | C1 → C2 → C3/C4/C5 → C7 | Pipeline P1 end-to-end (giá trị thấy được sớm nhất) |
| P3 | C6 → D2 | P2 cần App Review nên để sau khi P1 chạy ổn |
