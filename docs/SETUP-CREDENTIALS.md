# Hướng dẫn tạo credential (nhóm B trong PROGRESS.md)

Làm theo thứ tự — xong B1 + B2 là test được 3 workflow đầu.

## B1. Telegram bot (~5 phút)

1. Mở Telegram, chat với **@BotFather** → gõ `/newbot` → đặt tên và username cho bot.
2. BotFather trả về **bot token** (dạng `123456:ABC-DEF...`) — copy lại.
3. Nhắn một tin bất kỳ cho bot vừa tạo (để mở hội thoại).
4. Lấy **chat ID** của bạn: mở trình duyệt `https://api.telegram.org/bot<BOT_TOKEN>/getUpdates` → tìm `"chat":{"id":123456789}`.
5. Trong n8n: **Credentials → Add credential → Telegram API** → dán bot token.
6. Mở từng workflow, các node Telegram: chọn credential vừa tạo + thay `YOUR_CHAT_ID` bằng chat ID ở bước 4.

## B2. Anthropic + Gemini API key (~5 phút)

- **Anthropic**: https://console.anthropic.com → API Keys → Create Key. Trong n8n: **Add credential → Anthropic** → dán key. Các node HTTP Request tên "…(Haiku)/(Opus)/(Sonnet)" → mục Credential chọn credential này.
- **Gemini**: https://aistudio.google.com/apikey → Create API key. Trong n8n: **Add credential → Google Gemini(PaLM) API** → dán key. Node "Embedding (Gemini)" trong wf0 dùng credential này.

## B2b. Postgres credential trong n8n (~2 phút)

Các node Postgres cần credential trỏ vào DB `marketing`:

- Host: `postgres` · Port: `5432` · Database: `marketing`
- User/Password: giá trị `POSTGRES_USER` / `POSTGRES_PASSWORD` trong file `.env`
- SSL: disable (nội bộ Docker network)

## B4. Cloudflare tunnel (~10 phút — cần cho P2)

1. Tài khoản Cloudflare miễn phí → https://one.dash.cloudflare.com → **Networks → Tunnels → Create a tunnel** (kiểu Cloudflared).
2. Copy **token** → dán vào `CLOUDFLARE_TUNNEL_TOKEN` trong `.env`.
3. Trong cấu hình tunnel, thêm Public Hostname trỏ về `http://n8n:5678` (hoặc `http://localhost:5678` tuỳ network mode).
4. Cập nhật `WEBHOOK_URL` trong `.env` thành URL public đó, rồi: `docker compose --profile tunnel up -d`.

## B3. Facebook app (~30 phút — cần cho đăng bài P1 và webhook P2)

1. https://developers.facebook.com → app của bạn → **Add Product: Facebook Login** (nếu chưa) và **Webhooks**, **Messenger**.
2. **Lấy Page Access Token dài hạn**: Graph API Explorer → chọn app + page → cấp quyền `pages_show_list, pages_manage_posts, pages_read_engagement, pages_read_user_content, pages_manage_engagement, pages_messaging` → Generate Token → đổi sang long-lived (Access Token Debugger → Extend).
3. Trong n8n: **Add credential → Facebook Graph API** → dán token. Gắn vào node "Đăng lên Page", "Trả lời comment", "Trả lời Messenger".
4. **Webhook cho P2** (làm sau khi có tunnel): App Dashboard → Webhooks → Page → subscribe field `feed` và `messages`, callback URL lấy từ node Facebook Webhook trong workflow `p2-page-agent` (dùng domain tunnel).

## Ghi chú

- App đang **Development Mode**: webhook chỉ nhận sự kiện từ tài khoản admin/tester của app. P1 đăng bài hoạt động bình thường. P2 phục vụ khách thật cần qua **App Review** (task D2).
- Không dán bất kỳ token nào vào file trong repo — tất cả chỉ nhập trong n8n UI hoặc `.env`.
