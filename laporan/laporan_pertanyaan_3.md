# Laporan UAS Analisis Fraud - Profil Lengkap Mastermind

## Nama: Titanio Yudista
## NIM: 24120500031

## 1. Latar Belakang
Aktivitas fraud massal seringkali dikendalikan oleh entitas terorganisir yang menggunakan infrastruktur terpusat (seperti *device farms*) untuk mengelola puluhan hingga ratusan akun palsu. Mengidentifikasi "Mastermind" atau otak di balik sindikat ini jauh lebih efektif daripada hanya memblokir akun individual. Dengan membangun profil mastermind, perusahaan dapat memetakan pola serangan, besaran kerugian yang ditimbulkan, dan aset teknis yang mereka gunakan.

## 2. Tujuan
1.  Mengidentifikasi entitas mastermind berdasarkan sidik jari perangkat (*device fingerprint*) yang mengendalikan banyak akun.
2.  Memetakan identitas digital (daftar akun) yang berada di bawah kendali mastermind tersebut.
3.  Menganalisis jenis kejahatan yang dilakukan dan menghitung total kerugian finansial per sindikat.
4.  Menentukan rentang waktu aktivitas untuk melihat tingkat persistensi sindikat tersebut.

---

## 3. Pertanyaan Bisnis #3
**"Bangun profil lengkap setiap mastermind: siapa, pakai device apa, kendalikan akun siapa saja, lakukan kejahatan apa, kerugian berapa, aktif kapan"**

### Query SQL (OLAP Data):
```sql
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
```

### Visualisasi Data (Dossier Table):
![Mastermind Investigation Dossier](../images_uas/viz/Mastermind%20Investigation%20Dossier.png)

### Visualisasi Hasil Query SQL (Metabase):
![Mastermind Investigation Dossier SQL](../images_uas/viz/Mastermind%20Investigation%20Dossier%20-%20SQL.png)

---

## 4. Analisis & Insight Bisnis
Hasil investigasi mengungkap profil dua mastermind utama yang beroperasi di ekosistem NDC:

1.  **Profil Mastermind #1 (ID: DEV-FP-K1L2M3N4O5)**:
    *   **Kendali Akun**: Mengendalikan **13 akun berbeda** (termasuk Budi Santoso, Cahyo Suryanto, Dewi Utomo, dll).
    *   **Dampak Finansial**: Menghasilkan kerugian terbesar senilai **Rp 1.245.036.115**.
    *   **Modus Operandi**: Melakukan penyalahgunaan promo/fraud transaksi secara massal dengan **600 kasus** yang terdeteksi. Ini adalah indikasi kuat adanya *Fraud Farm* yang sangat aktif.
    *   **Teknis**: Menggunakan perangkat Android 14 dengan browser Chrome.

2.  **Profil Mastermind #2 (ID: DEV-FP-F6G7H8I9J0)**:
    *   **Kendali Akun**: Mengendalikan **10 akun berbeda**.
    *   **Dampak Finansial**: Menghasilkan kerugian senilai **Rp 1.110.809.932**.
    *   **Insight**: Meskipun jumlah kasus promo abuse-nya tercatat lebih sedikit di kolom deskripsi kejahatan, total nominal kerugiannya hampir menyamai Mastermind #1. Hal ini mengindikasikan mastermind ini bermain pada transaksi bernilai tinggi (*high-value fraud*) atau jenis kecurangan lain seperti *refund abuse*.

3.  **Karakteristik Umum Sindikat**:
    *   Seluruh mastermind yang terdeteksi menggunakan sistem operasi **Android 14**. Hal ini menunjukkan kecenderungan pelaku menggunakan perangkat terbaru yang kemungkinan besar adalah emulator atau perangkat yang telah di-*root* untuk memanipulasi identitas hardware.
    *   Periode aktif menunjukkan sindikat ini beroperasi dalam jangka waktu yang cukup lama, menunjukkan bahwa mereka adalah pemain lama yang terorganisir.

---

## 5. Kesimpulan & Rekomendasi
Pendeteksian profil mastermind memberikan bukti konklusif mengenai adanya sindikat fraud yang terorganisir di NDC.

**Rekomendasi Tindakan**:
*   **Immediate Ban**: Melakukan pemblokiran permanen terhadap kedua *Device Fingerprint* utama tersebut.
*   **Mass Account Suspension**: Melakukan suspensi sementara dan verifikasi KYC ulang terhadap seluruh akun yang terdaftar dalam kolom `akun_yang_dikendalikan`.
*   **Fraud Fingerprinting Enhancement**: Memperkuat sistem *device fingerprinting* di aplikasi mobile untuk mendeteksi penggunaan emulator atau alat manipulasi hardware lainnya.
