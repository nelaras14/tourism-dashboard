# SKILL.md — Smart Tourism Dashboard Indonesia

Panduan teknis untuk maintain & extend dashboard ini. Baca ini setiap kali mau ngoprek.

## TL;DR

- **Stack**: R 4.5+, Shiny + shinydashboard, plotly, leaflet, DT, fontawesome v6, Gemini 2.5/2.0 Flash.
- **Entry**: `dashboard/app.R` (kecil, hanya orchestrator). Logic ada di `dashboard/R/`.
- **Deploy**: `source("deploy.R")` dari root project. Live di `https://5ev0cr-ahmad0aqiil-farras.shinyapps.io/smart-tourism-id/`.
- **Pipeline ML**: `Rscript R/preprocessing_ml.R` (regenerate semua CSV di `data/processed/`).

## Struktur folder

```
tourism-dashboard/
├── deploy.R               # rsconnect::deployApp() ke shinyapps.io
├── R/preprocessing_ml.R   # pipeline ML lengkap (SVM x2, KMeans, LDA, SARIMA)
├── data/processed/        # output pipeline (CSV) → dicopy ke dashboard/ saat deploy
├── dashboard/
│   ├── app.R              # entry point — load data, source modules, shinyApp()
│   ├── .rscignore         # exclude file dari upload
│   ├── data/processed/    # cermin data, dipakai shinyapps.io
│   ├── www/               # foto destinasi (canggu.jpg, ubud.jpg, dst)
│   └── R/
│       ├── constants.R    # DEST_6, DEST_GEO, DEST_PAL, BOOKING_LINKS, MAPS_LINKS, palet
│       ├── dest_info.R    # DEST_INFO bilingual (tagline, hotel, itinerary, tips per dest)
│       ├── i18n.R         # I18N dictionary (id+en) — SEMUA string user-facing
│       ├── helpers.R      # rp() plotly theme, kpi_card, ai_insight_box, Gemini call,
│       │                  #   icon_for_cluster (fix Petualang Alam icon),
│       │                  #   lda_topic_label (label LDA topik dari top_words)
│       ├── css.R          # CSS string tunggal — tidak ada duplikasi
│       ├── ui.R           # build_ui() — dashboardPage skeleton (uiOutput per tab)
│       ├── server_core.R  # reactives, sidebar, landing, beranda, map (cached)
│       └── server_tabs.R  # sentiment, profil, forecast, rekomendasi, explorer,
│                          #   settings, destinasi (deep page) + AI insight per tab
└── SKILL.md               # file ini
```

## Konvensi penting

### 1. Bahasa (i18n)
- **Aturan**: setiap string user-facing wajib lewat `tr("key", lang_rv())` — jangan hardcode.
- Kalau perlu string baru: tambah ke `I18N$id` dan `I18N$en` di `R/i18n.R`, baru pakai `tr("key", lang)`.
- DEST_INFO (tagline, highlights, itinerary) bilingual via `di(d, "field", lang)` di `dest_info.R`.

### 2. Mode tampilan
- `mode_rv()` reactive: `NULL` (landing) | `"govt"` (Pemerintah) | `"tour"` (Wisatawan).
- Klik mode-badge di sidebar → set `mode_rv(NULL)` → landing screen muncul lagi (full-screen panel, bukan modal — tidak ada artifact white box).
- Sidebar menu auto-filter via `menu_specs` di `server_core.R` (field `show=c("govt","tour")`).
- Re-render dinamis (TIDAK perlu refresh): semua `output$ui_*_page` pakai `req(mode_rv() == "...")`.

### 3. Per-tab AI Insight (Gemini)
- Setiap tab punya 1 `ai_insight_box(heading, static_bullets, dynamic_text, btn_id)` di paling bawah.
- Static fallback selalu tersedia → user lihat insight bermakna meski tanpa API key.
- Kalau klik "Generate AI Insight" → call Gemini → ganti ke dynamic content.
- Reactives: `rv_ai_overview`, `rv_ai_sent`, `rv_ai_profil`, `rv_ai_fc`, `rv_ai_rec`, `rv_ai_explorer`, `rv_ai_destinasi`, `rv_ai_dest`.

### 4. Performa
- `bindCache()` dipakai di renderPlotly + map untuk hindari re-compute saat ganti tab.
- `req(mode_rv() == "...")` di awal output → tab tidak dirender kalau bukan mode-nya.
- Kalau tambah chart baru: WAJIB tambahkan `bindCache()` di akhir.

### 5. Icon (FontAwesome)
- CSS @import FA6 dari `cdnjs.cloudflare.com` di awal `css.R`.
- `library(fontawesome)` di app.R → shiny `icon()` pakai FA6 prefix.
- Icon nama harus FA6: `house`, `umbrella-beach`, `face-smile`, `chart-line`, dll.
- Kalau icon kosong (tofu): cek nama valid di https://fontawesome.com/icons.

### 6. Cluster icon (fix "Petualang Alam")
- `icon_for_cluster(label)` di `helpers.R`: keyword-based mapping (bukan by index).
- Kalau cluster baru: tambah pattern di `icon_for_cluster()` & `color_for_cluster()`.

### 7. LDA topic label
- `lda_topic_label(top_words, lang)` di `helpers.R`: derive label readable dari top_words.
- `TOPIC_LABEL_MAP` punya 9 pattern. Kalau topik baru tidak match → fallback ambil 2 keyword pertama.
- `build_topic_labels(lda_keywords, lang)` produces named char vector (`names = topic_id`, `value = label`).

### 8. Modern chart styling
- Selalu pipe ke `rp()` (helpers.R) — sets transparent bg, Inter font, smooth transitions, modern hover.
- Color palette: `DEST_PAL`, `SENT_COLS`, `CLUSTER_PAL`, `TOPIC_PAL` di `constants.R`.
- Modern palette: teal `#0F766E`, sky `#0EA5E9`, violet `#8B5CF6`, emerald `#10B981`, coral `#F43F5E`, amber `#F59E0B`, orange `#F97316`.

## Workflow umum

### Tambah field baru ke DEST_INFO
1. Edit `R/dest_info.R` → tambah field baru (bilingual list).
2. Akses via `di(d, "field_name", lang)`.

### Tambah tab baru
1. Edit `R/i18n.R` → tambah `menu_xxx` di id+en.
2. Edit `R/server_core.R` → tambah ke `menu_specs` list.
3. Edit `R/ui.R` → tambah `tabItem(tabName="xxx", uiOutput("ui_xxx_page"))` di `tabItems()`.
4. Edit `R/server_tabs.R` → tambah `output$ui_xxx_page <- renderUI({...})` + chart outputs.

### Tambah AI insight di tab baru
1. Tambah reactiveVal di `server_core.R`: `rv_ai_xxx <- reactiveVal(NULL)` + return ke ctx.
2. Tambah static text di `i18n.R`: `ai_xxx_h`, `ai_xxx_b` (bullet vector).
3. Di tab UI taruh `ai_insight_box(heading=tr("ai_xxx_h",lang), static_bullets=tr("ai_xxx_b",lang), dynamic_text=rv_ai_xxx(), btn_id="btn_ai_xxx", btn_label=tr("btn_ai_gen",lang))`.
4. Tambah `observeEvent(input$btn_ai_xxx, {...})` yang call_gemini(prompt, key) → rv_ai_xxx(result).

### Update palet warna
1. Edit `constants.R` (`DEST_PAL`, `TOPIC_PAL`, dll).
2. Edit `css.R` (`:root` block).
3. Restart Shiny.

### Generate ulang data ML
```r
Rscript R/preprocessing_ml.R     # ~5–10 menit
source("deploy.R")               # sync ke dashboard/ + deploy
```

### Deploy ke shinyapps.io
```r
source("deploy.R")
# atau: rsconnect::deployApp("dashboard")
```

Live URL: `https://5ev0cr-ahmad0aqiil-farras.shinyapps.io/smart-tourism-id/`

## Troubleshooting

### "App not responding" saat ganti tab
- Cek apakah chart pakai `bindCache()`. Tanpa cache, plotly re-render setiap kali.
- Pastikan `req(mode_rv() == "...")` ada di awal output renderer.

### Icon kotak kosong (tofu)
- Cek browser DevTools → Network → cari `font-awesome` request. Kalau gagal load = CDN diblokir.
- Workaround: bundle FA local via `fontawesome::fa_html_dependency()` lalu inject di tags$head.

### Bahasa tidak ganti penuh
- Cari hardcoded string. Search regex `"[A-Z][a-z]+ [A-Z][a-z]+"` di file UI/server.
- Pastikan semua `tr("key", lang)`, bukan `tr("key", "id")`.

### Chart kosong
- Cek `nrow(<dataframe>) > 0`. Kalau 0 → return `plotly_empty()`.
- Cek input/filter — `req(input$xxx)` untuk gating.

### Modal landing muncul terus
- `set_mode` reactive harus dipanggil. Cek browser console untuk JS errors.

### Deploy gagal di shinyapps.io
- Cek `deploy.R` log line "X file disalin (Y gagal)" — Y harus 0.
- Cek bundle size < 100MB (kalau > maka rsconnect tolak).
- Cek `.rscignore` mengexclude `app.R.backup` dan `*.log`.

## Resource referensi (untuk improvements lanjutan)

- **Modern Shiny**: bs4Dash, bslib (Bootstrap 5), shinyWidgets — alternatif shinydashboard.
- **Plotly themes**: https://plotly-r.com/animating-views.html (animation_opts).
- **Color palettes**: Tailwind CSS `slate`, `emerald`, `sky`; IBM data-viz; Stripe Blurple.
- **R Shiny perf**: `mastering-shiny.org/performance.html` — bindCache, bindEvent, req.
- **Gemini API**: https://ai.google.dev/gemini-api — model `gemini-2.5-flash` default.
- **FontAwesome 6 icon search**: https://fontawesome.com/icons.

## Riwayat besar

- **v5.0** (Apr 2026): single-file app.R 2700+ baris. Banyak inline CSS duplikat, hardcoded id-only text, modal landing dengan white-box artifact, icon Petualang Alam salah, LDA chart pakai angka.
- **v6.0** (Mei 2026): full modular split (`R/` subfolder), bilingual penuh, mode dinamis tanpa refresh, per-tab AI insight, LDA label dari top_words, cluster icon by keyword, FontAwesome 6 explicit, bindCache untuk performa, modern color palette.
