-- Schema cho database `marketing`.
-- Chạy: docker exec -i n8n-postgres psql -U <user> -d marketing < db/migrations/001-schema.sql

CREATE EXTENSION IF NOT EXISTS vector;

-- Dự án BĐS/căn hộ. status = 'approved' mới được P1/P2 sử dụng ("dữ liệu quy định").
CREATE TABLE IF NOT EXISTS projects (
    id          SERIAL PRIMARY KEY,
    name        TEXT NOT NULL,
    slug        TEXT UNIQUE NOT NULL,
    location    TEXT,
    developer   TEXT,
    price_range TEXT,
    legal_status TEXT,
    amenities   TEXT[],
    description TEXT,
    source_url  TEXT,
    status      TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'approved')),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS project_images (
    id         SERIAL PRIMARY KEY,
    project_id INT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    file_path  TEXT NOT NULL,          -- đường dẫn trong container: /home/node/data/images/...
    caption    TEXT,
    source_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Chunks cho vector search của AI Agent (P2).
-- Cấu trúc cột (text, metadata, embedding) khớp mặc định của node PGVector Store trong n8n.
-- vector(768): Gemini embedding với output_dimensionality=768 — vừa đủ chất lượng, dưới giới hạn index HNSW.
CREATE TABLE IF NOT EXISTS project_chunks (
    id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    text      TEXT NOT NULL,
    metadata  JSONB NOT NULL DEFAULT '{}'::jsonb,  -- chứa project_id, project_slug
    embedding VECTOR(768)
);

CREATE INDEX IF NOT EXISTS project_chunks_embedding_idx
    ON project_chunks USING hnsw (embedding vector_cosine_ops);

-- Bài đăng của pipeline P1.
CREATE TABLE IF NOT EXISTS posts (
    id            SERIAL PRIMARY KEY,
    project_id    INT REFERENCES projects(id),
    request       TEXT,                 -- yêu cầu nội dung gốc từ owner
    content       TEXT,                 -- bài do AI soạn (bản mới nhất)
    image_ids     INT[],                -- tham chiếu project_images
    status        TEXT NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'pending_approval', 'approved', 'published', 'rejected')),
    reject_reason TEXT,
    fb_post_id    TEXT,                 -- id bài trên Facebook sau khi đăng
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    published_at  TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS posts_status_idx ON posts(status);
