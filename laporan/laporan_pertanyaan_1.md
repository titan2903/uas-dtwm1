# Laporan UAS Analisis Fraud - Shared Device Detection

## Nama: Titanio Yudista
## NIM: 24120500031

## 1. Latar Belakang
Dalam ekosistem e-commerce Nusantara Digital Commerce (NDC), salah satu pola fraud yang paling sering ditemukan adalah penyalahgunaan banyak akun (multi-accounting) oleh satu pengguna atau kelompok yang sama. Pola ini sering digunakan untuk mengeksploitasi promo pendaftaran pengguna baru atau memanipulasi rating produk secara massal (review manipulation). Pendeteksian perangkat fisik yang digunakan bersama (*Shared Devices*) oleh banyak identitas digital yang berbeda merupakan metode yang efektif untuk mengidentifikasi sindikat kecurangan ini.

## 2. Tujuan
Tujuan dari analisis ini adalah:
1.  Mengidentifikasi perangkat fisik unik (berdasarkan *fingerprint*) yang digunakan oleh lebih dari satu pelanggan.
2.  Memetakan identitas pelanggan (*customer name*) yang saling berbagi perangkat tersebut.
3.  Menganalisis karakteristik teknis perangkat (OS, Tipe, Browser) yang sering digunakan untuk aktivitas *shared device*.

---

## 3. Pertanyaan Bisnis #1
**"Device apa yang dipakai oleh banyak customer sekaligus? Customer mana saja yang share device?"**

### Query SQL (OLAP Data):
```sql
-- Analisis relasi customer dan device dari data transaksi dan ulasan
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
```

### Visualisasi Data:
![Shared Device Analysis](../images_uas/viz/Top%20Shared%20Devices%20by%20Customer%20Count.png)

### Visualisasi Hasil Query SQL (Metabase):
![Shared Device SQL Results](../images_uas/viz/Top%20Shared%20Devices%20by%20Customer%20Count%20-%20SQL.png)

**Kesimpulan Visualisasi SQL:**
Hasil query di atas (Tabel SQL) memberikan rincian teknis yang sangat mendalam. Terlihat bahwa perangkat dengan **ID 5995** memiliki tingkat sharing tertinggi (13 customer), disusul oleh perangkat **5963** (10 customer). Data ini memberikan bukti konkret bagi tim IT untuk melakukan tindakan pemblokiran berbasis `device_id` atau `device_fingerprint` yang tercatat secara unik di database.

---

## 4. Analisis & Insight
Berdasarkan hasil visualisasi dan data yang diperoleh, berikut adalah beberapa insight utama:

1.  **Konsentrasi Akun Tinggi**: Ditemukan perangkat dengan fingerprint tertentu (misal: `DEV-FP-K1L2M3N4O5`) yang digunakan oleh **13 customer berbeda**. Secara statistik, sangat tidak wajar jika satu perangkat fisik digunakan oleh belasan orang berbeda untuk bertransaksi dalam waktu yang berdekatan.
2.  **Indikasi Fraud Farm**: Pola di mana satu perangkat mobile (Android 14) digunakan secara massal oleh banyak akun merupakan karakteristik utama dari *Fraud Farm*. Hal ini dilakukan untuk menghemat biaya operasional pelaku dengan menggunakan satu alat untuk banyak akun palsu.
3.  **Kesamaan Profil Teknis**: Mayoritas shared devices menggunakan sistem operasi Android 14 dan browser Chrome. Hal ini menunjukkan pelaku cenderung menggunakan perangkat yang mudah dikustomisasi atau diemulasi (virtual machine/emulator).
4.  **Resiko Manipulasi Rating**: Karena data ini juga ditarik dari `fact_reviews`, perangkat-perangkat ini kemungkinan besar juga digunakan untuk memberikan ulasan bintang 5 palsu guna mendongkrak reputasi seller tertentu secara tidak jujur.

---

## 5. Kesimpulan & Rekomendasi
Pendeteksian *Shared Devices* telah berhasil mengungkap titik-titik lemah dalam sistem keamanan NDC. Sebagai tindak lanjut, direkomendasikan:
*   **Blacklisting Perangkat**: Melakukan pemblokiran permanen terhadap *device fingerprint* yang memiliki `customer_count` tidak wajar (misal > 5).
*   **Verifikasi Tambahan**: Memberlakukan verifikasi wajah atau OTP yang lebih ketat bagi akun-akun yang terdeteksi melakukan sharing perangkat.
*   **Audit Review**: Meninjau kembali seluruh ulasan yang berasal dari perangkat mencurigakan tersebut untuk menjaga integritas rating produk di platform.
