# workflow-marketing

Hệ thống workflow n8n quản lý fanpage Facebook về **bất động sản & căn hộ**: tự động đăng bài (AI soạn — owner duyệt — đăng) và AI Agent trực page trả lời khách hàng dựa trên kho dữ liệu dự án đã kiểm duyệt.

Thiết kế chi tiết: [docs/PLAN.md](docs/PLAN.md) · Tiến độ: [docs/PROGRESS.md](docs/PROGRESS.md)

## Kiến trúc

```
Docker Compose
├── n8n            (workflow engine, DB backend = Postgres)
├── postgres       (pgvector: database `n8n` + database `marketing`)
└── cloudflared    (tunnel HTTPS cho webhook Facebook — optional, profile "tunnel")

Pipeline
├── WF0  Nạp dữ liệu dự án:  URL → scrape → Haiku trích xuất → owner duyệt → DB + embedding
├── P1   Đăng bài:           yêu cầu → RAG → Opus soạn → duyệt Telegram → đăng Graph API
└── P2   Trực page:          webhook comment/Messenger → RAG → Sonnet trả lời (guardrail)
```

## Yêu cầu

- Docker Desktop
- File `.env` (copy từ `.env.example`) — đã tạo sẵn với encryption key và mật khẩu Postgres ngẫu nhiên

## Khởi động

```powershell
docker compose up -d                       # n8n + postgres
docker compose --profile tunnel up -d      # kèm tunnel (cần CLOUDFLARE_TUNNEL_TOKEN trong .env)
```

Mở n8n tại: http://localhost:5678 — lần đầu tạo tài khoản owner.

## Database

```powershell
# Chạy migration (sau khi sửa/thêm file trong db/migrations/)
Get-Content db\migrations\001-schema.sql -Raw | docker exec -i n8n-postgres psql -U <POSTGRES_USER> -d marketing

# Nạp dữ liệu demo (3 dự án hư cấu)
Get-Content db\seed-demo.sql -Raw | docker exec -i n8n-postgres psql -U <POSTGRES_USER> -d marketing

# Backup (giữ 7 bản gần nhất trong backups/)
.\scripts\backup.ps1
```

## Cấu trúc

```
docker-compose.yml   # n8n + postgres (pgvector) + cloudflared
.env                 # cấu hình local (KHÔNG commit — chứa N8N_ENCRYPTION_KEY, mật khẩu DB)
.env.example         # mẫu cấu hình
workflows/           # export workflow JSON (mount vào container: /home/node/workflows)
prompts/             # system prompt cho AI (P1 viết bài, P2 agent, WF0 trích xuất)
db/                  # init script, migration SQL, seed demo
scripts/             # backup.ps1
data/                # ảnh dự án tải về (KHÔNG commit)
docs/                # PLAN.md (thiết kế), PROGRESS.md (tiến độ)
```

## Export / import workflow (version control)

```powershell
docker exec n8n-marketing n8n export:workflow --all --separate --output=/home/node/workflows/
docker exec n8n-marketing n8n import:workflow --separate --input=/home/node/workflows/
```

## Open source — checklist trước khi commit workflow

Repo này an toàn để public vì credential **không bao giờ** nằm trong file được commit:

- Credential (API key, token…) lưu trong Docker volume, mã hoá bằng `N8N_ENCRYPTION_KEY` trong `.env` — cả hai đều không vào git.
- `n8n export:workflow` chỉ export cấu trúc workflow + **tên** credential, không export giá trị secret.
- Dữ liệu dự án BĐS thật nằm trong Postgres volume; repo chỉ chứa seed demo hư cấu.

Trước khi commit file trong `workflows/`, kiểm tra thủ công:

1. **HTTP Request node**: không hardcode API key/token trong header, query param hay URL — luôn dùng credential của n8n.
2. **Code node / expression**: không nhúng secret trực tiếp trong code.
3. **Webhook path**: path tự đặt (không phải UUID ngẫu nhiên) có thể bị đoán — cân nhắc đổi trước khi public.
4. **Dữ liệu thật**: xoá pinned data trước khi export, hoặc kiểm tra field `pinData`.

## License

[MIT](LICENSE) — áp dụng cho các workflow và cấu hình trong repo này. Bản thân n8n dùng [Sustainable Use License](https://docs.n8n.io/sustainable-use-license/) (fair-code); repo này không phân phối lại mã nguồn n8n (chỉ tham chiếu Docker image) nên không bị ràng buộc.

## Lưu ý quan trọng

- **`N8N_ENCRYPTION_KEY` trong `.env` không được thay đổi sau lần chạy đầu** — mọi credential lưu trong n8n được mã hoá bằng key này. Backup key này (và `POSTGRES_PASSWORD`) ở nơi an toàn.
- Dữ liệu nằm trong 2 Docker volume: `n8n_data` và `postgres_data`. Xoá volume = mất dữ liệu — dùng `scripts/backup.ps1` định kỳ.
- AI Agent P2 chỉ phục vụ khách thật sau khi Meta app qua App Review (development mode chỉ nhận webhook từ tài khoản tester).
