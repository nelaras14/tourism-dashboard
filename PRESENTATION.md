# Pembagian Presentasi — Smart Tourism Dashboard Indonesia

**Kelompok 6 · Mata Kuliah Machine Learning**
**Live demo:** https://5ev0cr-ahmad0aqiil-farras.shinyapps.io/smart-tourism-id/

> Estimasi total waktu: 18–25 menit (4–6 menit per orang) + 5 menit Q&A.
> Setiap anggota WAJIB demo langsung di dashboard sambil presentasi.

---

## Overview cepat (untuk dibaca semua anggota)

| Aspek | Detail |
|---|---|
| Tema | Smart Tourism Dashboard 6 destinasi prioritas Indonesia |
| Sumber data | Google Maps Reviews · Google Play · Google Trends · BPS · Kemenpar · TripAdvisor |
| Total ulasan | 1.342 GMaps + 381 Google Play + 2.680 thread TripAdvisor |
| 5 Metode ML | SVM #1 (Destination Sentiment) · SVM #2 (App Satisfaction) · K-Means (Tourist Profiling) · LDA (Topic Modeling) · SARIMA (Demand Forecast 26 minggu) |
| 6 Destinasi | Canggu Bali · Ubud Bali · Labuan Bajo · Mandalika Lombok · Danau Toba · Likupang |
| Mode | **Pemerintah** (analitik kebijakan) & **Wisatawan** (panduan perjalanan) |
| Bahasa | ID & EN (full bilingual) |
| Tech | R Shiny · plotly · leaflet · DT · Gemini AI · Hosted di shinyapps.io |
| Akurasi SVM | 96.6% (Destination Sentiment), 4 cluster K-Means |

---

## Anggota 1 — Pembuka & Konteks Bisnis (4–5 menit)

**Tujuan**: bangun konteks WHY proyek ini dibuat & kenalkan dashboard.

### Yang dibahas
1. **Latar belakang**
   - Pariwisata Indonesia: 6 Destinasi Prioritas Nasional (Canggu, Ubud, Labuan Bajo, Mandalika, Danau Toba, Likupang) — program "Bali Baru" / Wonderful Indonesia 2045.
   - Masalah: data ulasan tersebar di banyak platform, sulit untuk pemerintah ambil kebijakan dan wisatawan ambil keputusan.
2. **Problem statement**
   - Bagaimana mengintegrasikan multi-source data jadi satu dashboard yang relevan untuk **dua pengguna berbeda**: pemerintah (analitik) dan wisatawan (rekomendasi)?
3. **Solusi**
   - Dashboard hybrid ML: 5 metode (SVM ×2, K-Means, LDA, SARIMA) + dual mode + bilingual + AI insight.
4. **Live demo: Landing screen + mode switching + bahasa**
   - Buka URL → tampilkan landing page → klik mode Pemerintah → tunjukkan sidebar.
   - Klik mode badge di sidebar → kembali ke landing → klik Wisatawan → tunjukkan sidebar berbeda.
   - Switch bahasa ID ↔ EN → sebut bahwa SEMUA isi dashboard ikut ter-translate (bukan hanya sidebar).

### Talking points kunci
- "Dashboard ini bukan sekadar visualisasi — kami menjawab dua kebutuhan bisnis sekaligus dengan satu produk."
- "Ada 1.342 ulasan Google Maps + 381 ulasan Google Play + 2.680 thread TripAdvisor yang kami olah."
- "5 metode ML berjalan paralel di pipeline yang reproducible (kode lengkap di `R/preprocessing_ml.R`)."

### Yang ditunjukkan di dashboard
- Halaman landing (full-screen, bukan modal pop-up).
- Pilih mode Pemerintah → cepat scroll Beranda untuk lihat KPI cards (Total Ulasan, SVM Accuracy 96.6%, 4 Klaster, 6 Destinasi).
- Klik mode badge → hanya untuk demo, balik ke landing.

---

## Anggota 2 — Data & Pipeline ML (5–6 menit)

**Tujuan**: jelaskan dari mana data berasal, bagaimana diproses, dan akurasi model.

### Yang dibahas
1. **6 Sumber data multi-platform**

   | Sumber | Volume | Periode | Tujuan |
   |---|---|---|---|
   | Google Maps Reviews | 1.342 ulasan | 2017–2026 | sentimen destinasi (SVM #1) |
   | Google Play Reviews | 381 ulasan | aplikasi travel | kepuasan app (SVM #2) |
   | Google Trends | weekly | 2023–2026 | tren pencarian (SARIMA) |
   | BPS Wisman | bulanan | 2022–2026 | kunjungan resmi |
   | Kemenpar Wisman | bulanan | 2023–2026 | kedatangan per destinasi |
   | TripAdvisor Forum | 2.680 thread | berbagai | konteks topik (LDA) |

2. **Pipeline preprocessing** (8 tahap, di `R/preprocessing_ml.R` — 873 baris)
   - [1] Load 6 raw CSV → [2] Text preprocessing (tokenize, stopwords ID+EN, lemmatize) → [3] SVM #1 → [4] SVM #2 → [5] K-Means → [6] LDA → [7] SARIMA → [8] Final summary.
3. **SVM #1 — Destination Sentiment**
   - TF-IDF + radial kernel.
   - 3 kelas: Positif (prob ≥ 0.97), Netral, Negatif (prob ≤ 0.70).
   - Class weight neg=8, pos=1 (mengatasi imbalance).
   - **Accuracy: 96.6%, F1 tinggi, Kappa terverifikasi**.
4. **SVM #2 — App Satisfaction**
   - Google Play (Traveloka, Tiket.com, PegiPegi).
   - Output: classifier puas vs tidak puas.

5. **Live demo: Tab Pengaturan AI → Status Data Pipeline**
   - Tunjukkan card "Total Ulasan GMaps", "Destinasi Teranalisis", "File Tersedia".
   - Scroll ke list status file → 9 file output pipeline tertanggal.

### Talking points kunci
- "Data dikumpulkan via web scraping (Playwright) untuk Google Maps + API resmi BPS/Kemenpar."
- "Tidak hanya English, kami juga handle bahasa Indonesia — termasuk format tanggal relatif seperti '2 bulan lalu' yang harus di-parse jadi tanggal absolut."
- "Pipeline reproducible: `Rscript R/preprocessing_ml.R` regenerate semua output (~5–10 menit)."
- "SVM accuracy 96.6% memvalidasi sentimen sebagai indikator kebijakan yang reliable."

### Yang ditunjukkan di dashboard
- Tab **Pengaturan AI** (Mode Pemerintah).
- Section "Status Data Pipeline" → 3 metrik atas + tabel 9 file CSV.
- Section "Tentang Dashboard" → ringkasan 5 metode + 6 sumber data.

---

## Anggota 3 — Analytics ML & Insights Pemerintah (5–6 menit)

**Tujuan**: tunjukkan bagaimana 5 metode ML berbicara dalam visualisasi.

### Yang dibahas
1. **Beranda Pemerintah** — eksekutif summary
   - 4 KPI cards animated: Total Ulasan, SVM Accuracy, 4 Klaster, 6 Destinasi.
   - Peta interaktif 6 destinasi (Leaflet, popup foto + skor).
   - Ranking komposit (lollipop horizontal, animasi shine).
   - Pipeline ML visualization 5 langkah.

2. **Analisis Sentimen** (SVM #1 + SVM #2)
   - Distribusi sentimen per destinasi (stacked floating capsule bars).
   - Donut sentimen global 1.204 ulasan.
   - Avg rating per destinasi (lollipop chart).
   - Kepuasan aplikasi travel (Google Play SVM #2).
   - Topik dominan LDA (label readable, bukan angka — "Komodo & Taman Nasional", "Pantai & Pasir Putih", dll).

3. **Profil Wisatawan** (K-Means k=4)
   - Donut 4 cluster: **Wisatawan Pantai & Kuliner (62.4%)**, **Petualang Alam (13.1%)**, **Agrowisata & Pedesaan (12.4%)**, **Wisatawan Budaya (12.1%)**.
   - Komposisi cluster per destinasi (floating capsule stacked).
   - Profil 4 tipe wisatawan dengan kata kunci (TF-IDF top words per cluster).
   - Rekomendasi destinasi terbaik per tipe.

4. **Prediksi Permintaan** (SARIMA)
   - Tren historis Google Trends + forecast 26 minggu (spline + ribbon CI 95%).
   - Wisman aktual Kemenpar (line area chart, 2023–2026).
   - Tabel prediksi 4 minggu ke depan.

5. **AI Insight Statis di setiap tab**
   - Setiap tab punya box "AI Insight Halaman Ini" dengan bullet rekomendasi statis.
   - Bisa di-upgrade ke insight dinamis via Gemini AI (klik tombol Generate).

### Talking points kunci
- "K-Means menemukan pattern: 62% wisatawan adalah tipe Pantai & Kuliner — implikasinya pemerintah perlu produk wisata terdiferensiasi untuk 38% sisanya."
- "LDA topic modeling menghasilkan 7 topik dominan, kami beri label readable berdasarkan top words (bukan sekadar 'Topik 1, Topik 2')."
- "SARIMA memprediksi penurunan minat 8–12% di Q3 2026 untuk Bali — perlu kampanye low-season."
- "Dashboard ini bukan static report — semua chart interactive, hover untuk detail, klik destinasi untuk drill-down."

### Yang ditunjukkan di dashboard (urutan)
1. **Beranda Pemerintah** — KPI animasi, peta, ranking lollipop.
2. **Analisis Sentimen** — stacked floating capsule, donut, lollipop avg rating, topic LDA.
3. **Profil Wisatawan** — donut 4 cluster, komposisi per destinasi.
4. **Prediksi Permintaan** — pilih 3 destinasi → forecast spline + ribbon.

---

## Anggota 4 — Mode Wisatawan, AI Features & Closing (4–5 menit)

**Tujuan**: tunjukkan sisi user-facing + closing impact statement.

### Yang dibahas
1. **Switch ke Mode Wisatawan**
   - Klik mode badge → balik ke landing → pilih Wisatawan.
   - Sidebar berubah: Jelajahi · Destinasi · Rencanakan · AI Travel Guide.
   - Tampilan beranda berbeda: 3 KPI (Destinasi Terbaik, Paling Dicintai, Ulasan), type selector wisatawan, 6 destination cards 2-col, peta + tingkat kepuasan.

2. **Type Selector wisatawan**
   - Klik tipe (Pantai & Kuliner / Petualang Alam / Budaya / Agrowisata).
   - Card destinasi otomatis "matched" highlight ke yang relevan, lainnya dimmed.

3. **Tab Destinasi (deep page per destinasi)**
   - Pilih salah satu (mis. Labuan Bajo).
   - Hero photo, badges (skor, musim ideal, budget), Google Maps link, 4 booking buttons (Traveloka/Booking/Tiket/Airbnb).
   - Section: Highlights, Transportasi, Vibe Check (sentiment bars), Topic Tags (dari LDA), Hotels (3 tier), Itinerary 3 hari, Tips, Cerita Wisatawan (review quotes top probability), AI Travel Guide.

4. **Gemini AI integration**
   - Setiap tab punya tombol "Generate AI Insight".
   - User bisa input API key di Pengaturan → real-time AI analysis dari output ML.
   - Tanpa API key, dashboard tetap fungsional dengan static insight.

5. **Tab Rekomendasi**
   - Radar multi-dimensi 6 destinasi (4 dimensi: Sentimen, Rating, Tren Digital, Volume).
   - Ranking lollipop horizontal.
   - Rekomendasi per tipe wisatawan + rekomendasi kebijakan pemerintah.
   - Matrix perbandingan lengkap.

6. **Closing — impact statement**
   - "Satu dashboard, dua user persona, lima metode ML, enam destinasi, dua bahasa."
   - Manfaat untuk pemerintah: data-driven policy decisions.
   - Manfaat untuk wisatawan: personalisasi rekomendasi berbasis ML dari ulasan asli.
   - Future work: real-time data refresh, mobile app, integrasi LLM lokal.

### Talking points kunci
- "Yang membuat dashboard ini berbeda: bukan satu-size-fits-all. Sama backend ML, tapi UI/insight di-tailor per persona."
- "Booking link langsung ke Traveloka/Booking/Tiket/Airbnb — wisatawan bisa langsung action setelah lihat insight."
- "AI insight Gemini memberikan analisis natural-language di atas hasil ML — tidak perlu data scientist untuk membaca."
- "Deployed di cloud, accessible 24/7, ukuran bundle hanya 5 MB."

### Yang ditunjukkan di dashboard
1. Switch ke Mode Wisatawan → tampilkan beda layout.
2. Klik tipe "Petualang Alam" → tunjukkan card matched.
3. Klik salah satu destinasi (Labuan Bajo) → halaman detail lengkap.
4. Tab Rekomendasi → radar + ranking + matriks.
5. (Opsional) Generate AI insight di salah satu tab.
6. **Closing slide / verbal**.

---

## Tips eksekusi presentasi

### Persiapan teknis (15 menit sebelum mulai)
- [ ] Buka URL dashboard di browser → tunggu sampai full-load (spin-up shinyapps.io 30–60 detik pertama).
- [ ] Pre-cache: klik tiap tab di mode Pemerintah & Wisatawan supaya semua data sudah ter-render.
- [ ] Set bahasa ke ID (default).
- [ ] Pastikan koneksi internet stabil — dashboard butuh CDN untuk fonts.
- [ ] Test API key Gemini (kalau mau demo AI insight) di tab Pengaturan AI.

### Backup plan
- Kalau internet bermasalah → bisa run lokal: `Rscript -e "options(shiny.port=4567); shiny::runApp('dashboard')"` → buka `http://localhost:4567`.
- Kalau Gemini API gagal → fallback ke static insight yang sudah ada di setiap tab (tetap muncul angka).

### Q&A umum yang mungkin ditanya
1. **"Kenapa pakai R Shiny bukan Streamlit/Dash?"**
   → R kuat untuk statistik & dipakai langsung untuk pipeline ML (caret, e1071, topicmodels, forecast). One-language stack.
2. **"Akurasi 96.6% — overfitting?"**
   → Train/test split, cross-validation (5-fold), F1 + Kappa juga tinggi. Class weight handle imbalance.
3. **"Kenapa K-Means k=4?"**
   → Berdasarkan literatur pariwisata + elbow method. Hasilnya match dengan segmentasi marketing pariwisata.
4. **"Real-time data?"**
   → Saat ini batch (regenerate via `preprocessing_ml.R`). Future: scheduling cron + Posit Connect.
5. **"Bagaimana handle bahasa campuran ID+EN di review?"**
   → Stopwords gabungan (ID+EN), tokenizer language-agnostic, normalisasi karakter.

### Pembagian waktu yang dianjurkan (total ~22 menit)

| Anggota | Topik | Durasi |
|---|---|---|
| #1 | Pembuka + Konteks + Mode demo | 4 menit |
| #2 | Data + Pipeline ML + Akurasi | 5 menit |
| #3 | Analytics Pemerintah + 4 tabs | 6 menit |
| #4 | Mode Wisatawan + AI + Closing | 5 menit |
| Q&A | Tanya jawab | 5 menit |

---

**Tagline closing yang kuat:**
> "Smart Tourism Dashboard — di mana data ulasan publik berubah jadi keputusan kebijakan dan rekomendasi perjalanan, dengan satu klik."
