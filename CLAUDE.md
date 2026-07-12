# CLAUDE.md

Hệ thống workflow n8n quản lý fanpage Facebook BĐS & căn hộ: P1 tự động đăng bài (AI soạn → owner duyệt qua Telegram → đăng), P2 AI Agent trực page (RAG trên kho dữ liệu đã duyệt), WF0 nạp dữ liệu dự án. Repo open source (MIT) — không bao giờ chứa secret hay dữ liệu thật.

**Thiết kế đã chốt nằm ở `docs/PLAN.md` — đọc trước khi thay đổi kiến trúc. Tiến độ task ở `docs/PROGRESS.md` — cập nhật sau mỗi task xong/fail.**

## Lệnh thường dùng

```powershell
docker compose up -d                    # n8n + postgres (http://localhost:5678)
docker compose --profile tunnel up -d   # kèm cloudflared (cần CLOUDFLARE_TUNNEL_TOKEN)
docker compose down                     # dừng (dữ liệu giữ trong volume)
docker compose pull; docker compose up -d   # cập nhật image mới
docker logs -f n8n-marketing            # xem log n8n

# Postgres: DB `n8n` (của n8n) + DB `marketing` (projects, project_images, project_chunks, posts)
Get-Content db\migrations\001-schema.sql -Raw | docker exec -i n8n-postgres psql -U <POSTGRES_USER> -d marketing
Get-Content db\seed-demo.sql -Raw | docker exec -i n8n-postgres psql -U <POSTGRES_USER> -d marketing
.\scripts\backup.ps1                    # dump 2 DB, giữ 7 bản trong backups/

# Export tất cả workflow ra workflows/ (mỗi workflow một file JSON)
docker exec n8n-marketing n8n export:workflow --all --separate --output=/home/node/workflows/

# Import workflow từ workflows/ vào n8n
docker exec n8n-marketing n8n import:workflow --separate --input=/home/node/workflows/
```

Health check: `http://localhost:5678/healthz` trả về `{"status":"ok"}`.

## Kiến trúc

- `docker-compose.yml` — 3 service: `n8n` (container `n8n-marketing`, port 5678, DB backend Postgres), `postgres` (image pgvector, 2 database: `n8n` + `marketing`), `cloudflared` (profile `tunnel`, cho webhook Facebook khi chạy local).
- Database `marketing`: `projects` (status `draft`/`approved` — P1/P2 **chỉ được đọc `approved`**), `project_images`, `project_chunks` (vector 768, khớp node PGVector Store của n8n, embedding bằng Google Gemini), `posts` (vòng đời `draft → pending_approval → approved → published/rejected`).
- Model AI theo vai trò (xem PLAN §4): Opus 4.8 viết bài, Sonnet 5 agent P2, Haiku 4.5 trích xuất WF0. System prompt nằm trong `prompts/` (mount read-only vào container).
- `workflows/` — version-control workflow JSON, mount tại `/home/node/workflows`. Naming: `wf0-*`, `p1-*`, `p2-*`, `error-handler`, `monitor-*`. Lưu ý: `p1-post-pipeline` là MỘT workflow gộp cả draft→approve→publish (quyết định 2026-07-11, xem changelog PLAN §9).
- `.env` — cấu hình local, KHÔNG commit (đã gitignore). `.env.example` là file mẫu — thêm biến mới vào cả hai file.

## Trạng thái & quy ước workflow (cập nhật 2026-07-11)

- **5 workflow đã import vào n8n** (inactive, chưa gắn credential): `error-handler`, `monitor-stuck-posts`, `wf0-data-ingest`, `p1-post-pipeline`, `p2-page-agent`.
- **File JSON trong `workflows/` có field `id` cố định khớp với n8n.** Muốn sửa workflow bằng code: sửa file JSON rồi chạy `docker exec n8n-marketing n8n import:workflow --separate --input=/home/node/workflows/` — import theo id sẽ CẬP NHẬT workflow cũ. KHÔNG xoá field `id` (sẽ tạo bản trùng lặp). Ngược lại, sửa trong UI thì export ra file trước khi commit.
- Placeholder `YOUR_CHAT_ID` trong các node Telegram = chat ID Telegram của owner, thay khi cấu hình.
- Gọi Claude API qua node HTTP Request với `authentication: predefinedCredentialType`, `nodeCredentialType: anthropicApi` — KHÔNG hardcode key vào header.
- Credential cần gắn (tên node → loại): Telegram (mọi node Telegram), `anthropicApi` (các node HTTP gọi api.anthropic.com), Postgres DB `marketing` (mọi node Postgres), Facebook Graph API (node đăng bài/trả lời), Facebook Trigger (app credential + verify token), Google Gemini (node embedding).
- Sticky note màu vàng trong mỗi workflow ghi TODO còn lại — đọc trước khi sửa.

## Quy tắc bắt buộc

- **KHÔNG BAO GIỜ đổi `N8N_ENCRYPTION_KEY` trong `.env`** — mọi credential trong n8n được mã hoá bằng key này; đổi key là mất toàn bộ credential. Không đọc, in, hay copy giá trị key này vào bất kỳ output/file nào khác.
- **Không hardcode secret trong workflow**: API key/token phải đi qua credential của n8n (lưu trong volume, không vào git), không nhúng trong HTTP Request node (header/query/URL), Code node, hay expression.
- **Trước khi commit file trong `workflows/`**, kiểm tra: không có secret hardcode, không có field `pinData` chứa dữ liệu thật (xoá pin trước khi export), webhook path tự đặt dễ đoán thì đổi thành UUID.
- Repo public: mọi nội dung commit đều được coi là công khai. Khi nghi ngờ một giá trị có nhạy cảm hay không → không commit, hỏi user.

## Ngôn ngữ & license

- Tài liệu trong repo viết bằng tiếng Việt.
- License MIT áp dụng cho nội dung repo; bản thân n8n dùng Sustainable Use License (không ảnh hưởng vì repo chỉ tham chiếu Docker image).
