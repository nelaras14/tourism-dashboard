# =============================================================================
# Server tabs: sentiment, profil, forecast, rekomendasi, explorer, settings,
# destinasi (deep page) + per-tab AI insights
# =============================================================================

server_tabs <- function(input, output, session, ctx) {
  # Pull shared reactives
  api_key       <- ctx$api_key
  mode_rv       <- ctx$mode_rv
  lang_rv       <- ctx$lang_rv
  sel_dest_rv   <- ctx$sel_dest_rv
  rv_ai_dest    <- ctx$rv_ai_dest
  rv_ai_sent    <- ctx$rv_ai_sent
  rv_ai_profil  <- ctx$rv_ai_profil
  rv_ai_fc      <- ctx$rv_ai_fc
  rv_ai_rec     <- ctx$rv_ai_rec
  rv_ai_explorer <- ctx$rv_ai_explorer
  rv_ai_destinasi <- ctx$rv_ai_destinasi

  `%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

  # =========================================================================
  # TAB: ANALISIS SENTIMEN
  # =========================================================================
  output$ui_sentiment_page <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    tagList(
      fluidRow(
        box(title = tagList(ico("filter"), tr("box_filter", lang)),
            width = 3, status = "warning", solidHeader = TRUE,
            selectInput("sel_dest_sent", tr("fl_dest", lang),
                        choices = c(setNames("Semua", tr("fl_dest_all", lang)),
                                    setNames(DEST_6, DEST_6)),
                        selected = "Semua"),
            hr(),
            tags$p(class = "sl", tr("sent_eval_d", lang)),
            uiOutput("ui_eval_dest"),
            hr(),
            tags$p(class = "sl", tr("sent_eval_p", lang)),
            uiOutput("ui_eval_play"),
            hr(),
            tags$p(class = "sl", tr("sent_stats", lang)),
            uiOutput("ui_sent_stats")
        ),
        box(title = tagList(ico("chart-column"), tr("box_sent_dist", lang)),
            width = 5, status = "primary",
            plotlyOutput("chart_sent_bar", height = 280),
            hr(),
            plotlyOutput("chart_avg_rating", height = 200)),
        box(title = tagList(ico("chart-pie"), tr("box_sent_pie", lang)),
            width = 4, status = "success",
            plotlyOutput("chart_pie", height = 250),
            hr(),
            tags$p(class = "sl", tr("sent_method", lang)),
            tags$div(style = "font-size:11.5px;color:#475569;line-height:1.8;",
              tags$b("SVM #1:"), " Destination sentiment dari 1.342 Google Maps ulasan.", tags$br(),
              tags$b("3-Class:"), " Positif (prob >=0.97) · Netral · Negatif (prob <=0.70)", tags$br(),
              tags$b("SVM #2:"), " Kepuasan aplikasi travel (Google Play)."
            )
        )
      ),
      fluidRow(
        box(title = tagList(ico("mobile-screen-button"), tr("box_app_sat", lang)),
            width = 6, status = "info",
            plotlyOutput("chart_app_sat", height = 320)),
        box(title = tagList(ico("hashtag"), tr("box_topic_lda", lang)),
            width = 6, status = "primary",
            plotlyOutput("chart_topic_overview", height = 320))
      ),
      ai_insight_box(
        heading = tr("ai_sent_h", lang),
        static_bullets = tr("ai_sent_b", lang),
        dynamic_text = rv_ai_sent(),
        btn_id = "btn_ai_sent",
        btn_label = tr("btn_ai_gen", lang),
        static_note = if (is.null(rv_ai_sent())) tr("ai_static_note", lang) else NULL
      )
    )
  })

  sent_filt <- reactive({
    df <- sentiment_by
    if (nrow(df) == 0) return(tibble())
    dest <- input$sel_dest_sent
    if (!is.null(dest) && dest != "Semua") df <- filter(df, destination_name == dest)
    df
  })

  output$ui_sent_stats <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    df  <- sent_filt()
    lbl <- if ("sentiment_label" %in% names(labeled)) "sentiment_label" else NULL
    if (nrow(df) == 0 || is.null(lbl))
      return(tags$em(style = "color:#64748b;font-size:11.5px;",
                     tr("sent_filter_off", lang)))
    df_reviews <- labeled
    dest <- input$sel_dest_sent
    if (!is.null(dest) && dest != "Semua")
      df_reviews <- filter(df_reviews, destination_name == dest)
    n_total <- nrow(df_reviews)
    n_pos <- sum(df_reviews[[lbl]] == "positive", na.rm = TRUE)
    n_neg <- sum(df_reviews[[lbl]] == "negative", na.rm = TRUE)
    n_neu <- sum(df_reviews[[lbl]] == "neutral",  na.rm = TRUE)
    tags$div(style = "font-size:11.5px;line-height:2.1;color:#475569;",
      tags$span(style = "font-weight:600;", tr("sent_total", lang), ": "), n_total, tags$br(),
      tags$span(style = "color:#10b981;font-weight:700;", "\U2713 ",
                tr("sent_pos", lang), ": "), n_pos,
      tags$span(style = "color:#94a3b8;",
                paste0(" (", round(n_pos / max(n_total, 1) * 100, 1), "%)")), tags$br(),
      tags$span(style = "color:#f59e0b;font-weight:700;", "\U25CB ",
                tr("sent_neu", lang), ": "), n_neu,
      tags$span(style = "color:#94a3b8;",
                paste0(" (", round(n_neu / max(n_total, 1) * 100, 1), "%)")), tags$br(),
      tags$span(style = "color:#ef4444;font-weight:700;", "\U2717 ",
                tr("sent_neg", lang), ": "), n_neg,
      tags$span(style = "color:#94a3b8;",
                paste0(" (", round(n_neg / max(n_total, 1) * 100, 1), "%)"))
    )
  })

  output$ui_eval_dest <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(model_eval) == 0) return(tags$em(tr("no_data", lang)))
    row1 <- model_eval %>% filter(grepl("GMaps|Destination", model, ignore.case = TRUE)) %>%
      slice(1)
    if (nrow(row1) == 0) row1 <- model_eval[1, ]
    tags$div(style = "font-size:11.5px;color:#475569;line-height:1.9;",
      tags$span(style = "color:#10b981;font-weight:700;",
                sprintf("Accuracy: %.1f%%", as.numeric(row1$accuracy) * 100)), tags$br(),
      sprintf("F1: %.3f  |  Kappa: %.4f",
              as.numeric(row1$f1), as.numeric(row1$kappa))
    )
  })

  output$ui_eval_play <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(model_eval) == 0) return(tags$em(tr("no_data", lang)))
    row2 <- model_eval %>% filter(grepl("Play|App", model, ignore.case = TRUE)) %>%
      slice(1)
    if (nrow(row2) == 0)
      return(tags$em(style = "color:#64748b;", tr("run_pipeline", lang)))
    tags$div(style = "font-size:11.5px;color:#475569;line-height:1.9;",
      tags$span(style = "color:#10b981;font-weight:700;",
                sprintf("Accuracy: %.1f%%", as.numeric(row2$accuracy) * 100)), tags$br(),
      sprintf("F1: %.3f  |  Kappa: %.4f",
              as.numeric(row2$f1), as.numeric(row2$kappa))
    )
  })

  output$chart_sent_bar <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    df <- sent_filt()
    if (nrow(df) == 0) return(plotly_empty())
    cols_avail <- intersect(c("positive_pct", "neutral_pct", "negative_pct"), names(df))
    df_long <- df %>%
      select(destination_name, all_of(cols_avail)) %>%
      pivot_longer(all_of(cols_avail), names_to = "sent", values_to = "pct") %>%
      mutate(sent = recode(sent,
        positive_pct = tr("vibe_pos", lang),
        neutral_pct  = tr("vibe_neu", lang),
        negative_pct = tr("vibe_neg", lang)))
    cols_named <- setNames(c("#10B981", "#F59E0B", "#EF4444"),
                           c(tr("vibe_pos", lang), tr("vibe_neu", lang), tr("vibe_neg", lang)))
    seg_order <- c(tr("vibe_pos", lang), tr("vibe_neu", lang), tr("vibe_neg", lang))
    floating_stacked_bar(df_long, "destination_name", "pct", "sent",
                         seg_order = seg_order, palette = cols_named,
                         gap_pct = 1.5, cornerradius = 12) %>%
      layout(barmode = "overlay", bargap = 0.45,
             xaxis = list(title = "", tickangle = -18),
             yaxis = list(title = "%", range = c(0, 110)),
             legend = list(orientation = "h", y = -0.32)) %>% rp()
  }) %>% bindCache(input$sel_dest_sent, lang_rv())

  # ── Lollipop chart — track + stick + dot + label (style ref: image #17) ───
  output$chart_avg_rating <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    df <- sent_filt() %>%
      filter(!is.nan(avg_rating), !is.na(avg_rating), avg_rating > 0)
    if (nrow(df) == 0) return(plotly_empty())
    bar_c <- unname(DEST_PAL[df$destination_name])
    bar_c[is.na(bar_c)] <- "#0EA5E9"
    df$max_y <- 5
    df$lbl   <- sprintf("%.2f", df$avg_rating)
    df$bar_c <- bar_c
    plot_ly(data = df, x = ~destination_name) %>%
      # background pill track to max
      add_bars(y = ~max_y, width = 0.20,
               marker = list(color = "rgba(203,213,225,.35)", cornerradius = 50),
               showlegend = FALSE, hoverinfo = "skip") %>%
      # colored stick from 0 to value
      add_bars(y = ~avg_rating, width = 0.08,
               marker = list(color = ~bar_c, cornerradius = 50,
                             line = list(color = "rgba(255,255,255,.9)", width = 1)),
               showlegend = FALSE, hoverinfo = "skip") %>%
      # dot marker at top
      add_markers(y = ~avg_rating,
                  marker = list(color = ~bar_c, size = 22,
                                line = list(color = "#ffffff", width = 2.5)),
                  hovertemplate = "<b>%{x}</b><br>Avg Rating: %{y:.2f} \U2605<extra></extra>",
                  showlegend = FALSE) %>%
      # label above dot
      add_text(y = ~(avg_rating + 0.35), text = ~lbl,
               textfont = list(size = 12.5, color = "#0f172a", family = "Inter"),
               showlegend = FALSE, hoverinfo = "skip") %>%
      layout(barmode = "overlay",
             xaxis = list(title = "", tickangle = -18),
             yaxis = list(title = paste(tr("ax_avg_rating", lang), "\U2605"),
                          range = c(0, 5.7), showgrid = FALSE),
             showlegend = FALSE) %>% rp()
  }) %>% bindCache(input$sel_dest_sent, lang_rv())

  output$chart_pie <- renderPlotly({
    req(mode_rv() == "govt")
    if (nrow(labeled) == 0 || !"sentiment_label" %in% names(labeled))
      return(plotly_empty())
    df <- labeled %>% filter(!is.na(sentiment_label)) %>%
      count(sentiment = sentiment_label)
    cols <- unname(SENT_COLS[df$sentiment])
    cols[is.na(cols)] <- "#cbd5e1"
    plot_ly(df, labels = ~sentiment, values = ~n, type = "pie",
            marker = list(colors = cols,
                          line = list(color = "#fff", width = 5)),
            textinfo = "percent",
            textfont = list(size = 16, color = "#fff", family = "Inter"),
            insidetextorientation = "horizontal",
            insidetextfont = list(size = 16, color = "#fff", family = "Inter"),
            pull = 0.04, sort = FALSE,
            direction = "clockwise", rotation = 90,
            hovertemplate = "<b>%{label}</b><br>%{value} ulasan (%{percent})<extra></extra>",
            hole = 0.55) %>%
      layout(showlegend = TRUE,
             legend = list(orientation = "h", y = -.05, x = .5, xanchor = "center",
                           font = list(size = 12, family = "Inter")),
             annotations = list(list(
               text = paste0("<b style='font-size:26px;color:#0f766e;font-family:Inter;'>",
                             format(sum(df$n), big.mark = ","), "</b>",
                             "<br><span style='font-size:11.5px;color:#64748b;letter-spacing:.5px;'>ulasan</span>"),
               x = .5, y = .5, showarrow = FALSE,
               font = list(family = "Inter")))) %>% rp()
  }) %>% bindCache("pie")

  output$chart_app_sat <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(app_sat) == 0) return(plotly_empty())
    pos_lbl <- if (lang == "en") "Satisfied" else "Puas"
    neg_lbl <- if (lang == "en") "Dissatisfied" else "Tidak Puas"
    app_long <- app_sat %>%
      select(app_name, satisfied_pct) %>%
      mutate(dissatisfied_pct = 100 - satisfied_pct) %>%
      pivot_longer(c(satisfied_pct, dissatisfied_pct),
                   names_to = "type", values_to = "pct") %>%
      mutate(type = recode(type,
        satisfied_pct = pos_lbl, dissatisfied_pct = neg_lbl))
    cols_named <- setNames(c("#10B981", "#EF4444"), c(pos_lbl, neg_lbl))
    floating_stacked_bar(app_long, "app_name", "pct", "type",
                         seg_order = c(pos_lbl, neg_lbl),
                         palette = cols_named,
                         gap_pct = 1.5, cornerradius = 14) %>%
      layout(barmode = "overlay", bargap = 0.55,
             xaxis = list(title = tr("ax_app", lang), tickangle = -10),
             yaxis = list(title = "%", range = c(0, 110)),
             legend = list(orientation = "h", y = -0.30)) %>% rp()
  }) %>% bindCache(lang_rv())

  output$chart_topic_overview <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(lda_by_dest) == 0) return(plotly_empty())
    topic_labels <- build_topic_labels(lda_keywords, lang)
    df <- lda_by_dest %>%
      filter(destination_name %in% DEST_6) %>%
      mutate(topic_lbl = topic_labels[as.character(dominant_topic)])
    df$topic_lbl[is.na(df$topic_lbl)] <- paste("Topik", df$dominant_topic[is.na(df$topic_lbl)])
    seg_order <- unique(df$topic_lbl)
    pal <- setNames(TOPIC_PAL[seq_len(length(seg_order))], seg_order)
    floating_stacked_bar(df, "destination_name", "pct", "topic_lbl",
                         seg_order = seg_order, palette = pal,
                         gap_pct = 0.9, cornerradius = 9) %>%
      layout(barmode = "overlay", bargap = 0.4,
             xaxis = list(title = "", tickangle = -18),
             yaxis = list(title = tr("ax_doc_pct", lang), range = c(0, 115)),
             legend = list(orientation = "h", y = -0.30, font = list(size = 10.5))) %>%
      rp()
  }) %>% bindCache(lang_rv())

  observeEvent(input$btn_ai_sent, {
    key <- api_key(); lang <- lang_rv()
    if (nchar(trimws(key)) == 0) {
      showNotification(tr("ai_static_note", lang), duration = 4, type = "warning")
      return()
    }
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0(
        "Analisis sentimen pariwisata Indonesia (4 bullet, ", lang_instr,
        ", singkat & actionable). Data: SVM 96.6%, 1.342 ulasan, 6 destinasi prioritas. ",
        "Soroti pola sentimen + rekomendasi peningkatan layanan.")
      result <- call_gemini(prompt, key)
      rv_ai_sent(result)
    })
  })

  # =========================================================================
  # TAB: PROFIL WISATAWAN (K-Means)
  # =========================================================================
  output$ui_profil_page <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    tagList(
      fluidRow(
        box(title = tagList(ico("chart-pie"), tr("box_cluster_pie", lang)),
            width = 5, status = "primary",
            plotlyOutput("chart_cluster_pie", height = 340)),
        box(title = tagList(ico("chart-bar"), tr("box_cluster_bar", lang)),
            width = 7, status = "success",
            plotlyOutput("chart_cluster_dest", height = 340))
      ),
      fluidRow(
        box(title = tagList(ico("user-tag"), tr("box_profil_4", lang)),
            width = 8, status = "info",
            uiOutput("ui_cluster_profiles")),
        box(title = tagList(ico("compass-drafting"), tr("box_rec_per_type", lang)),
            width = 4, status = "warning",
            uiOutput("ui_cluster_recommendation"))
      ),
      ai_insight_box(
        heading = tr("ai_profil_h", lang),
        static_bullets = tr("ai_profil_b", lang),
        dynamic_text = rv_ai_profil(),
        btn_id = "btn_ai_profil",
        btn_label = tr("btn_ai_gen", lang),
        static_note = if (is.null(rv_ai_profil())) tr("ai_static_note", lang) else NULL
      )
    )
  })

  output$chart_cluster_pie <- renderPlotly({
    req(mode_rv() == "govt")
    if (nrow(cluster_prof) == 0) return(plotly_empty())
    plot_ly(cluster_prof, labels = ~cluster_label, values = ~n_reviews,
            type = "pie",
            marker = list(colors = CLUSTER_PAL,
                          line = list(color = "#fff", width = 5)),
            textinfo = "percent",
            textfont = list(size = 16, color = "#fff", family = "Inter"),
            insidetextorientation = "horizontal",
            insidetextfont = list(size = 16, color = "#fff", family = "Inter"),
            pull = 0.04, sort = FALSE,
            direction = "clockwise", rotation = 90,
            hovertemplate = "<b>%{label}</b><br>%{value} ulasan (%{percent})<extra></extra>",
            hole = 0.5) %>%
      layout(showlegend = TRUE,
             legend = list(orientation = "h", y = -.05, x = .5, xanchor = "center",
                           font = list(size = 12, family = "Inter")),
             annotations = list(list(
               text = paste0("<b style='font-size:26px;color:#0f766e;font-family:Inter;'>",
                             nrow(cluster_prof), "</b>",
                             "<br><span style='font-size:11.5px;color:#64748b;letter-spacing:.5px;'>klaster</span>"),
               x = .5, y = .5, showarrow = FALSE,
               font = list(family = "Inter")))) %>% rp()
  }) %>% bindCache("cluster_pie")

  output$chart_cluster_dest <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(cluster_dest) == 0) return(plotly_empty())
    seg_order <- unique(cluster_dest$cluster_label)
    pal <- setNames(CLUSTER_PAL[seq_len(length(seg_order))], seg_order)
    floating_stacked_bar(cluster_dest, "destination_name", "pct", "cluster_label",
                         seg_order = seg_order, palette = pal,
                         gap_pct = 1.4, cornerradius = 12) %>%
      layout(barmode = "overlay", bargap = 0.45,
             xaxis = list(title = "", tickangle = -18),
             yaxis = list(title = tr("ax_tourist_pct", lang), range = c(0, 115)),
             legend = list(orientation = "h", y = -0.30)) %>% rp()
  }) %>% bindCache(lang_rv())

  output$ui_cluster_profiles <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(cluster_prof) == 0)
      return(tags$p(style = "color:#64748b;font-size:13px;",
                    tr("run_pipeline", lang)))
    tags$div(
      lapply(seq_len(nrow(cluster_prof)), function(i) {
        row <- cluster_prof[i, ]
        col <- color_for_cluster(row$cluster_label,
                                 fallback = CLUSTER_PAL[i %% length(CLUSTER_PAL) + 1])
        ic  <- icon_for_cluster(row$cluster_label)
        words <- paste(strsplit(row$top_words, ", ")[[1]][1:8], collapse = " · ")
        tags$div(class = "cp-card",
          style = paste0("border-left-color:", col, ";"),
          tags$div(class = "cp-head",
            tags$span(class = "cp-icon", ic),
            tags$span(class = "cp-name", row$cluster_label),
            tags$span(class = "cp-pct",
                      style = paste0("background:", col, ";"),
                      paste0(row$pct_reviews, "% ",
                             if (lang == "en") "tourists" else "wisatawan"))
          ),
          tags$div(class = "cp-words",
            tags$b(if (lang == "en") "Keywords: " else "Kata Kunci: "), words)
        )
      })
    )
  })

  output$ui_cluster_recommendation <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    recs <- list(
      list(tipe_id = "Wisatawan Pantai & Kuliner", tipe_en = "Beach & Cuisine",
           dests = c("Canggu Bali", "Mandalika Lombok"),
           reason_id = "Surf, pantai eksotis & kuliner lokal",
           reason_en = "Surf, exotic beaches & local cuisine"),
      list(tipe_id = "Petualang Alam", tipe_en = "Nature Adventurer",
           dests = c("Labuan Bajo", "Likupang"),
           reason_id = "Komodo & diving world-class",
           reason_en = "Komodo & world-class diving"),
      list(tipe_id = "Wisatawan Budaya", tipe_en = "Cultural Tourist",
           dests = c("Danau Toba", "Ubud Bali"),
           reason_id = "Heritage Batak & tradisi Bali",
           reason_en = "Batak heritage & Balinese tradition"),
      list(tipe_id = "Agrowisata & Pedesaan", tipe_en = "Agro & Rural",
           dests = c("Ubud Bali", "Danau Toba"),
           reason_id = "Sawah, desa & pengalaman lokal",
           reason_en = "Rice fields, villages & local experience")
    )
    tags$div(
      lapply(recs, function(r) {
        tipe   <- if (lang == "en") r$tipe_en else r$tipe_id
        reason <- if (lang == "en") r$reason_en else r$reason_id
        col    <- color_for_cluster(r$tipe_id)
        ic     <- icon_for_cluster(r$tipe_id)
        tags$div(style = paste0("padding:10px 13px;margin-bottom:9px;",
                                "background:#fafbfc;border-radius:11px;",
                                "border:1px solid #eef2f7;"),
          tags$div(style = paste0("font-size:12.5px;font-weight:800;color:", col, ";"),
            paste(ic, tipe)),
          tags$div(style = "font-size:11.5px;color:#0f172a;margin-top:4px;",
            paste0("\U2713 ", paste(r$dests, collapse = " & ")), tags$br(),
            tags$em(style = "color:#64748b;font-size:11px;", reason))
        )
      })
    )
  })

  observeEvent(input$btn_ai_profil, {
    key <- api_key(); lang <- lang_rv()
    if (nchar(trimws(key)) == 0) {
      showNotification(tr("ai_static_note", lang), duration = 4, type = "warning")
      return()
    }
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0(
        "Anda strategist pariwisata. Beri 4 insight ", lang_instr,
        " (bullet, singkat) tentang segmentasi K-Means 4 cluster wisatawan: ",
        "Pantai & Kuliner 62%, Petualang Alam 13%, Agrowisata 12%, Budaya 12%. ",
        "Fokus produk wisata terdiferensiasi & rekomendasi destinasi.")
      result <- call_gemini(prompt, key)
      rv_ai_profil(result)
    })
  })

  # =========================================================================
  # TAB: PREDIKSI PERMINTAAN (SARIMA)
  # =========================================================================
  output$ui_forecast_page <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    tagList(
      fluidRow(
        box(title = tagList(ico("sliders"), tr("box_dest_picker", lang)),
            width = 2, status = "warning", solidHeader = TRUE,
            checkboxGroupInput("sel_dest_fc", "",
              choices = c("Labuan Bajo", "Likupang", "Mandalika",
                          "Danau Toba", "Canggu", "Ubud"),
              selected = c("Canggu", "Ubud", "Labuan Bajo")),
            hr(),
            tags$div(style = "font-size:11.5px;color:#475569;line-height:2;",
              tags$b(tr("fc_model_label", lang)), " SARIMA auto.arima", tags$br(),
              tags$b(tr("fc_horizon", lang)), " 26 minggu", tags$br(),
              tags$b(tr("fc_ci", lang)), " 80% & 95%", tags$br(),
              tags$b(tr("fc_data", lang)), " Google Trends Weekly")
        ),
        box(title = tagList(ico("chart-area"), tr("box_forecast", lang)),
            width = 10, status = "primary",
            plotlyOutput("chart_forecast", height = 380))
      ),
      fluidRow(
        box(title = tagList(ico("plane-arrival"), tr("box_wisman", lang)),
            width = 7, status = "success",
            plotlyOutput("chart_wisman", height = 320)),
        box(title = tagList(ico("table-list"), tr("box_forecast_tbl", lang)),
            width = 5, status = "info",
            DTOutput("tbl_forecast_next"))
      ),
      ai_insight_box(
        heading = tr("ai_forecast_h", lang),
        static_bullets = tr("ai_forecast_b", lang),
        dynamic_text = rv_ai_fc(),
        btn_id = "btn_ai_fc",
        btn_label = tr("btn_ai_gen", lang),
        static_note = if (is.null(rv_ai_fc())) tr("ai_static_note", lang) else NULL
      )
    )
  })

  output$chart_forecast <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(sarima_fc) == 0 || nrow(trends_hist) == 0) return(plotly_empty())
    sel <- input$sel_dest_fc
    if (length(sel) == 0) return(plotly_empty())
    FC_PAL <- setNames(c("#0EA5E9", "#14B8A6", "#10B981",
                         "#EF4444", "#8B5CF6", "#F97316"),
                       c("Labuan Bajo", "Likupang", "Mandalika",
                         "Danau Toba", "Canggu", "Ubud"))
    p <- plot_ly()
    for (kw in sel) {
      col <- FC_PAL[kw]
      dn  <- KEYWORD_MAP[kw]
      h   <- trends_hist %>% filter(keyword == kw | destination_name == dn) %>%
        arrange(date)
      if (nrow(h) > 0)
        p <- p %>% add_trace(data = h, x = ~as.Date(date), y = ~search_index,
                              type = "scatter", mode = "lines",
                              name = paste(kw, if (lang == "en") "(history)" else "(hist)"),
                              line = list(color = col, width = 2.6,
                                          shape = "spline", smoothing = 1.2),
                              fill = "tozeroy",
                              fillcolor = fill_alpha(col, 0.08),
                              hovertemplate = paste0("<b>", kw,
                                                     "</b><br>%{x|%b %Y}: %{y}<extra></extra>"))
      fc <- sarima_fc %>% filter(destination_name == dn | keyword == kw)
      if (nrow(fc) > 0)
        p <- p %>%
          add_ribbons(data = fc, x = ~as.Date(date),
                      ymin = ~lower_95, ymax = ~upper_95,
                      fillcolor = fill_alpha(col, 0.18),
                      line = list(color = "transparent"),
                      showlegend = FALSE, hoverinfo = "skip") %>%
          add_trace(data = fc, x = ~as.Date(date), y = ~forecast,
                    type = "scatter", mode = "lines",
                    name = paste(kw, if (lang == "en") "(forecast)" else "(prediksi)"),
                    line = list(color = col, width = 2.6,
                                dash = "dot", shape = "spline"),
                    hovertemplate = paste0("<b>", kw,
                                           " fc</b><br>%{x|%b %Y}: %{y:.1f}<extra></extra>"))
    }
    p %>% layout(
      xaxis = list(title = if (lang == "en") "Date" else "Tanggal"),
      yaxis = list(title = tr("ax_search", lang)),
      legend = list(orientation = "h", y = -0.28, font = list(size = 10.5)),
      hovermode = "x unified"
    ) %>% rp()
  }) %>% bindCache(input$sel_dest_fc, lang_rv())

  output$chart_wisman <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    if (nrow(wisman_dest) == 0) return(plotly_empty())
    df <- wisman_dest %>% filter(!is.na(arrivals)) %>%
      mutate(date = as.Date(date))
    pal <- c("Bali (Canggu+Ubud)" = "#8B5CF6",
             "Mandalika Lombok"   = "#10B981",
             "Likupang"           = "#14B8A6")
    p <- plot_ly()
    for (dest in unique(df$destination_name)) {
      d   <- filter(df, destination_name == dest)
      col <- if (dest %in% names(pal)) pal[dest] else "#0EA5E9"
      p   <- p %>% add_trace(data = d, x = ~date, y = ~arrivals,
                              type = "scatter", mode = "lines+markers",
                              name = dest,
                              line = list(color = col, width = 3,
                                          shape = "spline", smoothing = 1.2),
                              marker = list(color = col, size = 7,
                                            line = list(color = "#fff", width = 2),
                                            symbol = "circle"),
                              fill = "tozeroy",
                              fillcolor = fill_alpha(col, 0.08),
                              hovertemplate = paste0("<b>", dest,
                                                     "</b><br>%{x|%b %Y}: %{y:,.0f}<extra></extra>"))
    }
    p %>% layout(xaxis = list(title = ""),
                 yaxis = list(title = tr("ax_arrivals", lang)),
                 legend = list(orientation = "h", y = -0.25),
                 hovermode = "x unified") %>% rp()
  }) %>% bindCache(lang_rv())

  output$tbl_forecast_next <- renderDT({
    req(mode_rv() == "govt")
    if (nrow(sarima_fc) == 0) return(datatable(tibble()))
    sel <- input$sel_dest_fc
    df  <- sarima_fc
    if (length(sel) > 0) {
      nms <- KEYWORD_MAP[sel]
      df  <- df %>% filter(destination_name %in% nms | keyword %in% sel)
    }
    df %>% arrange(date) %>% slice_head(n = 24) %>%
      select(Destinasi = destination_name, Tanggal = date,
             Prediksi  = forecast, Lo95 = lower_95, Hi95 = upper_95) %>%
      mutate(across(where(is.numeric), ~round(.x, 1))) %>%
      datatable(options = list(pageLength = 8, dom = "t", scrollX = TRUE),
                rownames = FALSE, class = "compact hover")
  })

  observeEvent(input$btn_ai_fc, {
    key <- api_key(); lang <- lang_rv()
    if (nchar(trimws(key)) == 0) {
      showNotification(tr("ai_static_note", lang), duration = 4, type = "warning")
      return()
    }
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0(
        "Sebagai forecaster pariwisata, ringkas insight prediksi ", lang_instr,
        " (4 bullet) dari SARIMA 26-week Google Trends untuk Bali, Labuan Bajo, ",
        "Mandalika, Toba, Likupang. Soroti seasonality, momentum & risiko volatilitas.")
      result <- call_gemini(prompt, key)
      rv_ai_fc(result)
    })
  })

  # =========================================================================
  # TAB: REKOMENDASI
  # =========================================================================
  output$ui_rekomendasi_page <- renderUI({
    req(mode_rv())
    lang <- lang_rv()
    tagList(
      fluidRow(
        box(title = tagList(ico("bullseye"), tr("box_radar", lang)),
            width = 6, status = "primary",
            plotlyOutput("chart_radar", height = 410)),
        box(title = tagList(ico("medal"), tr("box_ranking_full", lang)),
            width = 6, status = "success",
            plotlyOutput("chart_ranking", height = 410))
      ),
      fluidRow(
        box(title = tagList(ico("heart"), tr("box_rec_tourist", lang)),
            width = 6, status = "info",
            selectInput("sel_tourist_type", tr("fl_pick_type", lang),
              choices = c(
                setNames("all", tr("fl_all_types", lang)),
                "Wisatawan Pantai & Kuliner" = "Wisatawan Pantai & Kuliner",
                "Petualang Alam"             = "Petualang Alam",
                "Wisatawan Budaya"           = "Wisatawan Budaya",
                "Agrowisata & Pedesaan"      = "Agrowisata & Pedesaan"
              )),
            uiOutput("ui_tourist_rec")
        ),
        box(title = tagList(ico("landmark"), tr("box_rec_policy", lang)),
            width = 6, status = "warning",
            uiOutput("ui_policy_rec"))
      ),
      fluidRow(
        box(title = tagList(ico("scale-balanced"), tr("box_compare", lang)),
            width = 12, status = "primary",
            DTOutput("tbl_compare"))
      ),
      ai_insight_box(
        heading = tr("ai_rec_h", lang),
        static_bullets = tr("ai_rec_b", lang),
        dynamic_text = rv_ai_rec(),
        btn_id = "btn_ai_rec",
        btn_label = tr("btn_ai_travel", lang),
        static_note = if (is.null(rv_ai_rec())) tr("ai_static_note", lang) else NULL
      )
    )
  })

  compare_data <- reactive({
    if (nrow(dest_scores) > 0) return(dest_scores)
    if (nrow(sentiment_by) == 0) return(tibble())
    sentiment_by %>%
      mutate(
        sent_score    = positive_pct,
        rat_score     = rescale(pmax(ifelse(is.nan(avg_rating) | is.na(avg_rating) |
                                              avg_rating == 0, 0, avg_rating), 0),
                                to = c(0, 100)),
        vol_score     = rescale(total_reviews, to = c(0, 100)),
        trend_score   = 50,
        composite_score = rowMeans(cbind(sent_score, rat_score, vol_score, trend_score),
                                    na.rm = TRUE)
      )
  })

  output$chart_radar <- renderPlotly({
    req(mode_rv())
    lang <- lang_rv()
    df <- compare_data()
    if (nrow(df) == 0) return(plotly_empty())
    dims <- if (lang == "en")
      c("Sentiment+", "Rating", "Digital Trend", "Review Volume")
    else
      c("Sentimen+", "Rating", "Tren Digital", "Volume Ulasan")
    cols <- c("sent_score", "rat_score", "trend_score", "vol_score")
    p <- plot_ly(type = "scatterpolar", fill = "toself", mode = "lines+markers")
    for (i in seq_len(nrow(df))) {
      v   <- as.numeric(df[i, cols])
      col <- DEST_PAL[df$destination_name[i]]
      p <- p %>% add_trace(
        r = c(v, v[1]), theta = c(dims, dims[1]),
        name = df$destination_name[i],
        line = list(color = col, width = 2.4, shape = "spline"),
        marker = list(color = col, size = 6,
                      line = list(color = "#fff", width = 1.5)),
        fillcolor = fill_alpha(col, 0.18),
        hovertemplate = paste0("<b>", df$destination_name[i],
                               "</b><br>%{theta}: %{r:.1f}<extra></extra>"))
    }
    p %>% layout(
      polar = list(
        bgcolor = "rgba(255,255,255,0)",
        radialaxis = list(visible = TRUE, range = c(0, 110),
                          gridcolor = "rgba(15,23,42,.08)",
                          linecolor = "rgba(15,23,42,.08)",
                          tickfont = list(size = 9.5, color = "#94a3b8")),
        angularaxis = list(gridcolor = "rgba(15,23,42,.06)",
                           linecolor = "rgba(15,23,42,.08)",
                           tickfont = list(size = 11, color = "#475569"))),
      legend = list(font = list(size = 10.5))
    ) %>% rp()
  }) %>% bindCache(lang_rv())

  # ── Horizontal lollipop ranking — track + stick + dot + label ────────────
  output$chart_ranking <- renderPlotly({
    req(mode_rv())
    lang <- lang_rv()
    df <- compare_data()
    if (nrow(df) == 0) return(plotly_empty())
    score_col <- if ("composite_score" %in% names(df)) "composite_score" else "sent_score"
    df$score_ <- df[[score_col]]
    df <- df %>% arrange(score_)
    df$y_ord <- factor(df$destination_name, levels = df$destination_name)
    bar_c <- unname(DEST_PAL[df$destination_name])
    bar_c[is.na(bar_c)] <- "#0EA5E9"
    df$bar_c <- bar_c
    df$max_x <- 100
    df$lbl   <- sprintf("%.1f", df$score_)
    plot_ly(data = df, y = ~y_ord) %>%
      # gray pill track full width
      add_bars(x = ~max_x, orientation = "h", width = 0.20,
               marker = list(color = "rgba(203,213,225,.35)", cornerradius = 50),
               showlegend = FALSE, hoverinfo = "skip") %>%
      # colored stick to value
      add_bars(x = ~score_, orientation = "h", width = 0.08,
               marker = list(color = ~bar_c, cornerradius = 50,
                             line = list(color = "rgba(255,255,255,.9)", width = 1)),
               showlegend = FALSE, hoverinfo = "skip") %>%
      # dot marker at end
      add_markers(x = ~score_,
                  marker = list(color = ~bar_c, size = 22,
                                line = list(color = "#fff", width = 2.5)),
                  hovertemplate = "<b>%{y}</b><br>Skor: %{x:.1f}<extra></extra>",
                  showlegend = FALSE) %>%
      # value label after dot
      add_text(x = ~(score_ + 5), text = ~lbl,
               textfont = list(size = 12, color = "#0f172a", family = "Inter"),
               showlegend = FALSE, hoverinfo = "skip") %>%
      layout(barmode = "overlay",
             xaxis = list(title = tr("ax_score", lang), range = c(0, 115),
                          showgrid = FALSE),
             yaxis = list(title = "", showgrid = FALSE),
             showlegend = FALSE) %>% rp()
  }) %>% bindCache(lang_rv())

  output$ui_tourist_rec <- renderUI({
    req(mode_rv())
    lang <- lang_rv()
    sel <- input$sel_tourist_type
    recs <- list(
      all = list("Ubud Bali" = "#8B5CF6", "Labuan Bajo" = "#F97316",
                 "Mandalika Lombok" = "#10B981"),
      "Wisatawan Pantai & Kuliner" = list("Canggu Bali" = "#0EA5E9",
                                          "Mandalika Lombok" = "#10B981"),
      "Petualang Alam" = list("Labuan Bajo" = "#F97316", "Likupang" = "#14B8A6"),
      "Wisatawan Budaya" = list("Danau Toba" = "#EF4444", "Ubud Bali" = "#8B5CF6"),
      "Agrowisata & Pedesaan" = list("Ubud Bali" = "#8B5CF6", "Danau Toba" = "#EF4444")
    )
    key  <- if (sel %in% names(recs)) sel else "all"
    pick <- recs[[key]]
    descs <- list(
      "Ubud Bali"       = list(id = "Budaya, yoga, rice terrace & villa premium",
                               en = "Culture, yoga, rice terrace & premium villas"),
      "Labuan Bajo"     = list(id = "Komodo dragon, diving & pemandangan dramatis",
                               en = "Komodo dragons, diving & dramatic landscapes"),
      "Mandalika Lombok"= list(id = "Pantai eksotis, MotoGP circuit & pasir putih",
                               en = "Exotic beaches, MotoGP circuit & white sand"),
      "Canggu Bali"     = list(id = "Surf, cafe hopping & digital nomad lifestyle",
                               en = "Surf, cafe hopping & digital nomad lifestyle"),
      "Danau Toba"      = list(id = "Danau vulkanik, budaya Batak & agrowisata",
                               en = "Volcanic lake, Batak culture & agrotourism"),
      "Likupang"        = list(id = "Diving world-class, ekosistem terumbu karang unik",
                               en = "World-class diving, unique coral ecosystem")
    )
    tags$div(
      lapply(seq_along(pick), function(i) {
        d  <- names(pick)[i]; col <- pick[[i]]
        geo <- DEST_GEO %>% filter(destination_name == d)
        scr <- if (nrow(dest_scores) > 0) {
          s <- dest_scores %>% filter(destination_name == d)
          if (nrow(s) > 0) s$composite_score[1] else 70
        } else 70
        photo_url <- if (d %in% names(DEST_PHOTOS)) DEST_PHOTOS[[d]] else NULL
        maps_url  <- if (d %in% names(MAPS_LINKS))  MAPS_LINKS[[d]]  else "#"
        bk        <- if (d %in% names(BOOKING_LINKS)) BOOKING_LINKS[[d]] else NULL
        desc_text <- descs[[d]][[lang]] %||% descs[[d]][["id"]]
        ico       <- if (nrow(geo) > 0) geo$icon[1] else "\U0001F3D6\UFE0F"

        tags$div(style = paste0("border:1px solid var(--border-soft);border-radius:13px;",
                                "margin-bottom:10px;overflow:hidden;background:#fff;",
                                "box-shadow:var(--shadow-sm);"),
          if (!is.null(photo_url)) tags$div(style = "position:relative;",
            tags$img(src = photo_url,
              style = "width:100%;height:120px;object-fit:cover;display:block;"),
            tags$div(style = paste0("position:absolute;bottom:0;left:0;right:0;",
                                    "background:linear-gradient(transparent,rgba(0,0,0,.7));",
                                    "padding:8px 13px;"),
              tags$span(style = "color:#fff;font-size:12px;font-weight:800;",
                paste0(ico, " ", d)))),
          tags$div(style = "padding:12px 15px;",
            tags$div(style = "display:flex;justify-content:space-between;align-items:center;",
              tags$div(
                tags$div(style = paste0("font-size:13.5px;font-weight:800;color:", col, ";"),
                         paste(ico, d)),
                tags$div(style = "font-size:11.5px;color:#475569;margin-top:3px;", desc_text)),
              tags$span(style = paste0("background:", col, ";color:#fff;font-size:11px;",
                                       "font-weight:800;padding:4px 13px;border-radius:20px;"),
                paste0(round(scr, 0), " ", tr("badge_pt", lang)))),
            tags$div(style = "margin-top:9px;",
              tags$a(href = maps_url, target = "_blank", class = "maps-link",
                     "\U0001F4CD ", tr("btn_open_maps", lang)),
              if (!is.null(bk)) tags$div(class = "booking-btns",
                tags$a(href = bk$traveloka, target = "_blank", class = "bk-btn tvk", "Traveloka"),
                tags$a(href = bk$booking,   target = "_blank", class = "bk-btn bkc", "Booking.com"),
                tags$a(href = bk$tiket,     target = "_blank", class = "bk-btn tkt", "Tiket.com"),
                tags$a(href = bk$airbnb,    target = "_blank", class = "bk-btn abn", "Airbnb"))
            )
          )
        )
      })
    )
  })

  output$ui_policy_rec <- renderUI({
    req(mode_rv())
    lang <- lang_rv()
    recs <- list(
      list(dest = "Likupang", prio_id = "Tinggi", prio_en = "High", col = "#EF4444",
           act_id = "Kampanye digital 'Hidden Gem Indonesia' - gap besar antara potensi ekologis vs awareness",
           act_en = "Digital 'Hidden Gem Indonesia' campaign - large gap between ecological potential and awareness"),
      list(dest = "Mandalika Lombok", prio_id = "Tinggi", prio_en = "High", col = "#EF4444",
           act_id = "Leverage momentum MotoGP untuk wisata sepanjang tahun, bukan hanya event",
           act_en = "Leverage MotoGP momentum for year-round tourism, not just events"),
      list(dest = "Danau Toba", prio_id = "Sedang", prio_en = "Medium", col = "#F59E0B",
           act_id = "Pengembangan heritage tourism + Toba Caldera UNESCO Global Geopark",
           act_en = "Heritage tourism development + Toba Caldera UNESCO Global Geopark"),
      list(dest = "Labuan Bajo", prio_id = "Sedang", prio_en = "Medium", col = "#F59E0B",
           act_id = "Kelola carrying capacity Taman Nasional Komodo & diversifikasi paket wisata",
           act_en = "Manage Komodo NP carrying capacity & diversify tour packages"),
      list(dest = "Canggu Bali", prio_id = "Monitor", prio_en = "Monitor", col = "#0EA5E9",
           act_id = "Regulasi digital nomad ecosystem & sustainable tourism framework",
           act_en = "Digital nomad ecosystem regulation & sustainable tourism framework"),
      list(dest = "Ubud Bali", prio_id = "Baik", prio_en = "Good", col = "#10B981",
           act_id = "Pertahankan kualitas - fokus pada preservation budaya & pengalaman autentik",
           act_en = "Maintain quality - focus on cultural preservation & authentic experience")
    )
    tags$div(
      lapply(recs, function(r) {
        prio <- if (lang == "en") r$prio_en else r$prio_id
        act  <- if (lang == "en") r$act_en  else r$act_id
        tags$div(class = "policy-card",
          style = paste0("border-left-color:", r$col, ";"),
          tags$div(class = "policy-head",
            tags$span(class = "policy-dest", r$dest),
            tags$span(class = "policy-prio",
                      style = paste0("background:", r$col, ";"), prio)),
          tags$div(class = "policy-action", act))
      })
    )
  })

  output$tbl_compare <- renderDT({
    req(mode_rv())
    lang <- lang_rv()
    df <- compare_data()
    if (nrow(df) == 0) return(datatable(tibble()))
    score_col <- if ("composite_score" %in% names(df)) "composite_score" else "sent_score"
    if (lang == "en") {
      display <- data.frame(
        Destination       = df$destination_name,
        `Sentiment+ (%)`  = round(df$sent_score, 1),
        Rating            = round(df$rat_score, 1),
        `Digital Trend`   = round(df$trend_score, 1),
        Volume            = round(df$vol_score, 1),
        Composite         = round(df[[score_col]], 1),
        check.names = FALSE) %>% arrange(desc(Composite))
      score_col_disp <- "Composite"
    } else {
      display <- data.frame(
        Destinasi        = df$destination_name,
        `Sentimen+ (%)`  = round(df$sent_score, 1),
        Rating           = round(df$rat_score, 1),
        `Tren Digital`   = round(df$trend_score, 1),
        Volume           = round(df$vol_score, 1),
        Komposit         = round(df[[score_col]], 1),
        check.names = FALSE) %>% arrange(desc(Komposit))
      score_col_disp <- "Komposit"
    }
    datatable(display,
              options = list(dom = "t", scrollX = TRUE, pageLength = 10),
              rownames = FALSE, class = "compact hover stripe") %>%
      formatStyle(score_col_disp,
                  background = styleColorBar(c(0, 100), "#a7f3d0"),
                  backgroundSize = "98% 70%", backgroundRepeat = "no-repeat",
                  backgroundPosition = "center")
  })

  observeEvent(input$btn_ai_rec, {
    key <- api_key(); lang <- lang_rv()
    sel <- input$sel_tourist_type
    if (nchar(trimws(key)) == 0) {
      showNotification(tr("ai_static_note", lang), duration = 4, type = "warning")
      return()
    }
    tipe_txt <- switch(sel %||% "all",
      all = "semua tipe wisatawan",
      "Wisatawan Pantai & Kuliner" = "wisatawan pantai & kuliner",
      "Petualang Alam"             = "petualang alam (diving, trekking, wildlife)",
      "Wisatawan Budaya"           = "wisatawan budaya (heritage, tradisi, museum)",
      "Agrowisata & Pedesaan"      = "wisatawan agrowisata & pedesaan",
      "semua tipe wisatawan")
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0("Travel advisor: 4 bullet ", lang_instr,
                       " untuk ", tipe_txt,
                       " yang ingin mengunjungi destinasi prioritas Indonesia ",
                       "(Bali, Labuan Bajo, Mandalika, Toba, Likupang). ",
                       "Sertakan: waktu terbaik, aktivitas, tips hemat, hidden gem.")
      result <- call_gemini(prompt, key)
      rv_ai_rec(result)
    })
  })

  # =========================================================================
  # TAB: EXPLORER DATA
  # =========================================================================
  output$ui_explorer_page <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    tagList(
      fluidRow(
        box(title = tagList(ico("filter"), tr("box_filter_data", lang)),
            width = 3, status = "warning", solidHeader = TRUE,
            selectInput("exp_dest", tr("fl_dest", lang),
              choices = c(setNames("all", tr("fl_all", lang)),
                          setNames(DEST_6, DEST_6))),
            selectInput("exp_sent", tr("fl_sent", lang),
              choices = c(setNames("all",      tr("fl_all", lang)),
                          setNames("positive", tr("fl_positive", lang)),
                          setNames("neutral",  tr("fl_neutral",  lang)),
                          setNames("negative", tr("fl_negative", lang)))),
            sliderInput("exp_rating", tr("fl_rating", lang),
                        min = 1, max = 5, value = c(1, 5)),
            hr(),
            downloadButton("btn_download", tr("btn_download", lang), class = "btn-success btn-sm"),
            hr(),
            uiOutput("ui_exp_stats")
        ),
        box(title = tagList(ico("comment-dots"), tr("box_reviews_tbl", lang)),
            width = 9, status = "primary",
            DTOutput("tbl_reviews"))
      ),
      fluidRow(
        box(title = tagList(ico("star-half-stroke"), tr("box_rating_dist", lang)),
            width = 6, status = "info",
            plotlyOutput("chart_rating_dist", height = 280)),
        box(title = tagList(ico("calendar-days"), tr("box_timeline", lang)),
            width = 6, status = "success",
            plotlyOutput("chart_timeline", height = 280))
      ),
      ai_insight_box(
        heading = tr("ai_explorer_h", lang),
        static_bullets = tr("ai_explorer_b", lang),
        dynamic_text = rv_ai_explorer(),
        btn_id = "btn_ai_explorer",
        btn_label = tr("btn_ai_gen", lang),
        static_note = if (is.null(rv_ai_explorer())) tr("ai_static_note", lang) else NULL
      )
    )
  })

  reviews_filt <- reactive({
    df <- labeled
    if (nrow(df) == 0) return(tibble())
    if (!is.null(input$exp_dest) && input$exp_dest != "all")
      df <- filter(df, destination_name == input$exp_dest)
    sent_col <- if ("sentiment_label" %in% names(df)) "sentiment_label" else NULL
    if (!is.null(sent_col) && !is.null(input$exp_sent) && input$exp_sent != "all")
      df <- filter(df, .data[[sent_col]] == input$exp_sent)
    if (!is.null(input$exp_rating))
      df <- filter(df, rating >= input$exp_rating[1], rating <= input$exp_rating[2])
    df
  })

  output$ui_exp_stats <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    df <- reviews_filt()
    tags$div(style = "font-size:11.5px;line-height:2.1;color:#475569;",
      tags$span(style = "font-weight:700;",
                if (lang == "en") "Found: " else "Ditemukan: "),
      nrow(df), if (lang == "en") " reviews" else " ulasan", tags$br(),
      if (nrow(df) > 0 && "rating" %in% names(df)) {
        avg <- mean(df$rating, na.rm = TRUE)
        tags$span(paste0("Avg rating: ", round(avg, 2), " \U2605"))
      },
      if (nrow(df) > 0 && "sentiment_label" %in% names(df)) {
        n_pos <- sum(df$sentiment_label == "positive", na.rm = TRUE)
        tags$div(paste0(tr("vibe_pos", lang), ": ", n_pos,
                        " (", round(n_pos / max(nrow(df), 1) * 100, 0), "%)"))
      }
    )
  })

  output$tbl_reviews <- renderDT({
    req(mode_rv() == "govt")
    df <- reviews_filt()
    if (nrow(df) == 0) return(datatable(tibble()))
    sent_col <- if ("sentiment_label" %in% names(df)) "sentiment_label" else NULL
    display <- df %>%
      select(
        Destinasi = destination_name,
        Rating    = rating,
        Sentimen  = if (!is.null(sent_col)) all_of(sent_col) else starts_with("rating"),
        Prob      = prob_positive,
        Ulasan    = review_text,
        Tanggal   = review_date
      ) %>%
      slice_sample(n = min(500, nrow(df)))
    dt <- datatable(display,
              options = list(pageLength = 10, scrollX = TRUE, dom = "ftp"),
              rownames = FALSE, class = "compact")
    if ("Sentimen" %in% names(display))
      dt <- dt %>% formatStyle("Sentimen",
        color = styleEqual(c("positive", "negative", "neutral"),
                           c("#10B981", "#EF4444", "#F59E0B")),
        fontWeight = "bold")
    dt
  })

  output$btn_download <- downloadHandler(
    filename = function() paste0("reviews_export_", Sys.Date(), ".csv"),
    content  = function(file) write_csv(reviews_filt(), file)
  )

  # ── Pill column chart — gray track + colored pill + label (style ref: img #19) ─
  output$chart_rating_dist <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    df <- reviews_filt()
    if (nrow(df) == 0 || !"rating" %in% names(df)) return(plotly_empty())
    d  <- df %>% filter(!is.na(rating), rating > 0) %>%
      count(rating = factor(rating, levels = 1:5))
    pal <- c("#BE123C", "#F97316", "#F59E0B", "#0EA5E9", "#0F766E")
    max_y <- max(d$n) * 1.2
    d$track <- max_y
    d$col   <- pal[as.integer(as.character(d$rating))]
    d$lbl   <- format(d$n, big.mark = ",")
    plot_ly(data = d, x = ~rating) %>%
      # gray pill track behind, full height
      add_bars(y = ~track, width = 0.45,
               marker = list(color = "rgba(226,232,240,.65)", cornerradius = 50),
               showlegend = FALSE, hoverinfo = "skip") %>%
      # colored pill front
      add_bars(y = ~n, width = 0.45,
               marker = list(color = ~col, cornerradius = 50,
                             line = list(color = "rgba(255,255,255,.95)", width = 2)),
               hovertemplate = "<b>Rating %{x} \U2605</b><br>%{y} ulasan<extra></extra>",
               showlegend = FALSE) %>%
      # label on top
      add_text(y = ~(n + max_y * 0.06), text = ~lbl,
               textfont = list(size = 12.5, color = "#0f172a", family = "Inter"),
               showlegend = FALSE, hoverinfo = "skip") %>%
      layout(barmode = "overlay",
             xaxis = list(title = paste(tr("ax_rating_axis", lang), "\U2605"),
                          showgrid = FALSE,
                          tickfont = list(size = 13, color = "#0f172a")),
             yaxis = list(title = tr("ax_count", lang),
                          range = c(0, max_y * 1.05), showgrid = FALSE),
             showlegend = FALSE) %>% rp()
  })

  output$chart_timeline <- renderPlotly({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    df <- reviews_filt()
    if (nrow(df) == 0 || !"review_date" %in% names(df)) return(plotly_empty())
    # Indonesian Google Maps relative dates ("2 bulan lalu", "Diedit 5 tahun lalu")
    d <- df %>%
      mutate(parsed = parse_id_dates(review_date),
             month  = floor_date(parsed, "month")) %>%
      filter(!is.na(month)) %>%
      count(month, destination_name) %>%
      arrange(month)
    if (nrow(d) == 0) return(plotly_empty())
    p <- plot_ly()
    for (dn in unique(d$destination_name)) {
      dd  <- filter(d, destination_name == dn)
      col <- DEST_PAL[dn]
      if (is.na(col)) col <- "#0EA5E9"
      p <- p %>% add_trace(data = dd, x = ~month, y = ~n,
                            type = "scatter", mode = "lines+markers",
                            name = dn,
                            line = list(color = col, width = 2.6,
                                        shape = "spline", smoothing = 1.2),
                            marker = list(color = col, size = 7,
                                          line = list(color = "#fff", width = 2)),
                            fill = "tozeroy",
                            fillcolor = fill_alpha(col, 0.07),
                            hovertemplate = paste0("<b>", dn,
                                                   "</b><br>%{x|%b %Y}: %{y} ulasan<extra></extra>"))
    }
    p %>% layout(xaxis = list(title = "", type = "date"),
                 yaxis = list(title = tr("ax_count", lang)),
                 legend = list(orientation = "h", y = -0.3,
                               font = list(size = 10.5)),
                 hovermode = "x unified") %>% rp()
  })

  observeEvent(input$btn_ai_explorer, {
    key <- api_key(); lang <- lang_rv()
    if (nchar(trimws(key)) == 0) {
      showNotification(tr("ai_static_note", lang), duration = 4, type = "warning")
      return()
    }
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0("Sebagai analis data, beri 4 insight ", lang_instr,
                       " (bullet) tentang explorasi data ulasan Google Maps ",
                       "1.342 ulasan + 6 destinasi prioritas. ",
                       "Soroti pola, bias, dan rekomendasi pengayaan data.")
      result <- call_gemini(prompt, key)
      rv_ai_explorer(result)
    })
  })

  # =========================================================================
  # TAB: SETTINGS (AI configuration + about + data status)
  # =========================================================================
  output$ui_settings_page <- renderUI({
    req(mode_rv())
    lang <- lang_rv()
    tagList(
      fluidRow(
        box(title = tagList(ico("server"), tr("box_data_status", lang)),
            width = 12, status = "info",
            uiOutput("ui_data_status"))
      ),
      fluidRow(
        box(title = tagList(ico("key"), tr("box_ai_config", lang)),
            width = 6, status = "warning",
            tags$p(style = "font-size:12.5px;color:#475569;",
              if (lang == "en")
                "Enter your Gemini API Key for dynamic AI insight. The dashboard works fully without an API key."
              else
                "Masukkan Gemini API Key untuk insight AI dinamis. Dashboard tetap berfungsi penuh tanpa API key."),
            tags$div(style = "background:#f0fdfa;border:1px solid #ccfbf1;border-radius:10px;padding:11px 13px;margin-bottom:14px;font-size:11.5px;color:#0f172a;",
              tags$b("\U0001F511 ",
                if (lang == "en") "How to get a free API Key:" else "Cara mendapatkan API Key (gratis):"),
              tags$br(),
              "1. Open ", tags$a(href = "https://aistudio.google.com/app/apikey",
                                  target = "_blank", style = "color:#0ea5e9;",
                                  "aistudio.google.com/app/apikey"),
              tags$br(),
              "2. Sign in with Google", tags$br(),
              "3. Click ", tags$b("\"Create API Key\""), tags$br(),
              "4. Paste the key (format: AIzaSy...) below"),
            passwordInput("gemini_key", "Gemini API Key:",
                          value = Sys.getenv("GEMINI_API_KEY", ""),
                          placeholder = "AIzaSy...", width = "100%"),
            actionButton("save_key", tr("btn_save", lang),
                         icon = ico("check"), class = "btn-success"),
            tags$br(), tags$br(),
            uiOutput("api_status")
        ),
        box(title = tagList(ico("circle-info"), tr("box_about", lang)),
            width = 6, status = "info",
            tags$div(class = "about-card",
              tags$h4("Smart Tourism Dashboard Indonesia v6.0"),
              tags$p(if (lang == "en")
                "Research project — Machine Learning course"
              else
                "Proyek riset - Mata Kuliah Machine Learning"),
              tags$hr(),
              tags$b(if (lang == "en") "5 Hybrid ML Methods:" else "5 Metode ML Hybrid:"),
              tags$ol(
                tags$li("SVM #1: Destination Sentiment (Google Maps)"),
                tags$li("SVM #2: Travel App Satisfaction (Google Play)"),
                tags$li("K-Means: Tourist Profiling (4 cluster)"),
                tags$li("LDA: Topic Modeling"),
                tags$li("SARIMA: Demand Forecasting (26 weeks)")
              ),
              tags$hr(),
              tags$b(if (lang == "en") "Multi-Source Data:" else "Multi-Source Data:"),
              tags$ul(
                tags$li("Google Maps Reviews (1.342 ulasan)"),
                tags$li("Google Play Reviews (travel apps)"),
                tags$li("Google Trends (weekly 2023-2026)"),
                tags$li("Kemenpar Wisman (monthly arrivals)"),
                tags$li("BPS Wisman"),
                tags$li("TripAdvisor Forum")
              )
            )
        )
      )
    )
  })

  output$ui_data_status <- renderUI({
    req(mode_rv())
    lang <- lang_rv()
    files <- list(
      list(label = "labeled_reviews.csv",   key = labeled),
      list(label = "sentiment_by_dest.csv", key = sentiment_by),
      list(label = "tourist_clusters.csv",  key = clusters),
      list(label = "lda_top_terms.csv",     key = lda_terms),
      list(label = "sarima_forecast.csv",   key = sarima_fc),
      list(label = "wisman_monthly.csv",    key = wisman_m),
      list(label = "destination_scores.csv",key = dest_scores),
      list(label = "app_satisfaction.csv",  key = app_sat),
      list(label = "googleplay_labeled.csv",key = play_labeled)
    )
    total_reviews <- nrow(labeled)
    tags$div(
      tags$div(style = "display:grid;grid-template-columns:repeat(3,1fr);gap:11px;margin-bottom:14px;",
        tags$div(style = "background:#ecfdf5;border-radius:11px;padding:14px 18px;text-align:center;",
          tags$div(style = "font-size:24px;font-weight:800;color:#10b981;", total_reviews),
          tags$div(style = "font-size:11.5px;color:#475569;",
                   if (lang == "en") "Total GMaps Reviews" else "Total Ulasan GMaps")),
        tags$div(style = "background:#dbeafe;border-radius:11px;padding:14px 18px;text-align:center;",
          tags$div(style = "font-size:24px;font-weight:800;color:#0ea5e9;", nrow(dest_scores)),
          tags$div(style = "font-size:11.5px;color:#475569;",
                   if (lang == "en") "Destinations Analysed" else "Destinasi Teranalisis")),
        tags$div(style = "background:#f5f3ff;border-radius:11px;padding:14px 18px;text-align:center;",
          tags$div(style = "font-size:24px;font-weight:800;color:#8b5cf6;",
                   sum(sapply(files, function(f) nrow(f$key) > 0))),
          tags$div(style = "font-size:11.5px;color:#475569;",
                   paste0(if (lang == "en") "Files Available / " else "File Tersedia / ",
                          length(files))))),
      tags$div(style = "font-size:11.5px;font-weight:700;color:#475569;letter-spacing:.8px;text-transform:uppercase;margin-bottom:9px;",
               if (lang == "en") "ML Pipeline Output Files" else "Status File Output Pipeline ML"),
      lapply(files, function(f) {
        ok  <- nrow(f$key) > 0
        cls <- if (ok) "data-status-ok" else "data-status-missing"
        lbl <- if (ok)
          paste0("\U2713 ", nrow(f$key), if (lang == "en") " rows" else " baris")
        else
          if (lang == "en") "\U2717 Not processed" else "\U2717 Belum diproses"
        path  <- file.path(PROC_DIR, f$label)
        mtime <- if (file.exists(path))
          format(file.mtime(path), "%Y-%m-%d %H:%M") else "—"
        tags$div(class = "data-status-row",
          tags$span(style = "font-weight:600;", f$label),
          tags$div(style = "display:flex;gap:18px;align-items:center;",
            tags$span(class = cls, lbl),
            tags$span(style = "color:#94a3b8;font-size:11px;", mtime)))
      })
    )
  })

  # =========================================================================
  # TAB: DESTINASI (deep page)
  # =========================================================================
  output$ui_destinasi_tabs <- renderUI({
    req(mode_rv() == "tour")
    lang <- lang_rv()
    box(width = 12, status = "primary",
      tags$div(style = "display:flex;align-items:center;gap:12px;flex-wrap:wrap;",
        lapply(DEST_6, function(d) {
          geo <- DEST_GEO %>% filter(destination_name == d)
          ic  <- if (nrow(geo) > 0) geo$icon else "\U0001F3D6\UFE0F"
          actionButton(paste0("dest_btn_", gsub("[^a-zA-Z]", "", d)),
                       paste(ic, sub(" Bali| Lombok", "", d)),
                       class = "btn btn-default btn-sm dest-tab-btn",
                       `data-dest` = d)
        })
      ),
      tags$script(HTML("
        $(document).off('click.tdb').on('click.tdb','.dest-tab-btn',function(){
          var d = $(this).attr('data-dest');
          Shiny.setInputValue('sel_dest_page', d, {priority:'event'});
          $('.dest-tab-btn').removeClass('active-dest');
          $(this).addClass('active-dest');
        });
      "))
    )
  })

  output$ui_dest_page <- renderUI({
    req(mode_rv() == "tour")
    lang <- lang_rv()
    d    <- sel_dest_rv()
    info <- DEST_INFO[[d]]
    if (is.null(info)) return(NULL)
    geo      <- DEST_GEO %>% filter(destination_name == d)
    photo    <- if (d %in% names(DEST_PHOTOS)) DEST_PHOTOS[[d]] else NULL
    maps_url <- if (d %in% names(MAPS_LINKS))   MAPS_LINKS[[d]]  else "#"
    bk       <- if (d %in% names(BOOKING_LINKS)) BOOKING_LINKS[[d]] else NULL
    scr <- if (nrow(dest_scores) > 0) {
      s <- dest_scores %>% filter(destination_name == d)
      if (nrow(s) > 0) round(s$composite_score[1], 1) else "—"
    } else "—"
    tier_class <- list(Luxury = "lux", Mid = "mid", Budget = "bgt")
    tier_icon  <- list(Luxury = "\U2B50\U2B50\U2B50\U2B50\U2B50",
                       Mid    = "\U2B50\U2B50\U2B50",
                       Budget = "\U2B50\U2B50")
    fluidRow(
      column(5,
        box(width = NULL, status = "primary",
          if (!is.null(photo)) tags$div(class = "dest-hero",
            tags$img(src = photo, alt = d),
            tags$div(class = "dest-hero-overlay",
              tags$div(class = "dest-hero-title", paste(info$emoji, d)),
              tags$div(class = "dest-hero-tag", di(d, "tagline", lang))
            )
          ),
          tags$div(class = "dest-meta-pills",
            tags$span(class = "dest-pill score", paste0("\U2B50 ", scr, " ", tr("badge_pt", lang))),
            tags$span(class = "dest-pill month", paste0("\U1F4C5 ", di(d, "best_months", lang))),
            tags$span(class = "dest-pill budget", paste0("\U1F4B0 ", di(d, "budget_est", lang)))
          ),
          tags$a(href = maps_url, target = "_blank", class = "maps-link",
                 "\U0001F4CD ", tr("btn_open_maps", lang)),
          if (!is.null(bk)) tags$div(class = "booking-btns",
            tags$a(href = bk$traveloka, target = "_blank", class = "bk-btn tvk", "Traveloka"),
            tags$a(href = bk$booking,   target = "_blank", class = "bk-btn bkc", "Booking.com"),
            tags$a(href = bk$tiket,     target = "_blank", class = "bk-btn tkt", "Tiket.com"),
            tags$a(href = bk$airbnb,    target = "_blank", class = "bk-btn abn", "Airbnb")),
          tags$div(class = "dest-sec-title", "\U1F31F ", tr("sec_highlights", lang)),
          tags$div(class = "dest-highlight-grid",
            lapply(di(d, "highlights", lang),
                   function(h) tags$div(class = "dest-highlight-item", "\U2713", h))),
          tags$div(class = "dest-sec-title", "\U1F68C ", tr("sec_transport", lang)),
          tags$ul(style = "font-size:12px;color:#475569;line-height:2;padding-left:20px;",
            lapply(di(d, "transport", lang), tags$li)),
          # Vibe
          local({
            sent_row <- if (nrow(sentiment_by) > 0)
              sentiment_by %>% filter(destination_name == d) else tibble()
            if (nrow(sent_row) > 0) {
              pos <- round(sent_row$positive_pct[1], 1)
              neu <- round(sent_row$neutral_pct[1], 1)
              neg <- round(sent_row$negative_pct[1], 1)
              rating_val <- sent_row$avg_rating[1]
              rating_str <- if (!is.na(rating_val) && !is.nan(rating_val) && rating_val > 0)
                paste0(" · \U2B50 ", round(rating_val, 2), " / 5.0") else ""
              tagList(
                tags$div(class = "dest-sec-title",
                         paste0("\U1F4AC ", tr("sec_vibe", lang), rating_str)),
                tags$div(class = "tour-vibe-section",
                  tags$div(class = "tour-vibe-headline",
                           paste0(pos, "% ", tr("tour_pos_review", lang))),
                  tags$div(class = "tour-vibe-row",
                    tags$span(class = "tour-vibe-lbl", tr("vibe_pos", lang)),
                    tags$div(class = "tour-vibe-track",
                      tags$div(class = "tour-vibe-fill tour-vibe-pos",
                               style = paste0("width:", pos, "%"))),
                    tags$span(class = "tour-vibe-pct", style = "color:#10b981;",
                              paste0(pos, "%"))),
                  tags$div(class = "tour-vibe-row",
                    tags$span(class = "tour-vibe-lbl", tr("vibe_neu", lang)),
                    tags$div(class = "tour-vibe-track",
                      tags$div(class = "tour-vibe-fill tour-vibe-neu",
                               style = paste0("width:", neu, "%"))),
                    tags$span(class = "tour-vibe-pct", style = "color:#f59e0b;",
                              paste0(neu, "%"))),
                  tags$div(class = "tour-vibe-row",
                    tags$span(class = "tour-vibe-lbl", tr("vibe_neg", lang)),
                    tags$div(class = "tour-vibe-track",
                      tags$div(class = "tour-vibe-fill tour-vibe-neg",
                               style = paste0("width:", neg, "%"))),
                    tags$span(class = "tour-vibe-pct", style = "color:#ef4444;",
                              paste0(neg, "%")))))
            }
          }),
          # Topic tags
          local({
            lda_row <- if (nrow(lda_by_dest) > 0)
              lda_by_dest %>% filter(destination_name == d) %>%
              arrange(desc(pct)) %>% slice_head(n = 3)
            else tibble()
            if (nrow(lda_row) > 0) {
              labels <- build_topic_labels(lda_keywords, lang)
              tagList(
                tags$div(class = "dest-sec-title",
                         "\U1F3F7\UFE0F ", tr("sec_topic", lang)),
                tags$div(class = "tour-topic-wrap",
                  lapply(lda_row$dominant_topic, function(t) {
                    lbl <- labels[as.character(t)]
                    if (is.na(lbl) || is.null(lbl))
                      lbl <- paste("Topik", t)
                    tags$span(class = "tour-topic-tag", "\U1F3F7", lbl)
                  })))
            }
          })
        )
      ),
      column(7,
        box(width = NULL, status = "success",
          tags$div(class = "dest-sec-title", "\U1F3E8 ", tr("sec_hotels", lang)),
          lapply(info$hotels, function(h) {
            cls <- tier_class[[h$tier]]
            ic  <- tier_icon[[h$tier]]
            tags$div(class = paste("dest-hotel-row", cls),
              tags$div(
                tags$span(style = "font-weight:700;", ic, " ", h$name), tags$br(),
                tags$span(style = "color:#64748b;font-size:11px;",
                          h$tier, " · ", h$price)))
          }),
          tags$div(class = "dest-sec-title", "\U1F4C5 ", tr("sec_itin", lang)),
          local({
            itin <- di(d, "itinerary", lang)
            lapply(names(itin), function(day)
              tags$div(class = "dest-itin-day",
                tags$div(class = "dest-itin-label", day),
                itin[[day]]))
          }),
          tags$div(class = "dest-sec-title", "\U1F4A1 ", tr("sec_tips", lang)),
          local({
            tips_v <- di(d, "tips", lang)
            lapply(seq_along(tips_v), function(i)
              tags$div(class = "dest-tip-item",
                tags$span(style = "color:#0f766e;font-weight:800;flex-shrink:0;",
                          paste0(i, ".")),
                tips_v[[i]]))
          })
        ),
        # Review quotes
        local({
          quotes <- if (nrow(labeled) > 0 && "sentiment_label" %in% names(labeled)) {
            labeled %>%
              filter(destination_name == d,
                     sentiment_label == "positive",
                     nchar(trimws(review_text)) >= 40,
                     nchar(trimws(review_text)) <= 260) %>%
              arrange(desc(prob_positive)) %>%
              slice_head(n = 3)
          } else tibble()
          if (nrow(quotes) > 0)
            tags$div(class = "tour-quote-section",
              tags$div(class = "tour-quote-title",
                ico("comments"), tr("sec_quotes", lang)),
              lapply(seq_len(nrow(quotes)), function(i) {
                q <- quotes[i, ]
                stars <- paste(rep("\U2605", min(round(q$rating), 5)), collapse = "")
                txt   <- trimws(q$review_text)
                if (nchar(txt) > 200) txt <- paste0(substr(txt, 1, 197), "…")
                tags$div(class = "tour-review-card",
                  tags$div(class = "tour-review-text", txt),
                  tags$div(class = "tour-review-meta",
                    tags$span(class = "tour-star", stars),
                    tags$span(class = "tour-review-src", "Google Maps")))
              }))
        }),
        box(width = NULL, status = "info",
          title = tagList(ico("wand-magic-sparkles"), tr("sec_ai_guide", lang)),
          actionButton("btn_ai_dest", tr("btn_ai_dest", lang),
                       icon = ico("lightbulb"), class = "ai-btn"),
          tags$br(), tags$br(),
          uiOutput("ui_ai_dest_output"))
      )
    )
  })

  output$ui_ai_destinasi <- renderUI({
    req(mode_rv() == "tour")
    lang <- lang_rv()
    ai_insight_box(
      heading = tr("ai_dest_h", lang),
      static_bullets = tr("ai_dest_b", lang),
      dynamic_text = rv_ai_destinasi(),
      btn_id = "btn_ai_destinasi_overall",
      btn_label = tr("btn_ai_gen", lang),
      static_note = if (is.null(rv_ai_destinasi())) tr("ai_static_note", lang) else NULL
    )
  })

  observeEvent(input$btn_ai_destinasi_overall, {
    key <- api_key(); lang <- lang_rv()
    if (nchar(trimws(key)) == 0) {
      showNotification(tr("ai_static_note", lang), duration = 4, type = "warning")
      return()
    }
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0("Anda travel curator Indonesia. Beri 4 bullet ", lang_instr,
                       " tentang cara memilih dari 6 destinasi prioritas: Canggu, Ubud, ",
                       "Labuan Bajo, Mandalika, Toba, Likupang. Sertakan pertimbangan ",
                       "musim, cluster wisatawan, hidden gem.")
      result <- call_gemini(prompt, key)
      rv_ai_destinasi(result)
    })
  })

  observeEvent(input$btn_ai_dest, {
    d <- sel_dest_rv(); key <- api_key(); lang <- lang_rv()
    if (nchar(trimws(key)) == 0) {
      rv_ai_dest("\U26A0\UFE0F Masukkan Gemini API Key di tab Pengaturan AI.")
      return()
    }
    info <- DEST_INFO[[d]]
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0(
        "Anda travel blogger expert. Buat panduan singkat ", lang_instr,
        " untuk ", d, " (", di(d, "tagline", lang), "). ",
        "Sertakan: 3 alasan wajib, 1 hidden gem, tips budget, ",
        "waktu ideal & prediksi tren. Format 4 bagian, 2-3 kalimat masing-masing.")
      result <- call_gemini(prompt, key)
      rv_ai_dest(if (!is.null(result)) result
                 else "\U274C Gagal menghubungi Gemini API.")
    })
  })

  output$ui_ai_dest_output <- renderUI({
    lang <- lang_rv()
    txt <- rv_ai_dest()
    if (is.null(txt))
      return(tags$p(style = "color:#64748b;font-size:12.5px;font-style:italic;",
                    tr("ai_click_hint", lang)))
    if (startsWith(txt, "\U26A0") || startsWith(txt, "\U274C"))
      return(tags$div(style = "color:#ef4444;font-size:12.5px;", txt))
    tags$div(class = "ai-insight-card",
      tags$div(class = "ai-insight-head",
        tags$div(class = "ai-insight-title",
          tags$span(class = "ai-spark", "\U2728"),
          tags$span(paste0("Gemini AI - ", sel_dest_rv())))),
      tags$div(class = "ai-insight-body", HTML(gsub("\n", "<br>", txt)))
    )
  })

  invisible(NULL)
}
