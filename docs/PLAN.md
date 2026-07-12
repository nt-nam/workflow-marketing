# workflow-marketing — Kế hoạch & Thiết kế

> Last updated: 2026-07-10 · Scope: Hệ thống workflow n8n quản lý fanpage Facebook về bất động sản & căn hộ — tự động đăng bài (AI soạn, owner duyệt) và AI Agent trực page trả lời khách hàng dựa trên dữ liệu dự án. Chạy local (Docker Compose), repo open source (MIT).

## Bối cảnh đã chốt trước khi lập plan

- Nền tảng: **Facebook fanpage** duy nhất, lĩnh vực **bất động sản & căn hộ**.
- Người dùng: **cá nhân / business riêng** — owner là người duyệt nội dung.
- Hạ tầng: **local trước, deploy sau** — thiết kế không được khoá vào localhost.
- AI: **có** — LLM soạn bài đăng và đóng vai AI Agent trả lời khách hàng.

## Mục lục

1. [Nghiệp vụ & use-case](#1-nghiệp-vụ--use-case)
2. [Facebook API & tích hợp](#2-facebook-api--tích-hợp)
3. [Dữ liệu dự án BĐS & knowledge base](#3-dữ-liệu-dự-án-bđs--knowledge-base)
4. [AI tạo nội dung & AI Agent](#4-ai-tạo-nội-dung--ai-agent)
5. [Quy trình duyệt (human-in-the-loop)](#5-quy-trình-duyệt-human-in-the-loop)
6. [Dữ liệu & credential](#6-dữ-liệu--credential)
7. [Error handling & monitoring](#7-error-handling--monitoring)
8. [Hạ tầng & lộ trình deploy](#8-hạ-tầng--lộ-trình-deploy)
9. [Quy trình dev & open source](#9-quy-trình-dev--open-source)

---

## 1. Nghiệp vụ & use-case

> 🟢 Đã chốt (2026-07-10)

**Quyết định:** Hai pipeline chính, đều trên Facebook fanpage BĐS & căn hộ:

- **P1 — Tự động đăng bài:** từ yêu cầu nội dung (chủ đề/dự án cần quảng bá), workflow tìm dữ liệu + hình ảnh liên quan trong **dữ liệu quy định** (kho dữ liệu dự án đã được duyệt), AI soạn bản nháp → gửi owner kiểm duyệt (approve/reject, human-in-the-loop) → approve thì đăng lên page.
  - Vòng đời bài đăng: `Yêu cầu → AI soạn nháp → Chờ duyệt → (Approve → Đăng) / (Reject → dừng hoặc soạn lại)`.
- **P2 — Trực page trực tuyến:** AI Agent phản hồi khách hàng khi họ hỏi/thắc mắc về một dự án BĐS/căn hộ cụ thể. Agent trả lời **dựa trên knowledge base dữ liệu dự án** — không trả lời tiêu cực, không lạc trọng tâm câu hỏi; câu hỏi ngoài phạm vi dữ liệu thì chuyển hướng an toàn (hẹn owner trả lời) thay vì bịa.

**Lý do:** User chốt trực tiếp. Hai pipeline độc lập về trigger (P1: theo yêu cầu/lịch; P2: theo sự kiện khách nhắn) nhưng dùng chung knowledge base dữ liệu dự án — vì vậy knowledge base là thành phần nền, được tách thành §3.

**Cần verify sau:** P2 phản hồi ở kênh nào — comment dưới bài, Messenger inbox, hay cả hai (bàn ở §2); ranh giới "câu trả lời an toàn" của agent (bàn ở §4).

## 2. Facebook API & tích hợp

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- Dùng **Meta Graph API trực tiếp** qua node có sẵn của n8n (Facebook Graph API node để gọi API, Facebook Trigger node để nhận webhook). Không dùng dịch vụ trung gian.
- **P2 phủ cả hai kênh:** trả lời comment dưới bài (endpoint `/{comment-id}/comments`) và tin nhắn Messenger (Send API, trong cửa sổ 24h kể từ tin nhắn cuối của khách).
- **Hiện có:** fanpage đang hoạt động (owner là admin) + Meta developer app. Chưa dùng Business Manager — chưa cần ở giai đoạn này.
- **Token:** long-lived Page Access Token, lưu trong credential của n8n.
- **Quyền cần cấp cho app:** `pages_show_list`, `pages_manage_posts` (đăng bài), `pages_read_engagement`, `pages_read_user_content`, `pages_manage_engagement` (đọc/trả lời comment), `pages_messaging` (Messenger).
- **Webhook:** subscribe Page events — field `feed` (comment mới) và `messages` (tin nhắn) — đòi hỏi endpoint HTTPS công khai → chạy local phải có tunnel (chi tiết ở §8).

**Lý do:** P2 cần nhận sự kiện thời gian thực và trả lời tự động — các dịch vụ trung gian (Buffer, Late…) chỉ làm scheduling, không làm được. n8n có node chính chủ cho cả gọi API lẫn nhận webhook nên không cần code ngoài.

**Cần verify sau (quan trọng):**

- **App đang ở Development Mode**: webhook chỉ nhận sự kiện từ người có role trong app (admin/tester). Để P2 phục vụ khách thật, app phải chuyển **Live** và qua **App Review** xin Advanced Access cho các quyền trên — cần chuẩn bị video demo + mô tả use-case. Trong lúc chưa qua review: P1 (đăng bài) vẫn chạy được bằng token admin; P2 test được bằng tài khoản tester.
- Rate limit của Page (200 call/giờ/người tương tác) — xác nhận đủ cho lượng khách của page.

## 3. Dữ liệu dự án BĐS & knowledge base

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- **Kho dữ liệu: Postgres + pgvector**, thêm container vào docker-compose. Schema 3 bảng chính:
  - `projects` — dữ liệu có cấu trúc: tên, vị trí, khoảng giá, chủ đầu tư, pháp lý, tiện ích, mô tả, trạng thái duyệt.
  - `project_images` — ảnh của dự án (file lưu volume local, kèm caption/nguồn).
  - `project_chunks` — đoạn text + embedding, phục vụ vector search cho AI Agent (P2).
- **Nạp dữ liệu: WF0 (workflow riêng), lộ trình 2 bước** — MVP: owner dán URL trang dự án → scrape → AI trích xuất về schema → owner duyệt → ghi kho. Sau khi ổn định: thêm crawl tự động theo danh sách site định sẵn, kết quả crawl vẫn phải qua bước owner duyệt.
- **Cơ chế "dữ liệu quy định":** mọi bản ghi có trạng thái `draft` / `approved`. P1 và P2 **chỉ đọc dữ liệu `approved`** — AI không bao giờ đăng bài hay trả lời khách bằng dữ liệu chưa kiểm duyệt.
- **Hình ảnh:** tải về lưu local (volume mount) thay vì hotlink URL nguồn — tránh ảnh chết khi nguồn gỡ, và Graph API upload binary ổn định hơn.

**Lý do:** 100+ dự án + Q&A tự nhiên của khách → cần vector search, tra theo tên không đủ. Chọn Postgres+pgvector thay vì vector DB riêng (Qdrant/Pinecone) vì: một container phục vụ cả structured + vector, n8n có node chính chủ (Postgres, PGVector Store), và chính n8n sẽ dùng DB này thay SQLite khi deploy (§8) — ít thành phần vận hành nhất. Crawl tự động để sau vì rủi ro ToS/chất lượng, và MVP không cần.

**Cần verify sau:** cấu trúc schema chi tiết chốt khi implement (migration SQL nằm trong repo); danh sách site được phép crawl do owner cung cấp — ưu tiên trang chủ đầu tư/nguồn được phép, tránh aggregator có ToS cấm.

## 4. AI tạo nội dung & AI Agent

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- **Model theo vai trò** (giá per 1M token input/output, tra ngày 2026-07-10):
  - P1 viết bài marketing: **Claude Opus 4.8** (`claude-opus-4-8`, $5/$25) — chất lượng viết cao nhất, volume thấp nên chi phí nhỏ.
  - P2 agent trực page: **Claude Sonnet 5** (`claude-sonnet-5`, $3/$15; ưu đãi $2/$10 đến 2026-08-31) — gần Opus về hội thoại + guardrail, chịu volume.
  - WF0 trích xuất dữ liệu: **Claude Haiku 4.5** (`claude-haiku-4-5`, $1/$5) — trích xuất có cấu trúc đơn giản.
  - Embedding: **Google Gemini embedding** (free tier, node n8n chính chủ) — Anthropic không có embedding API.
- **Chi phí ước tính: ~$15–25/tháng** (30 bài P1 ≈ $2; ~500 hội thoại P2 ≈ $10–20; WF0 ~$2–3 một lần cho 150 trang; embedding miễn phí).
- **Guardrail P2 (bắt buộc trong system prompt):** chỉ trả lời từ dữ liệu `approved` truy xuất qua RAG; không bịa thông tin; câu hỏi ngoài phạm vi dữ liệu → phản hồi lịch sự hẹn tư vấn viên và thông báo owner; không cam kết giá chốt/pháp lý (giá luôn kèm "tham khảo, liên hệ để cập nhật"); không đôi co với comment tiêu cực — báo owner xử lý.
- **Prompt & brand voice:** lưu tại thư mục `prompts/` trong repo (file text/markdown, versioned, không chứa secret), n8n đọc qua mount giống `workflows/`.

**Lý do:** Tách model theo vai trò tối ưu chi phí/chất lượng: viết bài là bộ mặt thương hiệu (ít, cần hay → Opus), chat là volume (nhiều, cần đúng và an toàn → Sonnet), trích xuất là cơ học (→ Haiku). Chọn Gemini embedding thay OpenAI theo quyết định của user — miễn phí, không phải quản lý thêm key trả phí.

**Cần verify sau:** giá ưu đãi Sonnet 5 hết hạn 2026-08-31 — xem lại chi phí sau mốc đó; chất lượng Gemini embedding với tiếng Việt trên dữ liệu thật (nếu kém → cân nhắc Cohere multilingual).

## 5. Quy trình duyệt (human-in-the-loop)

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- **Kênh duyệt: Telegram** — dùng node Telegram "Send and Wait for Response" của n8n: owner nhận bản nháp (text + ảnh) kèm nút Approve/Reject ngay trên điện thoại.
- Kênh Telegram dùng chung cho 3 việc: duyệt bài P1, duyệt dữ liệu dự án WF0, và nhận thông báo khi agent P2 gặp câu hỏi ngoài phạm vi / comment tiêu cực.
- **Timeout: nhắc lại rồi giữ chờ** — sau 12h chưa duyệt thì gửi nhắc, bài nằm ở trạng thái `pending_approval` vô thời hạn. **Không bao giờ tự đăng khi chưa duyệt.**
- Reject kèm lý do (optional): nếu owner nhập lý do, bài quay lại bước AI soạn lại với feedback đó; không nhập thì dừng.

**Lý do:** Telegram là kênh duy nhất vừa có node n8n chính chủ hỗ trợ approve/reject, vừa miễn phí, vừa tiện mobile. "Giữ chờ" thay vì tự huỷ/tự đăng vì nguyên tắc cốt lõi của dự án là owner kiểm soát nội dung công khai.

## 6. Dữ liệu & credential

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- **Trạng thái content (bài đăng P1)** lưu trong Postgres (§3) — bảng `posts`: nội dung, ảnh đính kèm, trạng thái (`draft → pending_approval → approved → published / rejected`), post_id Facebook sau khi đăng. Không dùng dịch vụ ngoài (Sheets/Notion) — một nguồn dữ liệu duy nhất.
- **Credential cần tạo trong n8n** (lưu volume, mã hoá bằng `N8N_ENCRYPTION_KEY`): Facebook Graph API (page token), Anthropic API, Google Gemini API, Telegram Bot, Postgres.
- **Ranh giới git:** vào git = workflow JSON, prompts, migration SQL, docker-compose, docs. Không vào git = `.env`, mọi credential, dữ liệu dự án BĐS thật (nằm trong DB), ảnh tải về.

## 7. Error handling & monitoring

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- **Một Error Workflow chung** cho cả project (n8n cho phép gán error workflow cho từng workflow): bắt lỗi → gửi Telegram cho owner kèm tên workflow, node lỗi, message.
- **Retry:** bật retry-on-fail (3 lần, backoff) cho các node gọi API ngoài (Graph API, Anthropic, Gemini). Lỗi 4xx không retry (sai token/quyền — cần người xử lý).
- **Phát hiện bài kẹt:** workflow schedule chạy hằng ngày quét bảng `posts` — bài `approved` quá 24h chưa `published` hoặc `pending_approval` quá 48h → nhắc qua Telegram.
- **P2 an toàn khi lỗi:** nếu agent lỗi (API down, RAG rỗng), KHÔNG trả lời khách bằng thông báo lỗi — im lặng + báo owner trả lời tay.

## 8. Hạ tầng & lộ trình deploy

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- **Giai đoạn local (hiện tại):** webhook Facebook cần HTTPS công khai → dùng **cloudflared tunnel** (miễn phí, ổn định hơn ngrok free, có thể gắn domain riêng). Thêm service `cloudflared` vào docker-compose. Hạn chế chấp nhận được: tắt máy = P2 ngừng phản hồi.
- **Chuyển Postgres ngay từ đầu cho n8n** (thay SQLite): vì §3 đã cần container Postgres, cho n8n dùng luôn DB này (database riêng `n8n`) — tránh phải migrate SQLite→Postgres sau.
- **Tiêu chí lên VPS:** khi P2 bắt đầu phục vụ khách thật (sau App Review) — page trực tuyến thì máy chạy 24/7 là bắt buộc. VPS ~$5–10/tháng đủ (2GB RAM). Việc chuyển chỉ là: copy compose + .env + dump Postgres, trỏ tunnel/domain.
- **Backup:** cron dump Postgres hằng ngày ra thư mục ngoài volume (giữ 7 bản).

## 9. Quy trình dev & open source

> 🟢 Đã chốt (2026-07-10)

**Quyết định:**

- **Vòng đời workflow:** build/sửa trong n8n UI → test bằng dữ liệu mẫu → export JSON vào `workflows/` → kiểm checklist sanitize (README) → commit. n8n UI là source of truth khi dev; git là bản phát hành.
- **Naming:** file JSON đặt theo mã pipeline — `wf0-data-ingest.json`, `p1-post-draft.json`, `p1-post-approve.json`, `p1-post-publish.json`, `p2-page-agent.json`, `error-handler.json`, `monitor-stuck-posts.json`.
- **Cấu trúc repo bổ sung:** `prompts/` (system prompt, template), `db/` (migration SQL, schema), `docs/` (PLAN, PROGRESS).
- **Dữ liệu mẫu để test + demo public:** 2–3 dự án BĐS hư cấu trong `db/seed-demo.sql` — người dùng repo chạy được ngay không cần dữ liệu thật.

---

## Lịch sử cập nhật

| Ngày | Section | Thay đổi |
|---|---|---|
| 2026-07-10 | (init) | Skeleton + đề xuất 9 section; chốt bối cảnh: content/social, cá nhân, local-first, có AI |
| 2026-07-10 | §1 | Chốt theo user: Facebook fanpage BĐS & căn hộ, 2 pipeline P1 (đăng bài có duyệt) + P2 (AI Agent trực page). §2→Facebook API, §3→knowledge base dữ liệu dự án, §4 thêm AI Agent |
| 2026-07-10 | §2 | Chốt: Graph API trực tiếp, P2 phủ comment + Messenger, đã có fanpage + dev app. Lưu ý App Review cho P2 |
| 2026-07-10 | §3 | Chốt: Postgres+pgvector, WF0 nạp dữ liệu (MVP dán URL → crawl tự động sau), cơ chế draft/approved |
| 2026-07-10 | §4 | Chốt: Opus 4.8 (viết bài) / Sonnet 5 (agent) / Haiku 4.5 (trích xuất) / Gemini embedding (user chọn, free). Guardrail P2, prompts/ trong repo, ~$15–25/tháng |
| 2026-07-10 | §5 | Chốt: duyệt qua Telegram (Send and Wait), timeout nhắc-rồi-giữ-chờ, không bao giờ tự đăng |
| 2026-07-10 | §6–§9 | User duyệt cả 4 đề xuất nguyên trạng: Postgres là nguồn dữ liệu duy nhất; error workflow chung + báo Telegram; cloudflared tunnel + n8n dùng Postgres từ đầu; quy trình export-sanitize-commit, seed demo hư cấu. **PLAN hoàn tất — chuyển Phase 2** |
| 2026-07-11 | §9 | Gộp 3 file `p1-post-draft/approve/publish` thành 1 workflow `p1-post-pipeline`. Trước: 3 workflow riêng. Sau: 1 workflow. Lý do: node Telegram Send-and-Wait giữ execution liền mạch trong 1 workflow, tách 3 file buộc phải chuyền state qua Execute Workflow phức tạp hơn không cần thiết |
