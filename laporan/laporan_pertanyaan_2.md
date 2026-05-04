# Laporan UAS Analisis Fraud - Ranking Kerugian per Jenis Fraud

## Nama: Titanio Yudista
## NIM: 24120500031

## 1. Latar Belakang
Setiap jenis aktivitas fraud memiliki dampak finansial yang berbeda-beda bagi perusahaan. Untuk dapat melakukan alokasi sumber daya keamanan (budget, personil, dan infrastruktur IT) secara efektif, manajemen perlu mengetahui kategori kecurangan mana yang paling memberikan dampak negatif secara moneter. Analisis ini membantu dalam menentukan prioritas mitigasi risiko berdasarkan besaran kerugian dan persentase kontribusinya terhadap total kerugian.

## 2. Tujuan
1.  Menghitung total nominal kerugian finansial yang diakibatkan oleh setiap jenis fraud.
2.  Menentukan persentase kontribusi masing-masing jenis fraud terhadap total kerugian keseluruhan.
3.  Memberikan rekomendasi strategis bagi manajemen NDC berdasarkan ranking kerugian tertinggi.

---

## 3. Pertanyaan Bisnis #2
**"Ranking kerugian dari terbesar ke terkecil dengan persentase serta tampilkan total nominalnya"**

### Query SQL (OLAP Data):
```sql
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
```

### Visualisasi Data (Donut Chart):
![Komposisi Kerugian per Jenis Fraud](../images_uas/viz/Komposisi%20Kerugian%20per%20Jenis%20Fraud.png)

### Visualisasi Hasil Query SQL (Metabase):
![Komposisi Kerugian per Jenis Fraud SQL](../images_uas/viz/Komposisi%20Kerugian%20per%20Jenis%20Fraud%20-%20SQL.png)

---

## 4. Analisis & Insight Bisnis
Berdasarkan data yang disajikan dalam visualisasi Donut Chart dan Tabel SQL, berikut adalah analisis mendalam mengenai komposisi kerugian NDC:

1.  **Dominasi Transaction Fraud (High Priority)**:
    *   *Transaction Fraud* menjadi penyumbang kerugian terbesar dengan persentase mencapai **73,08%** atau senilai **Rp 2.999.988.049**.
    *   **Insight**: Ini menunjukkan bahwa sistem deteksi pada saat transaksi (seperti verifikasi kartu kredit, integrasi payment gateway, atau validasi pesanan) adalah area yang paling rentan dan harus menjadi fokus utama pembaruan security.

2.  **Kerugian Signifikan dari Refund Abuse**:
    *   *Refund Abuse* menyumbang kerugian sebesar **26,92%** atau senilai **Rp 1.104.809.932**.
    *   **Insight**: Meskipun persentasenya lebih kecil dibandingkan fraud transaksi, nilai nominal di atas 1 Miliar Rupiah menunjukkan adanya kelemahan pada kebijakan pengembalian barang atau verifikasi klaim pelanggan. Sindikat refund fraud kemungkinan besar aktif mengeksploitasi celah ini.

3.  **Dampak Fake Review (Reputational vs Financial)**:
    *   Tercatat **Rp 0** untuk kerugian finansial langsung dari *Fake Review*.
    *   **Insight**: Hal ini menunjukkan bahwa sistem pencatatan saat ini hanya fokus pada kerugian kas langsung. Meskipun fake review merusak kepercayaan konsumen (intangible loss), data ini mengonfirmasi bahwa dampaknya tidak muncul sebagai angka kerugian tunai di laporan keuangan utama.

---

## 5. Kesimpulan & Rekomendasi
Pusat kerugian perusahaan terkonsentrasi pada aktivitas transaksi dan penyalahgunaan refund. 
**Rekomendasi Strategis**:
*   Segera implementasikan *Machine Learning based Scoring* pada proses checkout untuk menekan angka *transaction fraud*.
*   Revisi kebijakan refund dan tambahkan tahap verifikasi manual atau bukti fisik yang lebih kuat untuk transaksi di atas nilai tertentu guna menekan kerugian dari *refund abuse*.
