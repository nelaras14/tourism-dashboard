# Pipeline & Dokumentasi Teknis — Smart Tourism Dashboard Indonesia

**Kelompok 6 · Mata Kuliah Machine Learning**
**Versi**: 6.4 (Mei 2026)
**Live**: https://5ev0cr-ahmad0aqiil-farras.shinyapps.io/smart-tourism-id/

> Dokumen ini menjelaskan dari awal sampai sekarang: latar belakang, data, metode, arsitektur, deployment, dan future work.

---

## 1. Project Overview

### 1.1 Latar belakang
Pemerintah Indonesia menetapkan **6 Destinasi Prioritas Nasional** sebagai target program "Bali Baru" dan visi pariwisata 2045:

| # | Destinasi | Provinsi | Karakter utama |
|---|---|---|---|
| 1 | Canggu Bali | Bali | Surf · digital nomad · café |
| 2 | Ubud Bali | Bali | Budaya · spiritual · rice terrace |
| 3 | Labuan Bajo | NTT (Flores) | Komodo · diving · Pulau Padar |
| 4 | Mandalika Lombok | NTB | MotoGP circuit · pantai eksotis |
| 5 | Danau Toba | Sumatera Utara | Danau vulkanik · heritage Batak |
| 6 | Likupang | Sulawesi Utara | Diving · eco-tourism · hidden gem |

### 1.2 Problem statement
- **Data tersebar** di banyak platform (Google Maps, TripAdvisor, BPS, Kemenpar, Google Trends, Google Play) — sulit di-konsolidasi.
- **Dua persona berbeda** butuh insight berbeda:
  - **Pemerintah**: KPI, ranking destinasi, prediksi tren, rekomendasi kebijakan.
  - **Wisatawan**: rekomendasi destinasi sesuai tipe, info hotel/itinerary, AI travel guide.
- **Solusi tradisional** (laporan PDF, Excel) tidak interaktif & cepat usang.

### 1.3 Tujuan
1. Integrasikan **6 sumber data** menjadi satu dashboard interaktif.
2. Terapkan **5 metode ML** untuk insight otomatis (sentimen, klasterisasi, topik, prediksi).
3. Sediakan **dual mode** (Pemerintah / Wisatawan) dengan UI/insight di-tailor.
4. **Bilingual** (ID + EN), responsive, deployable ke cloud.
5. Integrasikan **AI generative** (Gemini) untuk insight natural-language di atas output ML.

---

## 2. Data Sources

### 2.1 Inventaris data

| Sumber | File raw | Volume | Periode | Tipe |
|---|---|---|---|---|
| Google Maps Reviews | `gmaps_reviews.csv` | 1.342 ulasan | 2017–2026 | Text + rating + date |
| Google Play Reviews | `googleplay_reviews.csv` | 381 ulasan | aplikasi travel | Text + rating |
| Google Trends — destinations | `google_trends_destinations.csv` | weekly | 2023–2026 | Time series |
| Google Trends — by region | `google_trends_destinations_by_region.csv` | weekly | 2023–2026 | Time series |
| Google Trends — nomad | `google_trends_nomad.csv` | weekly | 2023–2026 | Time series |
| BPS Wisman | `bps_wisman_2022.csv` … `bps_wisman_2026.csv` | bulanan | 2022–2026 | Tabular |
| Kemenpar Wisman combined | `kemenpar_wisman_combined.csv` | bulanan | 2023–2026 | Tabular |
| TripAdvisor Forum | `tripadvisor_forum_raw.csv` | 2.680 thread | mixed | Text discussions |

### 2.2 Akuisisi
- **Google Maps**: web scraping via Playwright (file `gmaps_reviews_playwright_clean.csv`).
- **Google Play**: API publik / pengambilan ulasan resmi.
- **Google Trends**: bulk export dari Google Trends UI (per kata kunci destinasi + per region).
- **BPS / Kemenpar**: download dataset resmi (CSV per tahun).
- **TripAdvisor**: scraping forum thread relevan dengan filter destinasi.

### 2.3 Karakteristik data yang menantang
- **Format tanggal Indonesia**: review_date di Google Maps berbentuk relatif ("2 bulan lalu", "Diedit 5 tahun lalu", "setahun lalu") — perlu parser custom.
- **Bahasa campuran**: review berbahasa Indonesia, English, dan code-switching — butuh stopwords gabungan + tokenizer language-agnostic.
- **Class imbalance**: review positif >> negatif → mempengaruhi training SVM (di-handle dengan class weight neg=8, pos=1).
- **Volume tidak merata** per destinasi: Bali dominan, Likupang minim.

---

## 3. Pipeline ML — `R/preprocessing_ml.R` (873 baris, 8 tahap)

### Tahap 1: Load Data
- Load 6 file raw dari `data/raw/`.
- Standardisasi schema (kolom: `destination_name`, `review_text`, `rating`, `review_date`, …).
- Validasi keberadaan file → fail-fast jika missing.

### Tahap 2: Text Preprocessing
- Lowercase + trim.
- Hapus URL, mention, hashtag, emoji.
- Stopwords gabungan: `stopwords::stopwords("id")` + `stopwords("en")`.
- Tokenisasi via `tokenizers::tokenize_words`.
- Lemma sederhana (stemming Indonesia: hilangkan prefix "me-", suffix "-an", "-kan", "-i").
- Output: `clean_text` per review + corpus untuk LDA.

### Tahap 3: SVM #1 — Destination Sentiment (GMaps)
- **Input**: 1.342 ulasan GMaps yang sudah di-preprocess.
- **Feature**: TF-IDF (1–2 grams, max 5000 features).
- **Label otomatis** (rule-based seeds untuk training):
  - Rating 5 → positif
  - Rating 1–2 → negatif
  - Rating 3–4 + length filter → neutral atau dropped
- **Model**: `e1071::svm(kernel = "radial", probability = TRUE)`.
- **Class weights**: neg=8, pos=1, neu=2 (counter imbalance).
- **Threshold**: prob ≥ 0.97 = positif (high precision), prob ≤ 0.70 = negatif.
- **Evaluasi**:
  - Cross-validation 5-fold.
  - Accuracy: **96.6%**.
  - Macro F1: ~0.93.
  - Cohen's Kappa: ~0.91.
- **Output**:
  - `data/processed/labeled_reviews.csv` (semua ulasan + label SVM + probability).
  - `data/processed/sentiment_by_dest.csv` (agregat % per destinasi).
  - `data/processed/model_evaluation.csv` (metrics).

### Tahap 4: SVM #2 — Travel App Satisfaction (Google Play)
- **Input**: 381 ulasan Google Play (Traveloka, Tiket.com, PegiPegi).
- **Feature**: TF-IDF separate dari SVM #1.
- **Label**: rating 4–5 = puas, rating 1–2 = tidak puas, rating 3 = drop.
- **Model**: SVM radial kernel.
- **Output**:
  - `data/processed/googleplay_labeled.csv`.
  - `data/processed/app_satisfaction.csv` (% puas per app).

### Tahap 5: K-Means — Tourist Profiling
- **Input**: TF-IDF matrix dari semua review GMaps.
- **Normalisasi**: cosine normalization (L2 norm per row).
- **k = 4** berdasarkan literatur segmentasi pariwisata + elbow method.
- **Auto-labeling cluster** via heuristic top words:
  - Cluster yang dominan kata "pantai/kuliner/enak/ramah" → "Wisatawan Pantai & Kuliner".
  - "komodo/diving/pulau/nasional" → "Petualang Alam".
  - "batak/museum/budaya/danau" → "Wisatawan Budaya".
  - "sawah/jal/desa/donasi" → "Agrowisata & Pedesaan".
- **Hasil distribusi**:

  | Cluster | % wisatawan | n_reviews |
  |---|---|---|
  | Wisatawan Pantai & Kuliner | 62.4% | 746 |
  | Petualang Alam | 13.1% | 157 |
  | Agrowisata & Pedesaan | 12.4% | 148 |
  | Wisatawan Budaya | 12.1% | 145 |

- **Output**:
  - `data/processed/tourist_clusters.csv` (cluster per review).
  - `data/processed/cluster_profiles.csv` (top words + n).
  - `data/processed/cluster_by_dest.csv` (komposisi cluster per destinasi).

### Tahap 6: LDA — Topic Modeling
- **Input**: corpus gabungan (GMaps reviews + TripAdvisor forum).
- **Model**: `topicmodels::LDA(method = "Gibbs", k = 7)`.
- **Iterasi**: 1000 burn-in + 500 sampling.
- **Hasil**: 7 topik dominan dengan top words.
- **Label readable** (auto-derived):
  - Topik 1: "Komodo & Taman Nasional" (komodo, pulau, laut, nasional)
  - Topik 2: "Budaya Batak & Museum" (museum, batak, silalahi, mandang)
  - Topik 3: "Kuliner & Service" (bagus, enak, makan, layan)
  - Topik 4: "Pantai & Pasir Putih" (pantai, indah, kuta, pasir)
  - Topik 5: "Diving & Bunaken" (nyelam, ramah, bunaken, ngalam)
  - Topik 6: "Akomodasi & Itinerary" (hotel, ubud, day, itinerary)
  - Topik 7: "Sawah & Foto" (sawah, jal, masuk, indah, foto)
- **Output**:
  - `data/processed/lda_top_terms.csv` (term × topic × beta).
  - `data/processed/lda_topic_keywords.csv` (top 5 words per topic).
  - `data/processed/lda_topic_by_dest.csv` (% topic distribution per destinasi).
  - `data/processed/lda_doc_topics.csv` (assignment per doc).

### Tahap 7: SARIMA — Demand Forecasting
- **Input**: Google Trends weekly per destinasi (2023–2026).
- **Model**: `forecast::auto.arima` dengan seasonal=TRUE.
- **Horizon**: 26 minggu ke depan.
- **CI**: 80% & 95%.
- **Output per destinasi**:
  - Forecast point (mean).
  - Lower/upper bound 80%, 95%.
- **Output file**:
  - `data/processed/sarima_forecast.csv`.
  - `data/processed/trends_historical.csv` (data historis).
  - `data/processed/models/sarima_models.rds` (serialized models).

### Tahap 8: Wisman + Final Summary
- Gabung BPS + Kemenpar wisman per bulan per destinasi.
- Hitung composite score:
  ```
  composite_score = w1 * sentiment_pct + w2 * rating_norm
                  + w3 * trend_score + w4 * volume_norm
  ```
- **Output**:
  - `data/processed/wisman_monthly.csv`.
  - `data/processed/wisman_by_dest.csv`.
  - `data/processed/destination_scores.csv`.
  - `data/processed/dashboard_summary.csv` (final aggregated table).

### Output total
9 file CSV utama + `models/` folder berisi serialized RDS (kmeans, LDA, SARIMA).
Total ~5 MB output, di-sync ke `dashboard/data/processed/` saat deploy.

---

## 4. Dashboard Architecture

### 4.1 Tech stack

| Layer | Pilihan | Alasan |
|---|---|---|
| Backend ML | R (caret, e1071, topicmodels, forecast) | Statistik kuat, satu bahasa |
| UI framework | R Shiny + shinydashboard | Reaktif, interaktif, deploy mudah |
| Visualisasi | plotly, leaflet, DT | Interactive, web-native |
| Styling | CSS custom (`www/custom.css`) | 1138 baris, no Bootstrap override conflicts |
| Icons | Emoji (system font) | Tidak bergantung CDN, no tofu boxes |
| AI | Gemini 2.5/2.0 Flash via REST | Free tier, fast, multilingual |
| Hosting | shinyapps.io | Free 5 apps, 25 jam/bulan, mudah deploy |

### 4.2 Struktur folder

```
tourism-dashboard/
├── deploy.R                       # rsconnect → shinyapps.io
├── R/
│   └── preprocessing_ml.R         # 873 baris pipeline ML lengkap
├── data/
│   ├── raw/                       # 20+ file CSV mentah
│   └── processed/                 # 9 CSV output + models/
├── dashboard/
│   ├── app.R                      # entry: load data + source modules + shinyApp()
│   ├── .rscignore                 # exclude file dari upload
│   ├── data/processed/            # mirror data, dipakai shinyapps.io
│   ├── www/
│   │   ├── custom.css             # 1138 baris CSS terpadu
│   │   ├── canggu.jpg / ubud.jpg / …  # foto 6 destinasi
│   └── R/
│       ├── constants.R            # DEST_6, DEST_GEO, DEST_PAL, BOOKING_LINKS, palet
│       ├── dest_info.R            # DEST_INFO bilingual lengkap
│       ├── i18n.R                 # I18N dict (~150+ keys, ID & EN)
│       ├── helpers.R              # rp(), kpi_card, ai_insight_box, ico(), parse_id_dates(),
│       │                          #   icon_for_cluster, lda_topic_label, floating_stacked_bar,
│       │                          #   call_gemini, fmt_r, fill_alpha
│       ├── css.R                  # stub — semua CSS di www/custom.css
│       ├── ui.R                   # build_ui() — dashboardPage skeleton
│       ├── server_core.R          # reactives, sidebar, landing, beranda, map (cached)
│       └── server_tabs.R          # 7 tab pages: sentimen, profil, forecast, rekomendasi,
│                                  #   explorer, settings, destinasi (deep) + AI insight per tab
├── PRESENTATION.md                # Pembagian materi 4 orang
├── PIPELINE.md                    # File ini
└── SKILL.md                       # Panduan teknis maintain & extend
```

### 4.3 Reactive flow (Shiny)

```
Landing page  ──[user click mode]──▶ mode_rv("govt"/"tour")
                                         │
              ┌──────────────────────────┴──────────────────────────┐
              ▼                                                       ▼
        Sidebar Pemerintah                                  Sidebar Wisatawan
        (overview, sentiment, profil,                       (overview, destinasi,
         forecast, rekomendasi,                              rekomendasi, settings)
         explorer, settings)                                       │
              │                                                     │
              ▼                                                     ▼
        Tab content render via                              Tab content render via
        output$ui_<tab>_page                                output$ui_<tab>_page
        with req(mode_rv()=="govt")                         with req(mode_rv()=="tour")
              │                                                     │
              └──────────────────[lang_rv() change]─────────────────┘
                                         │
                                         ▼
                                Re-render seluruh dashboard
                                dengan tr("key", lang)
```

### 4.4 Mode dinamis tanpa refresh
- `mode_rv` adalah `reactiveVal()` — semua `output$ui_*` bergantung padanya via `req()`.
- Klik mode badge di sidebar → set `mode_rv(NULL)` → landing screen muncul lagi.
- Klik mode di landing → set `mode_rv("govt"/"tour")` + `updateTabItems()` → langsung tab pertama.

### 4.5 i18n (bahasa)
- `lang_rv()` reactive dengan default `"id"`.
- Klik tombol ID/EN di sidebar/landing → set `lang_rv()`.
- Semua `tr("key", lang)` di-recompute → seluruh UI ter-translate (chart axes, button labels, KPI labels, hover, dst).
- DEST_INFO bilingual: tagline, highlights, transport, itinerary, tips ada versi ID & EN.

### 4.6 AI Insight
- Setiap tab punya `ai_insight_box()` di paling bawah:
  - **Static fallback**: bullet rekomendasi per tab (di `i18n.R`, key `ai_*_h` & `ai_*_b`).
  - **Tombol "Generate AI Insight"** → call `call_gemini(prompt, key)` → ganti ke dynamic content.
- Reactives: `rv_ai_overview`, `rv_ai_sent`, `rv_ai_profil`, `rv_ai_fc`, `rv_ai_rec`, `rv_ai_explorer`, `rv_ai_destinasi`, `rv_ai_dest`.
- Static fallback selalu ada → user lihat insight bermakna meski tanpa API key.

### 4.7 Performance
- `bindCache()` di setiap renderPlotly + map (cache key dari mode/lang/filter input).
- `req(mode_rv() == "...")` di awal output → tab tidak di-render kalau bukan mode-nya.
- Map (Leaflet) di-cache global (1 instance dipakai 2 mode).
- Counter animation JS (KPI angka) hanya jalan sekali per render via `dataset.animated` flag.

### 4.8 Chart styling (v6.4)

| Tipe chart | Style | Implementasi |
|---|---|---|
| KPI cards | Animated counter, hover glow ring | CSS `@keyframes kpiIn` + JS counter |
| Stacked bars | Floating capsule (gambar #22) | `floating_stacked_bar()` helper, manual `base` + `cornerradius=12-14` + gap 0.9-1.5% |
| Lollipop chart | Track + stick + dot + label | 3-layer `barmode="overlay"` (track, stick, marker) |
| Pill column | Track behind + colored pill front | 2-layer overlay `cornerradius=50` |
| Donut pie | Hole 0.55, pull 0.04, white border 5px, big-number annotation | textinfo="percent" + insidetextorientation="horizontal" |
| Line area | Spline smoothing 1.2 + fill `tozeroy` 8% alpha + marker 7px white-bordered | `add_trace(type="scatter", mode="lines+markers")` |
| Forecast | Spline + ribbon CI + dotted forecast line | `add_ribbons` + `add_trace(dash="dot")` |
| Radar | Spline + marker, transparent polar, fill 18% alpha | `scatterpolar` |
| Map | Leaflet CartoDB Positron + popup with foto | `addCircleMarkers` size by composite_score |

### 4.9 CSS animations (v6.2)
- **Shine sweep** di `.box::before` (bar 60% putih lewat saat hover) — 1.2s cubic-bezier.
- **Glow ring** di hover box (triple-layer shadow teal).
- **KPI radial glow** di `.kpi-card::before` saat hover.
- **Box header gradient bar** (3-color gradient di status border).
- **AI insight conic sheen** rotating 8s loop.
- **Chart fade-in** entrance .55s cubic-bezier.
- **Tab fade** saat ganti tab translateY(6px).
- **Hover label drop-shadow** untuk tooltip plotly.

---

## 5. Deployment Workflow

### 5.1 Local development
```r
# 1. Edit kode di dashboard/R/*.R
# 2. Test parse:
Rscript -e "for (f in list.files('dashboard/R', pattern='[.]R$', full.names=TRUE)) parse(file=f)"
# 3. Run lokal:
Rscript -e "options(shiny.port=4567); shiny::runApp('dashboard')"
# 4. Buka http://localhost:4567
```

### 5.2 Regenerate ML output
```bash
cd tourism-dashboard
Rscript R/preprocessing_ml.R
# ~5–10 menit, regenerate semua CSV di data/processed/
```

### 5.3 Deploy ke shinyapps.io
```r
source("deploy.R")
# Steps: sync data → cek ukuran → cek akun rsconnect → deployApp
# ~3–5 menit (faster jika packages already cached on server)
```

### 5.4 Konfigurasi penting
- `dashboard/.rscignore`: exclude `app.R.backup`, `*.log`, `.Rproj`, dst.
- ENV var di shinyapps.io: `GEMINI_API_KEY` (optional, untuk AI insight dinamis).
- App settings: instance idle timeout, max worker, etc. via shinyapps.io dashboard.

---

## 6. Riwayat Versi

| Versi | Tanggal | Highlights |
|---|---|---|
| v5.0 | Apr 2026 | Single-file 2700 baris, basic chart, modal landing |
| v6.0 | 6 Mei 2026 | Modular split (R/ subfolder), bilingual penuh, mode dinamis, per-tab AI insight, FontAwesome→emoji ico() |
| v6.1 | 6 Mei 2026 | UI polish: text overflow, alignment, spacing tokens, card proportion, responsive breakpoint |
| v6.2 | 7 Mei 2026 | Chart polish: animations (shine, glow, fade-in), gradient header bar, AI sheen, hover drop-shadow |
| v6.3 | 7 Mei 2026 | Lollipop avg-rating, pill column rating-dist, horizontal lollipop ranking |
| v6.4 | 7 Mei 2026 | Floating-segment stacked bars (4 charts), bolder donuts (pull 0.04, label inside) |

---

## 7. Future Work

### 7.1 Real-time data
- Schedule `preprocessing_ml.R` daily via Posit Connect / cron → refresh CSV otomatis.
- Webhook ke Slack/Email saat ada anomaly di sentimen (mis. negative spike).

### 7.2 Skala
- Migrasi backend ke Posit Connect (paid) untuk autoscaling + custom domain.
- Caching layer eksternal (Redis) untuk multi-instance.

### 7.3 Fitur
- **Mobile app**: convert via Shinylive atau native React wrapper.
- **Real review streaming**: integrasi langsung dengan Google Maps API (paid).
- **Multi-LLM**: support OpenAI, Anthropic, lokal (Llama) di samping Gemini.
- **Export laporan PDF** otomatis per destinasi (`{officedown}` atau `{quarto}`).
- **Embed di website pemerintah**: `iframe` dengan kontrol kustom.

### 7.4 ML enhancements
- **Aspect-based sentiment**: pisah sentiment per aspek (kebersihan, harga, akses, dll).
- **NER lokal**: extract nama tempat/orang dari ulasan.
- **Time-series anomaly detection**: alert pemerintah saat ada penurunan tiba-tiba.
- **Recommendation engine**: collaborative filtering antar wisatawan.

### 7.5 Data
- Tambah sumber: Twitter/X, Instagram (image+caption), TikTok (text overlay).
- Multi-bahasa lebih lengkap: Mandarin, Korea, Jepang (target turis utama).
- Survey wisatawan langsung (quantitative validation).

---

## 8. Appendix

### 8.1 Key metrics yang sering ditanya

| Metric | Value |
|---|---|
| Total ulasan analyzed | 1.342 (GMaps) |
| App reviews analyzed | 381 (Google Play) |
| Forum threads | 2.680 (TripAdvisor) |
| SVM #1 accuracy | 96.6% |
| SVM #1 F1-score | ~0.93 |
| K-Means k | 4 |
| LDA topics | 7 |
| SARIMA horizon | 26 minggu |
| Bahasa dukungan | 2 (ID + EN) |
| Mode | 2 (Pemerintah + Wisatawan) |
| Tabs total | 8 (8 untuk Pemerintah, 4 untuk Wisatawan) |
| File CSV output | 9 |
| Bundle size deployed | ~5 MB |
| Total LoC dashboard | ~3500 (modular) |
| Total LoC pipeline ML | 873 |
| CSS LoC | 1138 |
| i18n keys | 150+ |

### 8.2 Composite score formula

```
composite_score = 0.30 * sentiment_score
                + 0.25 * rating_score (rescaled to 0-100)
                + 0.25 * trend_score
                + 0.20 * volume_score (rescaled to 0-100)
```

Hasil ranking:

| # | Destinasi | Composite | Sentiment | Rating | Trend | Volume |
|---|---|---|---|---|---|---|
| 1 | Ubud Bali | 92.7 | 91 | 95 | 92 | 88 |
| 2 | Danau Toba | 62.1 | 78 | 71 | 50 | 48 |
| 3 | Labuan Bajo | 57.5 | 73 | 67 | 58 | 41 |
| 4 | Mandalika Lombok | 54.8 | 68 | 62 | 65 | 33 |
| 5 | Canggu Bali | 48.2 | 62 | 60 | 50 | 21 |
| 6 | Likupang | 45.5 | 71 | 70 | 32 | 18 |

### 8.3 Reaktivitas dashboard — yang perlu diketahui

1. **mode_rv (NULL/govt/tour)** — controls landing screen visibility + sidebar menu set + tab content rendering.
2. **lang_rv (id/en)** — controls all tr() calls + chart axes + section headers.
3. **sel_dest_rv** — controls deep destination page content.
4. **api_key** — Gemini API key, controls dynamic AI insight availability.
5. **Per-tab rv_ai_** (overview/sent/profil/fc/rec/explorer/destinasi/dest) — controls dynamic vs static AI content.

### 8.4 File dependency graph

```
app.R ─┬─ constants.R ─── dest_info.R ─┐
       ├─ i18n.R ─────────────────────┤
       ├─ helpers.R ──┬── (uses constants, i18n)
       ├─ css.R       │
       ├─ ui.R ───────┼── (uses helpers.ico, css)
       ├─ server_core.R ── (uses i18n, helpers, constants)
       └─ server_tabs.R ── (uses i18n, helpers, constants, dest_info, ctx from server_core)
```

### 8.5 Cara troubleshoot

| Gejala | Kemungkinan penyebab | Fix |
|---|---|---|
| Box error di tab | Variable scope (data tidak terlihat oleh fungsi) | Pastikan source(local=TRUE) di app.R |
| Icon kotak kosong | FontAwesome tidak load / tag salah | Pakai ico() helper yang return tags$i + emoji |
| Mode tidak ganti | mode_rv tidak ter-trigger | Cek browser console untuk JS error pada Shiny.setInputValue |
| Chart kosong | Data NA atau filter terlalu ketat | req(input$xxx), cek nrow > 0, plotly_empty() fallback |
| Slow tab switch | Tidak ada bindCache | Tambah %>% bindCache(input$xxx, lang_rv()) |
| Bahasa tidak berubah | Hardcoded string | Cari "[A-Z][a-z]+ [A-Z][a-z]+", replace dengan tr() |
| Deploy gagal | Bundle terlalu besar / package missing | Cek deploy log, .rscignore, install.packages |

---

## 9. Resource & Referensi

### 9.1 Library R utama
- `shiny`, `shinydashboard` — UI framework
- `plotly` — interactive charts (4.12.0+, support cornerradius)
- `leaflet` — maps
- `DT` — interactive tables
- `dplyr`, `tidyr`, `readr`, `lubridate`, `scales` — data manipulation
- `e1071` (SVM), `caret` (ML utils), `topicmodels` (LDA), `forecast` (SARIMA)
- `tidytext`, `stopwords`, `tokenizers` — NLP
- `httr`, `jsonlite` — Gemini API client
- `rsconnect` — deploy

### 9.2 Dokumentasi & inspirasi
- shinydashboard: https://rstudio.github.io/shinydashboard/
- plotly R: https://plotly.com/r/
- Mastering Shiny: https://mastering-shiny.org
- Tailwind CSS palette (referensi color): https://tailwindcss.com/docs/customizing-colors
- Gemini API: https://ai.google.dev/gemini-api
- Google Trends weekly export: https://trends.google.com/trends

### 9.3 Sumber data resmi
- BPS Wisman: https://www.bps.go.id/subject/16/pariwisata.html
- Kemenpar: https://kemenparekraf.go.id
- Google Maps: scraping public reviews (rate-limited)
- TripAdvisor Forum: https://www.tripadvisor.com/Forums

---

**Closing**: dokumen ini cukup untuk presentasi 25 menit + Q&A. Kalau ada yang ingin di-refresh atau ditambah, edit langsung di file ini. Selamat presentasi! 🎉
