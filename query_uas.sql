-- =============================================================================
-- JAWABAN PERTANYAAN UAS #1 - ANALISIS SHARED DEVICES (FRAUD DETECTION)
-- =============================================================================

-- Pertanyaan: 
-- 1. Device apa yang dipakai oleh banyak customer sekaligus?
-- 2. Customer mana saja yang share device?

-- Langkah:
-- Kita mengidentifikasi device_key yang terhubung dengan lebih dari 1 customer_key
-- baik dari data transaksi (fact_transactions) maupun ulasan (fact_reviews).

WITH customer_device_mapping AS (
    -- Ambil relasi customer-device dari transaksi
    SELECT DISTINCT 
        customer_key, 
        device_key 
    FROM fact_transactions
    WHERE device_key IS NOT NULL
    
    UNION
    
    -- Ambil relasi customer-device dari reviews (untuk deteksi fraud review)
    SELECT DISTINCT 
        customer_key, 
        device_key 
    FROM fact_reviews
    WHERE device_key IS NOT NULL
),
shared_devices AS (
    -- Cari device yang digunakan oleh lebih dari 1 customer
    SELECT 
        device_key,
        COUNT(DISTINCT customer_key) AS customer_count,
        STRING_AGG(DISTINCT customer_key::TEXT, ', ') AS customer_keys_list
    FROM customer_device_mapping
    GROUP BY device_key
    HAVING COUNT(DISTINCT customer_key) > 1
)
SELECT 
    d.device_id,
    d.device_fingerprint,
    d.device_type,
    d.os,
    d.browser,
    sd.customer_count,
    STRING_AGG(DISTINCT c.full_name, ' | ') AS shared_by_customers
FROM shared_devices sd
JOIN dim_device d ON sd.device_key = d.device_id
JOIN customer_device_mapping cdm ON sd.device_key = cdm.device_key
JOIN dim_customer c ON cdm.customer_key = c.customer_id
GROUP BY 
    d.device_id, 
    d.device_fingerprint, 
    d.device_type, 
    d.os, 
    d.browser, 
    sd.customer_count
ORDER BY sd.customer_count DESC;

-- =============================================================================
-- JAWABAN PERTANYAAN UAS #2 - RANKING KERUGIAN FRAUD BERDASARKAN JENIS
-- =============================================================================

-- Pertanyaan: 
-- Ranking kerugian dari terbesar ke terkecil dengan persentase serta tampilkan total nominalnya.

WITH total_loss AS (
    -- Menghitung grand total kerugian dari seluruh jenis fraud
    SELECT SUM(fraud_amount) AS grand_total
    FROM agg_daily_fraud_summary
)
SELECT 
    fraud_type,
    SUM(fraud_amount) AS total_nominal_kerugian,
    ROUND(
        (SUM(fraud_amount) / (SELECT grand_total FROM total_loss)) * 100, 
        2
    ) AS persentase_kontribusi
FROM agg_daily_fraud_summary
GROUP BY fraud_type
ORDER BY total_nominal_kerugian DESC;

-- =============================================================================
-- JAWABAN PERTANYAAN UAS #3 - PROFIL LENGKAP MASTERMIND (FRAUD SYNDICATE)
-- =============================================================================

-- Pertanyaan: 
-- Bangun profil lengkap setiap mastermind: siapa, pakai device apa, kendalikan akun siapa saja, 
-- lakukan kejahatan apa, kerugian berapa, aktif kapan.

-- Strategi:
-- 1. Mengidentifikasi "Mastermind" berdasarkan device_fingerprint yang mengontrol banyak akun.
-- 2. Mengumpulkan metrik kejahatan (fraud transaksi, fake reviews, promo abuse) per device.
-- 3. Menghitung total kerugian finansial yang dihasilkan oleh sindikat tersebut.

WITH mastermind_list AS (
    -- Tahap 1: Identifikasi Device yang mengontrol lebih dari 1 akun
    SELECT 
        device_key,
        COUNT(DISTINCT customer_key) AS jumlah_akun_dikendalikan
    FROM (
        SELECT customer_key, device_key FROM fact_transactions WHERE device_key IS NOT NULL
        UNION
        SELECT customer_key, device_key FROM fact_reviews WHERE device_key IS NOT NULL
    ) AS combined_usage
    GROUP BY device_key
    HAVING COUNT(DISTINCT customer_key) > 1
),
activity_summary AS (
    -- Tahap 2: Agregasi aktivitas kejahatan per Mastermind Device
    SELECT 
        ml.device_key,
        -- Daftar Akun
        STRING_AGG(DISTINCT c.full_name, ' | ') AS list_nama_akun,
        -- Jenis Kejahatan & Kerugian
        SUM(CASE WHEN ft.is_flagged = TRUE THEN ft.net_amount ELSE 0 END) AS total_kerugian_transaksi,
        COUNT(CASE WHEN ft.promo_id IS NOT NULL AND ft.is_flagged = TRUE THEN 1 END) AS total_penyalahgunaan_promo,
        -- Rentang Aktif
        MIN(d.full_date) AS aktif_sejak,
        MAX(d.full_date) AS aktif_hingga
    FROM mastermind_list ml
    JOIN fact_transactions ft ON ml.device_key = ft.device_key
    JOIN dim_customer c ON ft.customer_key = c.customer_id
    JOIN dim_date d ON ft.date_key = d.date_id
    GROUP BY ml.device_key
),
review_fraud_summary AS (
    -- Tahap 3: Agregasi fake reviews per Mastermind Device
    SELECT 
        ml.device_key,
        COUNT(CASE WHEN fr.is_flagged = TRUE THEN 1 END) AS jumlah_fake_reviews
    FROM mastermind_list ml
    JOIN fact_reviews fr ON ml.device_key = fr.device_key
    GROUP BY ml.device_key
)
SELECT 
    dev.device_fingerprint AS mastermind_device_id,
    dev.os || ' - ' || dev.browser AS spesifikasi_device,
    ml.jumlah_akun_dikendalikan,
    act.list_nama_akun AS akun_yang_dikendalikan,
    -- Deskripsi Kejahatan
    'Fraud Transaksi (' || act.total_penyalahgunaan_promo || ' kasus) & Fake Reviews (' || COALESCE(rev.jumlah_fake_reviews, 0) || ' kasus)' AS jenis_kejahatan,
    -- Total Kerugian
    act.total_kerugian_transaksi AS total_nominal_kerugian,
    -- Rentang Waktu
    act.aktif_sejak || ' s/d ' || act.aktif_hingga AS periode_aktif
FROM mastermind_list ml
JOIN dim_device dev ON ml.device_key = dev.device_id
JOIN activity_summary act ON ml.device_key = act.device_key
LEFT JOIN review_fraud_summary rev ON ml.device_key = rev.device_key
ORDER BY ml.jumlah_akun_dikendalikan DESC, total_nominal_kerugian DESC;
