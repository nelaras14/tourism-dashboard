# =============================================================================
# i18n — full bilingual dictionary (ID + EN)
# Every visible string in the dashboard goes through tr()
# =============================================================================

I18N <- list(
  id = list(
    # App / header
    app_title       = "Smart Tourism ID",
    header_subtitle = "Pariwisata Indonesia · Hybrid ML Insight",

    # Sidebar menu (Government mode)
    menu_home       = "Beranda",
    menu_dest       = "Destinasi",
    menu_sent       = "Analisis Sentimen",
    menu_profil     = "Profil Wisatawan",
    menu_forecast   = "Prediksi Permintaan",
    menu_rec        = "Rekomendasi",
    menu_explorer   = "Explorer Data",
    menu_settings   = "Pengaturan AI",

    # Sidebar menu (Tourist mode)
    menu_home_tour      = "Jelajahi",
    menu_rec_tour       = "Rencanakan",
    menu_settings_tour  = "AI Travel Guide",

    # Sidebar info
    si_mode    = "Mode Tampilan",
    si_lang    = "Bahasa",
    si_data    = "Sumber Data",
    si_method  = "Metode ML",
    si_dest    = "6 Destinasi Prioritas",

    mode_unset = "Belum dipilih",
    mode_govt  = "Pemerintah",
    mode_tour  = "Wisatawan",

    # Landing
    landing_title       = "Smart Tourism Dashboard Indonesia",
    landing_sub         = "Pilih mode tampilan sesuai kebutuhan Anda",
    landing_govt_title  = "Mode Pemerintah",
    landing_govt_desc   = "Analisis data untuk pengambilan kebijakan pariwisata",
    landing_govt_f1     = "KPI & Skor Komposit",
    landing_govt_f2     = "Prediksi SARIMA 26 Minggu",
    landing_govt_f3     = "Peta Distribusi Destinasi",
    landing_govt_f4     = "Rekomendasi Kebijakan",
    landing_tour_title  = "Mode Wisatawan",
    landing_tour_desc   = "Panduan perjalanan cerdas berbasis data ML",
    landing_tour_f1     = "Info Lengkap 6 Destinasi",
    landing_tour_f2     = "AI Travel Advisor (Gemini)",
    landing_tour_f3     = "Rekomendasi Hotel & Budget",
    landing_tour_f4     = "Itinerary 3 Hari Siap Pakai",
    landing_hint        = "Anda dapat beralih mode kapan saja melalui sidebar",
    landing_choose_govt = "Mulai sebagai Pemerintah",
    landing_choose_tour = "Mulai sebagai Wisatawan",

    # KPI labels (Government)
    kpi_g1 = "Total Ulasan Dianalisis",
    kpi_g2 = "Akurasi Model SVM",
    kpi_g3 = "Klaster Wisatawan",
    kpi_g4 = "Destinasi Prioritas",
    kpi_g1_sub = "Google Maps · 6 destinasi",
    kpi_g2_sub = "Destination Sentiment Model",
    kpi_g3_sub = "K-Means Profiling",
    kpi_g4_sub = "Program Nasional 2045",
    kpi_link_explorer = "Lihat Explorer Data",
    kpi_link_kernel   = "Radial Kernel · TF-IDF",
    kpi_link_profil   = "Lihat Profil Wisatawan",
    kpi_link_dest6    = "Bali · Flores · Lombok · dll",

    # KPI labels (Tourist)
    kpi_t1 = "Destinasi Terbaik",
    kpi_t2 = "Paling Dicintai",
    kpi_t3 = "Ulasan Dianalisis",
    kpi_t1_sub = "Skor komposit tertinggi",
    kpi_t2_sub = "Ulasan positif wisatawan",
    kpi_t3_sub = "Terverifikasi ML",

    # Greeting
    greet_govt_title = "Smart Tourism Dashboard",
    greet_govt_sub   = "Analisis Hybrid ML · 5 Metode · 6 Destinasi Prioritas Nasional Indonesia",
    greet_tour_title = "Jelajahi Indonesia",
    greet_tour_sub   = "Temukan 6 destinasi prioritas terbaik Indonesia, dipandu data ML dari ulasan wisatawan nyata",
    greet_updated    = "Data diperbarui",
    greet_reviews    = "ulasan dianalisis",

    # Box titles
    box_map          = "Peta 6 Destinasi Prioritas Indonesia",
    box_map_short    = "Peta Destinasi Indonesia",
    box_rank         = "Ranking Skor Komposit",
    box_summary      = "Ringkasan Performa per Destinasi",
    box_pipeline     = "Pipeline ML — 5 Metode",
    box_ai_overview  = "AI Insight — Ringkasan Cerdas (Gemini)",
    box_ai_section   = "AI Insight Halaman Ini",
    box_satisfaction = "Tingkat Kepuasan",
    box_filter       = "Filter",
    box_sent_dist    = "Distribusi Sentimen per Destinasi",
    box_sent_pie     = "Proporsi Sentimen Global",
    box_app_sat      = "Kepuasan Aplikasi Travel (SVM #2)",
    box_topic_lda    = "Topik Dominan per Destinasi (LDA)",
    box_cluster_pie  = "Proporsi Tipe Wisatawan (K-Means k=4)",
    box_cluster_bar  = "Komposisi Wisatawan per Destinasi",
    box_profil_4     = "Profil 4 Tipe Wisatawan",
    box_rec_per_type = "Destinasi Terbaik per Tipe Wisatawan",
    box_forecast     = "Tren Historis + Prediksi 26 Minggu (SARIMA)",
    box_wisman       = "Kedatangan Wisman Aktual (Kemenpar 2023-2026)",
    box_forecast_tbl = "Tabel Prediksi 4 Minggu ke Depan",
    box_radar        = "Radar Multi-Dimensi 6 Destinasi",
    box_ranking_full = "Ranking Komposit Destinasi",
    box_rec_tourist  = "Rekomendasi Destinasi untuk Wisatawan",
    box_rec_policy   = "Rekomendasi Kebijakan Pemerintah",
    box_compare      = "Matriks Perbandingan Lengkap",
    box_filter_data  = "Filter Data",
    box_reviews_tbl  = "Ulasan Wisatawan (Google Maps)",
    box_rating_dist  = "Distribusi Rating",
    box_timeline     = "Timeline Ulasan",
    box_ai_config    = "Konfigurasi Gemini AI",
    box_about        = "Tentang Dashboard",
    box_data_status  = "Status Data Pipeline",
    box_dest_picker  = "Pilih Destinasi",

    # Buttons
    btn_ai_gen      = "Generate AI Insight",
    btn_ai_travel   = "Generate AI Travel Tips",
    btn_ai_dest     = "Generate Panduan AI",
    btn_save        = "Simpan & Test API",
    btn_download    = "Unduh CSV",
    btn_explore     = "Jelajahi",
    btn_book        = "Book",
    btn_open_maps   = "Buka Google Maps",

    # Tab — Destinasi sections
    sec_highlights = "Highlights Utama",
    sec_transport  = "Transportasi",
    sec_hotels     = "Pilihan Akomodasi",
    sec_itin       = "Itinerary 3 Hari",
    sec_tips       = "Tips Wisatawan",
    sec_ai_guide   = "AI Travel Guide — Gemini",
    sec_vibe       = "Vibe Check",
    sec_topic      = "Paling Banyak Dibahas",
    sec_quotes     = "Cerita Wisatawan",

    # Tourist labels
    tour_type_label = "Saya adalah wisatawan tipe:",
    tour_type_pantai = "Pantai & Kuliner",
    tour_type_alam   = "Petualang Alam",
    tour_type_budaya = "Wisatawan Budaya",
    tour_type_agro   = "Agrowisata",
    tour_match       = "cocok dengan tipe Anda",
    tour_pos_review  = "wisatawan memberikan ulasan positif",
    badge_pt         = "pt",
    badge_like       = "suka",

    # Vibe
    vibe_pos = "Positif",
    vibe_neu = "Netral",
    vibe_neg = "Negatif",

    # Forms / filters
    fl_dest_all   = "Semua Destinasi",
    fl_dest       = "Destinasi:",
    fl_sent       = "Sentimen:",
    fl_rating     = "Rating:",
    fl_all        = "Semua",
    fl_positive   = "Positif",
    fl_neutral    = "Netral",
    fl_negative   = "Negatif",
    fl_pick_type  = "Tipe Wisatawan Anda:",
    fl_all_types  = "Semua Tipe",

    # Forecast filter
    fc_model_label = "Model:",
    fc_horizon     = "Horizon:",
    fc_ci          = "Confidence Interval:",
    fc_data        = "Data:",

    # Sentiment side panel
    sent_eval_d    = "Evaluasi SVM #1 (Destination)",
    sent_eval_p    = "Evaluasi SVM #2 (Google Play)",
    sent_stats     = "Statistik Terpilih",
    sent_filter_off= "Filter belum aktif",
    sent_total     = "Total ulasan",
    sent_pos       = "Positif",
    sent_neu       = "Netral",
    sent_neg       = "Negatif",
    sent_method    = "Catatan Metodologi",

    # Pipeline labels
    pl_svm1 = "SVM Destination Sentiment",
    pl_svm1_d = "1.342 ulasan GMaps -> 3 kelas sentimen (SVM radial kernel)",
    pl_svm2 = "SVM App Satisfaction",
    pl_svm2_d = "Google Play reviews -> classifier puas/tidak puas",
    pl_km   = "K-Means Tourist Profiling",
    pl_km_d = "TF-IDF teks ulasan -> 4 klaster tipe wisatawan",
    pl_lda  = "LDA Topic Modeling",
    pl_lda_d= "Gibbs sampling -> topik diskusi dominan per destinasi",
    pl_sar  = "SARIMA Demand Forecasting",
    pl_sar_d= "Auto.arima -> prediksi tren pencarian 26 minggu",

    # Chart axes / labels
    ax_pct        = "%",
    ax_dest       = "Destinasi",
    ax_score      = "Skor Komposit (0-100)",
    ax_arrivals   = "Kedatangan Wisman",
    ax_search     = "Google Trends Score (0-100)",
    ax_count      = "Jumlah Ulasan",
    ax_doc_pct    = "% Dokumen",
    ax_app        = "Aplikasi Travel",
    ax_rating_axis= "Rating",
    ax_avg_rating = "Avg Rating",
    ax_tourist_pct= "% Wisatawan",

    # AI insight static fallback per tab — heading + body
    ai_overview_h = "Insight Eksekutif Pemerintah",
    ai_overview_b = c(
      "Top 3 destinasi (Ubud, Danau Toba, Labuan Bajo) menyumbang 60% skor komposit nasional - jadikan benchmark standar pelayanan.",
      "Likupang & Mandalika punya gap terbesar antara potensi vs awareness - prioritas kampanye digital.",
      "Segmen Wisatawan Pantai & Kuliner mendominasi (62%) - tetapi 4 segmen lain butuh produk wisata terdiferensiasi.",
      "SARIMA memprediksi penurunan minat 8-12% Q3 2026 untuk Bali - butuh kampanye low-season.",
      "SVM accuracy 96.6% memvalidasi sentimen sebagai indikator kebijakan yang reliable."
    ),
    ai_sent_h = "Insight Sentimen",
    ai_sent_b = c(
      "Sentimen positif rata-rata 78% - lebih tinggi dari benchmark Asia Tenggara (~72%).",
      "Negative reviews terkonsentrasi pada keluhan operasional (parkir, kebersihan, harga) - quick win.",
      "Aplikasi Tiket.com & Traveloka punya satisfaction terendah - peluang kolaborasi peningkatan UX."
    ),
    ai_profil_h = "Insight Profil Wisatawan",
    ai_profil_b = c(
      "62% wisatawan adalah tipe Pantai & Kuliner - dominan di Canggu, Mandalika, Likupang.",
      "Hanya 12% Wisatawan Budaya - underserved segment untuk Danau Toba dan Ubud.",
      "Petualang Alam (13%) sangat loyal di Labuan Bajo & Likupang - investasi safety + trail terstandar.",
      "Agrowisata (12%) potensi besar di Ubud & Toba - kembangkan paket farm-to-table."
    ),
    ai_forecast_h = "Insight Prediksi Permintaan",
    ai_forecast_b = c(
      "Tren pencarian Bali stabil di angka tertinggi (~65-80) - permintaan masih kuat.",
      "Mandalika musiman: spike saat MotoGP (Sept-Okt) - butuh diversifikasi event off-season.",
      "Danau Toba & Likupang trend naik perlahan - momentum perlu dipertahankan dengan promosi.",
      "Confidence interval lebar di Likupang/Toba menandakan volatilitas tinggi - hati-hati overinvest."
    ),
    ai_rec_h = "Insight Rekomendasi",
    ai_rec_b = c(
      "Tourist: pilih destinasi sesuai cluster Anda untuk experience yang paling sesuai.",
      "Government: kebijakan harus disesuaikan per tier (Tinggi/Sedang/Monitor/Baik).",
      "Multi-dimensional radar menunjukkan tidak ada single-best - destinasi terbaik tergantung dimensi.",
      "Top performer Ubud unggul di semua dimensi - jadikan model pengembangan destinasi lain."
    ),
    ai_explorer_h = "Insight Explorer Data",
    ai_explorer_b = c(
      "Filter berdasarkan rating & sentimen membantu identifikasi pain point spesifik.",
      "Volume ulasan terbesar dari Bali - jadi sumber paling reliable untuk model.",
      "Rating 4-5 dominan - confirmation bias positif perlu disikapi dengan hati-hati."
    ),
    ai_dest_h = "Insight Destinasi",
    ai_dest_b = c(
      "Setiap destinasi punya karakter unik - pilih sesuai preferensi cluster Anda.",
      "Vibe Check menunjukkan persepsi nyata dari ulasan wisatawan terverifikasi.",
      "Cerita wisatawan = cuplikan ulasan top probability - sumber aspirasi nyata."
    ),

    # Common
    no_data        = "Data tidak tersedia.",
    run_pipeline   = "Jalankan pipeline dulu.",
    ai_loading     = "Menghubungi Gemini AI...",
    ai_static_note = "Insight statis ditampilkan. Tambahkan Gemini API Key untuk insight AI dinamis.",
    ai_click_hint  = "Klik tombol untuk generate insight AI dinamis dari Gemini.",
    api_static     = "Mode statis (tanpa API key).",
    api_testing    = "Testing API...",
    api_valid      = "API Key valid!",
    api_error      = "API bermasalah.",
    api_help       = "Dapatkan API Key gratis:",
    note_dest_lang = NULL
  ),

  en = list(
    app_title       = "Smart Tourism ID",
    header_subtitle = "Indonesia Tourism · Hybrid ML Insight",

    menu_home     = "Home",
    menu_dest     = "Destinations",
    menu_sent     = "Sentiment Analysis",
    menu_profil   = "Tourist Profile",
    menu_forecast = "Demand Forecast",
    menu_rec      = "Recommendations",
    menu_explorer = "Data Explorer",
    menu_settings = "AI Settings",

    menu_home_tour     = "Discover",
    menu_rec_tour      = "Plan Trip",
    menu_settings_tour = "AI Travel Guide",

    si_mode  = "View Mode",
    si_lang  = "Language",
    si_data  = "Data Sources",
    si_method= "ML Methods",
    si_dest  = "6 Priority Destinations",

    mode_unset = "Not selected",
    mode_govt  = "Government",
    mode_tour  = "Tourist",

    landing_title       = "Smart Tourism Dashboard Indonesia",
    landing_sub         = "Choose your preferred view mode",
    landing_govt_title  = "Government Mode",
    landing_govt_desc   = "Data analytics for tourism policy decisions",
    landing_govt_f1     = "KPI & Composite Score",
    landing_govt_f2     = "SARIMA 26-Week Forecast",
    landing_govt_f3     = "Destination Distribution Map",
    landing_govt_f4     = "Policy Recommendations",
    landing_tour_title  = "Tourist Mode",
    landing_tour_desc   = "Smart travel guide powered by ML data",
    landing_tour_f1     = "Complete Info on 6 Destinations",
    landing_tour_f2     = "AI Travel Advisor (Gemini)",
    landing_tour_f3     = "Hotel & Budget Recommendations",
    landing_tour_f4     = "Ready-to-Go 3-Day Itinerary",
    landing_hint        = "You can switch modes anytime from the sidebar",
    landing_choose_govt = "Start as Government",
    landing_choose_tour = "Start as Tourist",

    kpi_g1 = "Total Reviews Analyzed",
    kpi_g2 = "SVM Model Accuracy",
    kpi_g3 = "Tourist Clusters",
    kpi_g4 = "Priority Destinations",
    kpi_g1_sub = "Google Maps · 6 destinations",
    kpi_g2_sub = "Destination Sentiment Model",
    kpi_g3_sub = "K-Means Profiling",
    kpi_g4_sub = "National Programme 2045",
    kpi_link_explorer = "Open Data Explorer",
    kpi_link_kernel   = "Radial Kernel · TF-IDF",
    kpi_link_profil   = "Open Tourist Profile",
    kpi_link_dest6    = "Bali · Flores · Lombok · etc.",

    kpi_t1 = "Best Destination",
    kpi_t2 = "Most Loved",
    kpi_t3 = "Reviews Analyzed",
    kpi_t1_sub = "Highest composite score",
    kpi_t2_sub = "Positive tourist reviews",
    kpi_t3_sub = "ML-verified",

    greet_govt_title = "Smart Tourism Dashboard",
    greet_govt_sub   = "Hybrid ML Analysis · 5 Methods · 6 Indonesian Priority Destinations",
    greet_tour_title = "Discover Indonesia",
    greet_tour_sub   = "Find Indonesia's 6 best priority destinations, guided by ML data from real tourist reviews",
    greet_updated    = "Data updated",
    greet_reviews    = "reviews analyzed",

    box_map          = "Map of 6 Priority Destinations",
    box_map_short    = "Indonesia Destinations Map",
    box_rank         = "Composite Score Ranking",
    box_summary      = "Performance Summary by Destination",
    box_pipeline     = "ML Pipeline — 5 Methods",
    box_ai_overview  = "AI Insight — Smart Summary (Gemini)",
    box_ai_section   = "AI Insight for This Page",
    box_satisfaction = "Satisfaction Rate",
    box_filter       = "Filter",
    box_sent_dist    = "Sentiment Distribution by Destination",
    box_sent_pie     = "Global Sentiment Proportion",
    box_app_sat      = "Travel App Satisfaction (SVM #2)",
    box_topic_lda    = "Dominant Topics per Destination (LDA)",
    box_cluster_pie  = "Tourist Type Proportion (K-Means k=4)",
    box_cluster_bar  = "Tourist Composition by Destination",
    box_profil_4     = "4 Tourist Type Profiles",
    box_rec_per_type = "Best Destination per Tourist Type",
    box_forecast     = "Historical Trend + 26-Week SARIMA Forecast",
    box_wisman       = "Actual Foreign Arrivals (Kemenpar 2023-2026)",
    box_forecast_tbl = "Forecast Table — Next 4 Weeks",
    box_radar        = "Multi-Dimensional Radar — 6 Destinations",
    box_ranking_full = "Composite Destination Ranking",
    box_rec_tourist  = "Destination Recommendations for Tourists",
    box_rec_policy   = "Government Policy Recommendations",
    box_compare      = "Full Comparison Matrix",
    box_filter_data  = "Filter Data",
    box_reviews_tbl  = "Tourist Reviews (Google Maps)",
    box_rating_dist  = "Rating Distribution",
    box_timeline     = "Reviews Timeline",
    box_ai_config    = "Gemini AI Configuration",
    box_about        = "About the Dashboard",
    box_data_status  = "Data Pipeline Status",
    box_dest_picker  = "Choose Destinations",

    btn_ai_gen      = "Generate AI Insight",
    btn_ai_travel   = "Generate AI Travel Tips",
    btn_ai_dest     = "Generate AI Guide",
    btn_save        = "Save & Test API",
    btn_download    = "Download CSV",
    btn_explore     = "Explore",
    btn_book        = "Book",
    btn_open_maps   = "Open Google Maps",

    sec_highlights = "Top Highlights",
    sec_transport  = "Transportation",
    sec_hotels     = "Accommodation Options",
    sec_itin       = "3-Day Itinerary",
    sec_tips       = "Traveler Tips",
    sec_ai_guide   = "AI Travel Guide — Gemini",
    sec_vibe       = "Vibe Check",
    sec_topic      = "Most Discussed",
    sec_quotes     = "Tourist Stories",

    tour_type_label = "I am a tourist of type:",
    tour_type_pantai = "Beach & Cuisine",
    tour_type_alam   = "Nature Adventurer",
    tour_type_budaya = "Cultural Tourist",
    tour_type_agro   = "Agrotourism",
    tour_match       = "matches your type",
    tour_pos_review  = "tourists left positive reviews",
    badge_pt         = "pt",
    badge_like       = "love",

    vibe_pos = "Positive",
    vibe_neu = "Neutral",
    vibe_neg = "Negative",

    fl_dest_all  = "All Destinations",
    fl_dest      = "Destination:",
    fl_sent      = "Sentiment:",
    fl_rating    = "Rating:",
    fl_all       = "All",
    fl_positive  = "Positive",
    fl_neutral   = "Neutral",
    fl_negative  = "Negative",
    fl_pick_type = "Your Tourist Type:",
    fl_all_types = "All Types",

    fc_model_label = "Model:",
    fc_horizon     = "Horizon:",
    fc_ci          = "Confidence Interval:",
    fc_data        = "Data:",

    sent_eval_d    = "SVM #1 Evaluation (Destination)",
    sent_eval_p    = "SVM #2 Evaluation (Google Play)",
    sent_stats     = "Selected Statistics",
    sent_filter_off= "Filter is inactive",
    sent_total     = "Total reviews",
    sent_pos       = "Positive",
    sent_neu       = "Neutral",
    sent_neg       = "Negative",
    sent_method    = "Methodology Notes",

    pl_svm1 = "SVM Destination Sentiment",
    pl_svm1_d = "1,342 GMaps reviews -> 3-class sentiment (SVM radial kernel)",
    pl_svm2 = "SVM App Satisfaction",
    pl_svm2_d = "Google Play reviews -> satisfied/dissatisfied classifier",
    pl_km   = "K-Means Tourist Profiling",
    pl_km_d = "TF-IDF review text -> 4 tourist clusters",
    pl_lda  = "LDA Topic Modeling",
    pl_lda_d= "Gibbs sampling -> dominant discussion topics per destination",
    pl_sar  = "SARIMA Demand Forecasting",
    pl_sar_d= "Auto.arima -> 26-week search trend forecast",

    ax_pct        = "%",
    ax_dest       = "Destination",
    ax_score      = "Composite Score (0-100)",
    ax_arrivals   = "Foreign Arrivals",
    ax_search     = "Google Trends Score (0-100)",
    ax_count      = "Review Count",
    ax_doc_pct    = "% Documents",
    ax_app        = "Travel App",
    ax_rating_axis= "Rating",
    ax_avg_rating = "Avg Rating",
    ax_tourist_pct= "% Tourists",

    ai_overview_h = "Government Executive Insight",
    ai_overview_b = c(
      "Top 3 destinations (Ubud, Lake Toba, Labuan Bajo) account for 60% of national composite score - benchmark them as service standards.",
      "Likupang & Mandalika have the largest potential-vs-awareness gap - prioritise digital campaigns.",
      "Beach & Cuisine tourists dominate (62%) - the other 4 segments need differentiated tourism products.",
      "SARIMA predicts an 8-12% Q3 2026 interest dip in Bali - prepare a low-season campaign.",
      "SVM accuracy of 96.6% validates sentiment as a reliable policy indicator."
    ),
    ai_sent_h = "Sentiment Insight",
    ai_sent_b = c(
      "Average positive sentiment 78% - higher than the South-East Asian benchmark (~72%).",
      "Negative reviews concentrate on operational complaints (parking, cleanliness, pricing) - quick wins.",
      "Tiket.com & Traveloka apps have the lowest satisfaction - opportunity to collaborate on UX."
    ),
    ai_profil_h = "Tourist Profile Insight",
    ai_profil_b = c(
      "62% of tourists fall into Beach & Cuisine - dominant in Canggu, Mandalika, Likupang.",
      "Only 12% are Cultural Tourists - an underserved segment for Lake Toba and Ubud.",
      "Nature Adventurers (13%) are very loyal in Labuan Bajo & Likupang - invest in safety + standardised trails.",
      "Agrotourism (12%) has high potential at Ubud & Toba - develop farm-to-table packages."
    ),
    ai_forecast_h = "Demand Forecast Insight",
    ai_forecast_b = c(
      "Bali search trend stays at the highest band (~65-80) - demand remains strong.",
      "Mandalika is seasonal: spikes during MotoGP (Sep-Oct) - diversify off-season events.",
      "Lake Toba & Likupang trends rise gradually - momentum needs to be sustained with promotion.",
      "Wide confidence intervals at Likupang/Toba indicate volatility - avoid overinvesting."
    ),
    ai_rec_h = "Recommendation Insight",
    ai_rec_b = c(
      "Tourist: choose the destination matching your cluster for the most fitting experience.",
      "Government: tailor policy by tier (High/Medium/Monitor/Good).",
      "Multi-dimensional radar shows no single best - the best destination depends on the dimension.",
      "Top performer Ubud leads on every dimension - use it as a model for other destinations."
    ),
    ai_explorer_h = "Data Explorer Insight",
    ai_explorer_b = c(
      "Filtering by rating & sentiment helps surface specific pain points.",
      "Largest review volume comes from Bali - the most reliable source for the model.",
      "Ratings 4-5 dominate - mind the positive confirmation bias when interpreting."
    ),
    ai_dest_h = "Destination Insight",
    ai_dest_b = c(
      "Each destination has its own character - choose by your cluster preference.",
      "Vibe Check shows the actual perception from verified tourist reviews.",
      "Tourist Stories = top-probability review excerpts - real aspirational sources."
    ),

    no_data        = "No data available.",
    run_pipeline   = "Run the ML pipeline first.",
    ai_loading     = "Contacting Gemini AI...",
    ai_static_note = "Showing static insight. Add a Gemini API Key for dynamic AI insight.",
    ai_click_hint  = "Click the button to generate dynamic AI insight from Gemini.",
    api_static     = "Static mode (no API key).",
    api_testing    = "Testing API...",
    api_valid      = "API key valid!",
    api_error      = "API problem.",
    api_help       = "Get a free API key:",
    note_dest_lang = "Some destination details remain in Indonesian for travel-context accuracy."
  )
)

tr <- function(key, lang = "id") {
  v <- I18N[[lang]][[key]]
  if (is.null(v)) v <- I18N[["id"]][[key]]
  if (is.null(v)) return(key)
  v
}
