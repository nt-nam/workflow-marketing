-- Dữ liệu DEMO — các dự án BĐS hư cấu để test workflow và cho người dùng repo public.
-- KHÔNG phải dữ liệu thật. Chạy: docker exec -i n8n-postgres psql -U <user> -d marketing < db/seed-demo.sql
-- Lưu ý: project_chunks.embedding để NULL — chạy workflow wf0 (bước embedding) để sinh vector.

INSERT INTO projects (name, slug, location, developer, price_range, legal_status, amenities, description, status)
VALUES
(
    'Khu căn hộ Sông Xanh Riverside',
    'song-xanh-riverside',
    'Quận 7, TP.HCM (hư cấu)',
    'Công ty CP Đầu tư Sông Xanh (hư cấu)',
    '2,1 – 3,8 tỷ/căn (1–3PN)',
    'Đã có sổ hồng từng căn',
    ARRAY['Hồ bơi vô cực', 'Công viên ven sông 2ha', 'Trường mầm non nội khu', 'Gym & Spa'],
    'Dự án căn hộ ven sông với 3 tòa tháp 25 tầng, 1.200 căn hộ. Bàn giao nội thất cơ bản, view sông thoáng. Cách trung tâm 15 phút.',
    'approved'
),
(
    'Đồi Thông Villas',
    'doi-thong-villas',
    'Bảo Lộc, Lâm Đồng (hư cấu)',
    'Tập đoàn Cao Nguyên Xanh (hư cấu)',
    '6,5 – 12 tỷ/căn biệt thự',
    'Sổ đỏ lâu dài, đất ở đô thị',
    ARRAY['Khí hậu mát quanh năm', 'Đồi thông bao quanh', 'Clubhouse', 'An ninh 24/7'],
    'Khu biệt thự nghỉ dưỡng 45 căn trên đồi thông, diện tích 250–400m²/căn. Phù hợp second-home và cho thuê nghỉ dưỡng.',
    'approved'
),
(
    'The Metro Tower',
    'the-metro-tower',
    'Cầu Giấy, Hà Nội (hư cấu)',
    'Metro Land JSC (hư cấu)',
    '55 – 68 triệu/m²',
    'Đang chờ cấp sổ — hợp đồng mua bán',
    ARRAY['Cạnh ga metro', 'TTTM 5 tầng khối đế', 'Bãi xe thông minh'],
    'Tổ hợp căn hộ - thương mại 40 tầng cạnh ga metro, 800 căn hộ 1-3PN. Dự kiến bàn giao Q4/2027.',
    'draft'  -- ví dụ dự án CHƯA duyệt: P1/P2 không được dùng
);

INSERT INTO posts (project_id, request, content, status)
VALUES (
    1,
    'Viết bài giới thiệu tiện ích công viên ven sông cho Sông Xanh Riverside',
    NULL,
    'draft'
);
