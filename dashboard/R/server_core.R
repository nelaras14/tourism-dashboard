# =============================================================================
# Server core: reactives, sidebar, landing, beranda (overview), navigation
# =============================================================================

server_core <- function(input, output, session) {

  # ── Reactive values ──────────────────────────────────────────────────────
  api_key     <- reactiveVal(Sys.getenv("GEMINI_API_KEY", ""))
  mode_rv     <- reactiveVal(NULL)        # NULL = landing; "govt" or "tour"
  lang_rv     <- reactiveVal("id")
  sel_dest_rv <- reactiveVal("Ubud Bali")
  rv_ai_dest  <- reactiveVal(NULL)
  rv_ai_overview <- reactiveVal(NULL)
  rv_ai_sent   <- reactiveVal(NULL)
  rv_ai_profil <- reactiveVal(NULL)
  rv_ai_fc     <- reactiveVal(NULL)
  rv_ai_rec    <- reactiveVal(NULL)
  rv_ai_explorer <- reactiveVal(NULL)
  rv_ai_destinasi <- reactiveVal(NULL)

  # ── Counter animation snippet (re-used) ──────────────────────────────────
  counter_js <- tags$script(HTML("
    (function(){
      setTimeout(function(){
        document.querySelectorAll('.kpi-count').forEach(function(el){
          if(el.dataset.animated==='1') return;
          el.dataset.animated='1';
          var raw = parseFloat((el.dataset.target||'0').replace(/[^0-9.]/g,''));
          if(isNaN(raw)||raw===0){el.textContent=el.dataset.display;return;}
          var disp=el.dataset.display, dur=900, s=performance.now();
          function tick(now){
            var p=Math.min((now-s)/dur,1), ease=1-Math.pow(1-p,3);
            el.textContent=Math.round(ease*raw).toLocaleString('id-ID');
            if(p<1) requestAnimationFrame(tick); else el.textContent=disp;
          }
          requestAnimationFrame(tick);
        });
      },120);
    })();
  "))

  # ── Mode & Lang event handling ───────────────────────────────────────────
  observeEvent(input$set_mode, ignoreInit = TRUE, ignoreNULL = FALSE, {
    val <- input$set_mode
    if (is.null(val) || val == "" || val == "null") {
      mode_rv(NULL); return()
    }
    mode_rv(val)
    if (val == "tour") {
      updateTabItems(session, "tabs", "destinasi")
    } else if (val == "govt") {
      updateTabItems(session, "tabs", "overview")
    }
  })

  observeEvent(input$set_lang, ignoreInit = TRUE, {
    if (!is.null(input$set_lang) && input$set_lang %in% c("id","en"))
      lang_rv(input$set_lang)
  })

  # ── Landing screen — replaces the modal (no white-box artifact) ──────────
  output$ui_landing <- renderUI({
    if (!is.null(mode_rv())) return(NULL)
    lang <- lang_rv()
    tags$div(class = "landing-panel",
      tags$div(class = "landing-box",
        tags$div(style = "display:flex;justify-content:flex-end;gap:6px;margin-bottom:8px;",
          tags$button(class = paste("lang-btn", if (lang == "id") "active" else ""),
                      onclick = "Shiny.setInputValue('set_lang','id',{priority:'event'})",
                      style = "background:#e2e8f0;color:#0f172a!important;",
                      "ID"),
          tags$button(class = paste("lang-btn", if (lang == "en") "active" else ""),
                      onclick = "Shiny.setInputValue('set_lang','en',{priority:'event'})",
                      style = "background:#e2e8f0;color:#0f172a!important;",
                      "EN")
        ),
        tags$div(class = "landing-title",
                 paste("\U0001F1EE\U0001F1E9", tr("landing_title", lang))),
        tags$div(class = "landing-sub", tr("landing_sub", lang)),
        tags$div(class = "landing-cards",
          tags$div(class = "landing-card govt",
            onclick = "Shiny.setInputValue('set_mode','govt',{priority:'event'})",
            tags$div(class = "lc-icon", "\U0001F3DB\UFE0F"),
            tags$div(class = "lc-title", tr("landing_govt_title", lang)),
            tags$div(class = "lc-desc", tr("landing_govt_desc", lang)),
            tags$div(class = "lc-features",
              "\U0001F4CA ", tr("landing_govt_f1", lang), tags$br(),
              "\U0001F4C8 ", tr("landing_govt_f2", lang), tags$br(),
              "\U0001F5FA\UFE0F ", tr("landing_govt_f3", lang), tags$br(),
              "\U0001F4CB ", tr("landing_govt_f4", lang)
            )
          ),
          tags$div(class = "landing-card tour",
            onclick = "Shiny.setInputValue('set_mode','tour',{priority:'event'})",
            tags$div(class = "lc-icon", "\U00002708\UFE0F"),
            tags$div(class = "lc-title", tr("landing_tour_title", lang)),
            tags$div(class = "lc-desc", tr("landing_tour_desc", lang)),
            tags$div(class = "lc-features",
              "\U0001F3DD\UFE0F ", tr("landing_tour_f1", lang), tags$br(),
              "\U0001F916 ", tr("landing_tour_f2", lang), tags$br(),
              "\U0001F3E8 ", tr("landing_tour_f3", lang), tags$br(),
              "\U0001F4C5 ", tr("landing_tour_f4", lang)
            )
          )
        ),
        tags$div(class = "landing-hint",
          ico("circle-info"), " ", tr("landing_hint", lang))
      )
    )
  })

  # ── Sidebar menu ─────────────────────────────────────────────────────────
  menu_specs <- list(
    list(tab="overview",    key="menu_home",     key_tour="menu_home_tour",    icon="house",                  show=c("govt","tour")),
    list(tab="destinasi",   key="menu_dest",                                   icon="umbrella-beach",         show=c("tour")),
    list(tab="sentiment",   key="menu_sent",                                   icon="face-smile",             show=c("govt")),
    list(tab="profil",      key="menu_profil",                                 icon="user-group",             show=c("govt")),
    list(tab="forecast",    key="menu_forecast",                               icon="chart-line",             show=c("govt")),
    list(tab="rekomendasi", key="menu_rec",      key_tour="menu_rec_tour",     icon="map",                    show=c("govt","tour")),
    list(tab="explorer",    key="menu_explorer",                               icon="magnifying-glass-chart", show=c("govt")),
    list(tab="settings",    key="menu_settings", key_tour="menu_settings_tour",icon="robot",                  show=c("govt","tour"))
  )

  output$ui_sidebar_menu <- renderUI({
    lang <- lang_rv()
    m    <- mode_rv()
    if (is.null(m)) return(NULL)
    items <- Filter(function(s) m %in% s$show, menu_specs)
    do.call(sidebarMenu, c(
      list(id = "tabs"),
      lapply(items, function(s) {
        key_use <- if (m == "tour" && !is.null(s$key_tour)) s$key_tour else s$key
        menuItem(tr(key_use, lang), tabName = s$tab, icon = ico(s$icon))
      })
    ))
  })

  output$ui_sidebar_info <- renderUI({
    lang <- lang_rv()
    m    <- mode_rv()
    if (is.null(m)) return(NULL)

    label <- if (m == "govt")
      paste("\U0001F3DB\UFE0F", tr("mode_govt", lang)) else
      paste("\U00002708\UFE0F", tr("mode_tour", lang))

    tags$div(class = "si",
      tags$strong(ico("eye"), tr("si_mode", lang)),
      tags$div(style = "margin-top:6px;",
        tags$span(class = paste("mode-badge", m),
          onclick = "Shiny.setInputValue('set_mode','',{priority:'event'})",
          label,
          tags$span(style = "opacity:.7;margin-left:6px;font-size:10px;", "↺")
        )
      ),
      tags$hr(),
      tags$strong(ico("language"), tr("si_lang", lang)),
      tags$div(style = "display:flex;gap:6px;margin-top:5px;",
        tags$button(class = paste("lang-btn", if (lang == "id") "active" else ""),
          onclick = "Shiny.setInputValue('set_lang','id',{priority:'event'})",
          "ID"),
        tags$button(class = paste("lang-btn", if (lang == "en") "active" else ""),
          onclick = "Shiny.setInputValue('set_lang','en',{priority:'event'})",
          "EN")
      ),
      tags$hr(),
      tags$strong(ico("database"), tr("si_data", lang)),
      "Google Maps · TripAdvisor · Google Trends", tags$br(),
      "BPS · Kemenpar · Google Play",
      tags$hr(),
      tags$strong(ico("brain"), tr("si_method", lang)),
      tags$div(style = "margin-top:4px;",
        tags$span(class = "badge-ml", "SVM\U000000D72"),
        tags$span(class = "badge-ml", "K-Means"),
        tags$span(class = "badge-ml", "LDA"),
        tags$span(class = "badge-ml", "SARIMA")
      ),
      tags$hr(),
      tags$strong(ico("location-dot"), tr("si_dest", lang)),
      "Bali · Labuan Bajo · Mandalika", tags$br(),
      "Danau Toba · Likupang"
    )
  })

  # ── API key ──────────────────────────────────────────────────────────────
  observeEvent(input$save_key, {
    key  <- trimws(input$gemini_key %||% "")
    api_key(key)
    lang <- lang_rv()
    if (nchar(key) == 0) {
      output$api_status <- renderUI(
        tags$div(style = "color:#64748b;",
                 ico("info-circle"), " ", tr("api_static", lang)))
      return()
    }
    output$api_status <- renderUI(
      tags$div(style = "color:#0ea5e9;font-style:italic;",
               ico("spinner"), " ", tr("api_testing", lang)))
    result <- call_gemini_debug("Reply with: API OK", key)
    output$api_status <- renderUI({
      if (isTRUE(result$ok))
        tags$div(style = "color:#10b981;font-weight:600;",
                 ico("check-circle"), " ",
                 paste(tr("api_valid", lang), result$msg))
      else
        tags$div(
          tags$div(style = "color:#ef4444;font-weight:600;",
                   ico("times-circle"), " ", tr("api_error", lang)),
          tags$div(style = "font-size:11px;color:#64748b;margin-top:5px;",
                   result$msg),
          tags$br(),
          tags$div(style = "font-size:11.5px;color:#475569;",
                   "\U0001F4A1 ", tr("api_help", lang), " ",
                   tags$a(href = "https://aistudio.google.com/app/apikey",
                          target = "_blank", style = "color:#0ea5e9;",
                          "aistudio.google.com/app/apikey"))
        )
    })
  })

  `%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

  # =========================================================================
  # SIDEBAR-LEVEL: dest selection navigation
  # =========================================================================
  observeEvent(input$goto_destinasi, {
    updateTabItems(session, "tabs", "destinasi")
  }, ignoreNULL = TRUE)

  observeEvent(input$sel_dest_page, {
    sel_dest_rv(input$sel_dest_page)
    rv_ai_dest(NULL)
  })

  # =========================================================================
  # TAB 1: BERANDA — overview content (mode-aware, lang-aware)
  # =========================================================================
  output$ui_overview_content <- renderUI({
    req(mode_rv())
    m <- mode_rv()
    lang <- lang_rv()

    if (m == "govt") {
      acc_str <- tryCatch({
        row1 <- if (nrow(model_eval) > 0)
          model_eval %>% filter(grepl("GMaps|Dest", model, ignore.case = TRUE)) %>% slice(1)
          else NULL
        if (is.null(row1) || nrow(row1) == 0) row1 <- model_eval[1, ]
        if (!is.null(row1) && nrow(row1) > 0 && "accuracy" %in% names(row1))
          sprintf("%.1f%%", as.numeric(row1$accuracy) * 100) else "96.6%"
      }, error = function(e) "96.6%")

      tagList(
        counter_js,
        tags$div(class = "dash-greeting",
          tags$div(class = "dash-greeting-title",
                   "\U0001F4CA ", tr("greet_govt_title", lang)),
          tags$div(class = "dash-greeting-sub", tr("greet_govt_sub", lang)),
          tags$span(class = "dash-greeting-badge",
                    "\U2728 ", tr("greet_updated", lang), ":",
                    format(Sys.Date(), "%d %B %Y"))
        ),
        tags$div(class = "kpi-grid kpi-grid-4",
          kpi_card(tr("kpi_g1", lang),
            tags$span(class = "kpi-count",
              `data-target` = as.character(nrow(labeled)),
              `data-display`= format(nrow(labeled), big.mark = ","),
              format(nrow(labeled), big.mark = ",")),
            tr("kpi_g1_sub", lang),
            paste(tr("kpi_link_explorer", lang), "\U203A"),
            "teal", "\U0001F4AC"),
          kpi_card(tr("kpi_g2", lang),
            acc_str, tr("kpi_g2_sub", lang),
            paste(tr("kpi_link_kernel", lang), "\U203A"),
            "green", "\U0001F3AF"),
          kpi_card(tr("kpi_g3", lang),
            paste(if (nrow(cluster_prof) > 0) nrow(cluster_prof) else 4,
                  if (lang == "en") "Types" else "Tipe"),
            tr("kpi_g3_sub", lang),
            paste(tr("kpi_link_profil", lang), "\U203A"),
            "violet", "\U0001F465"),
          kpi_card(tr("kpi_g4", lang),
            "6", tr("kpi_g4_sub", lang),
            paste(tr("kpi_link_dest6", lang), "\U203A"),
            "amber", "\U0001F4CD")
        ),
        fluidRow(class = "row-tight",
          column(7,
            tags$div(class = "map-panel",
              tags$div(class = "map-panel-hd",
                ico("map-location-dot"), tr("box_map", lang)),
              leafletOutput("map_dest", height = 380)
            )
          ),
          column(5,
            box(width = NULL,
              title = tagList(ico("ranking-star"), tr("box_rank", lang)),
              uiOutput("ui_govt_ranking"))
          )
        ),
        fluidRow(class = "row-tight",
          column(8,
            box(width = NULL,
              title = tagList(ico("table"), tr("box_summary", lang)),
              DTOutput("tbl_summary"))
          ),
          column(4,
            box(width = NULL,
              title = tagList(ico("gears"), tr("box_pipeline", lang)),
              uiOutput("ui_pipeline_info"))
          )
        ),
        # AI Insight — Gemini overview
        ai_insight_box(
          heading        = tr("ai_overview_h", lang),
          static_bullets = tr("ai_overview_b", lang),
          dynamic_text   = rv_ai_overview(),
          btn_id         = "btn_ai_overview",
          btn_label      = tr("btn_ai_gen", lang),
          static_note    = if (is.null(rv_ai_overview())) tr("ai_static_note", lang) else NULL
        )
      )

    } else {
      # ── TOURIST MODE ──
      best_dest <- if (nrow(dest_scores) > 0)
        dest_scores %>% arrange(desc(composite_score)) %>% slice(1)
        else tibble(destination_name = "Ubud Bali", composite_score = 92.7)
      most_loved <- if (nrow(sentiment_by) > 0)
        sentiment_by %>% arrange(desc(positive_pct)) %>% slice(1)
        else tibble(destination_name = "Danau Toba", positive_pct = 86.3)
      best_name  <- sub(" Bali| Lombok", "", best_dest$destination_name[1])
      loved_name <- sub(" Bali| Lombok", "", most_loved$destination_name[1])

      tagList(
        counter_js,
        tags$div(class = "dash-greeting",
          tags$div(class = "dash-greeting-title",
                   "\U0001F1EE\U0001F1E9 ", tr("greet_tour_title", lang)),
          tags$div(class = "dash-greeting-sub", tr("greet_tour_sub", lang)),
          tags$span(class = "dash-greeting-badge",
                    "\U2728", format(nrow(labeled), big.mark = ","),
                    tr("greet_reviews", lang))
        ),
        fluidRow(class = "row-tight",
          column(8,
            tags$div(class = "kpi-grid kpi-grid-3",
              kpi_card(tr("kpi_t1", lang),
                tags$span(class = "kpi-count",
                  `data-target` = as.character(round(best_dest$composite_score[1])),
                  `data-display`= paste0(round(best_dest$composite_score[1]),
                                          " ", tr("badge_pt", lang)),
                  paste0(round(best_dest$composite_score[1]),
                         " ", tr("badge_pt", lang))),
                paste("\U2605", best_name),
                paste(tr("kpi_t1_sub", lang), "\U203A"),
                "teal", "\U2605"),
              kpi_card(tr("kpi_t2", lang),
                tags$span(class = "kpi-count",
                  `data-target` = as.character(round(most_loved$positive_pct[1])),
                  `data-display`= paste0(round(most_loved$positive_pct[1]), "%"),
                  paste0(round(most_loved$positive_pct[1]), "%")),
                paste("\U2764", loved_name),
                paste(tr("kpi_t2_sub", lang), "\U203A"),
                "coral", "\U2764"),
              kpi_card(tr("kpi_t3", lang),
                tags$span(class = "kpi-count",
                  `data-target` = as.character(nrow(labeled)),
                  `data-display`= format(nrow(labeled), big.mark = ","),
                  format(nrow(labeled), big.mark = ",")),
                "Google Maps Reviews",
                paste(tr("kpi_t3_sub", lang), "\U203A"),
                "violet", "\U0001F4AC")
            ),
            tags$div(class = "type-selector-wrap",
              tags$div(class = "type-selector-label", tr("tour_type_label", lang)),
              tags$div(class = "tour-type-grid",
                tags$div(class = "tour-type-card", onclick = "selectTourType('pantai',this)",
                  tags$span(class = "tt-icon", "\U0001F3D6\UFE0F"),
                  tags$span(class = "tt-label", tr("tour_type_pantai", lang))),
                tags$div(class = "tour-type-card", onclick = "selectTourType('alam',this)",
                  tags$span(class = "tt-icon", "\U0001F9D7"),
                  tags$span(class = "tt-label", tr("tour_type_alam", lang))),
                tags$div(class = "tour-type-card", onclick = "selectTourType('budaya',this)",
                  tags$span(class = "tt-icon", "\U0001F3DB\UFE0F"),
                  tags$span(class = "tt-label", tr("tour_type_budaya", lang))),
                tags$div(class = "tour-type-card", onclick = "selectTourType('agro',this)",
                  tags$span(class = "tt-icon", "\U0001F33E"),
                  tags$span(class = "tt-label", tr("tour_type_agro", lang)))
              ),
              tags$script(HTML("
                var _ttMap={pantai:['Canggu Bali','Mandalika Lombok'],
                             alam:['Labuan Bajo','Likupang'],
                             budaya:['Danau Toba','Ubud Bali'],
                             agro:['Ubud Bali','Danau Toba']};
                window.selectTourType=function(t,el){
                  document.querySelectorAll('.tour-type-card').forEach(function(c){c.classList.remove('active');});
                  el.classList.add('active');
                  var m=_ttMap[t]||[];
                  document.querySelectorAll('.tdl-card').forEach(function(c){
                    var n=c.getAttribute('data-dest');
                    if(m.indexOf(n)>=0){c.classList.add('matched');c.classList.remove('dimmed');}
                    else{c.classList.remove('matched');c.classList.add('dimmed');}
                  });
                };
              "))
            ),
            uiOutput("ui_tour_dest_cards")
          ),
          column(4,
            tags$div(class = "map-panel",
              tags$div(class = "map-panel-hd",
                ico("map-location-dot"), tr("box_map_short", lang)),
              leafletOutput("map_dest", height = 420)
            ),
            uiOutput("ui_tour_satisfaction")
          )
        ),
        # AI Insight on the home page (tourist)
        ai_insight_box(
          heading        = tr("ai_overview_h", lang),
          static_bullets = tr("ai_overview_b", lang),
          dynamic_text   = rv_ai_overview(),
          btn_id         = "btn_ai_overview",
          btn_label      = tr("btn_ai_gen", lang),
          static_note    = if (is.null(rv_ai_overview())) tr("ai_static_note", lang) else NULL
        )
      )
    }
  })

  # ── Tourist destination cards (2-col grid) ────────────────────────────────
  output$ui_tour_dest_cards <- renderUI({
    req(mode_rv() == "tour")
    lang <- lang_rv()
    dest_order <- if (nrow(dest_scores) > 0)
      dest_scores %>% arrange(desc(composite_score)) %>% pull(destination_name)
      else DEST_6
    CLUSTER_MATCH <- list(
      "Canggu Bali" = list(id = "Pantai & Kuliner", en = "Beach & Cuisine"),
      "Ubud Bali"   = list(id = "Budaya & Agrowisata", en = "Culture & Agro"),
      "Labuan Bajo" = list(id = "Petualang Alam", en = "Nature Adventurer"),
      "Mandalika Lombok" = list(id = "Pantai & MotoGP", en = "Beach & MotoGP"),
      "Danau Toba"  = list(id = "Budaya & Alam", en = "Culture & Nature"),
      "Likupang"    = list(id = "Diving & Eco", en = "Diving & Eco")
    )
    tags$div(class = "tour-dest-grid-2",
      lapply(dest_order, function(d) {
        photo <- if (d %in% names(DEST_PHOTOS)) DEST_PHOTOS[[d]] else NULL
        bk    <- if (d %in% names(BOOKING_LINKS)) BOOKING_LINKS[[d]] else NULL
        tag   <- di(d, "tagline", lang)
        geo   <- DEST_GEO %>% filter(destination_name == d)
        scr   <- if (nrow(dest_scores) > 0) {
          s <- dest_scores %>% filter(destination_name == d)
          if (nrow(s) > 0) round(s$composite_score[1], 0) else 50
        } else 50
        pos_pct <- if (nrow(sentiment_by) > 0) {
          s <- sentiment_by %>% filter(destination_name == d)
          if (nrow(s) > 0) round(s$positive_pct[1], 0) else 80
        } else 80
        ico <- if (nrow(geo) > 0) geo$icon[1] else "\U0001F3D6\UFE0F"
        ml  <- CLUSTER_MATCH[[d]][[lang]] %||% CLUSTER_MATCH[[d]][["id"]]
        tags$div(class = "tdl-card", `data-dest` = d,
          if (!is.null(photo)) tags$img(src = photo, alt = d),
          tags$div(class = "tdl-body",
            tags$div(class = "tdl-name", paste(ico, d)),
            tags$div(class = "tdl-tag", tag),
            tags$div(class = "tdl-badges",
              tags$span(class = "tdl-badge sc",
                       paste0("\U2605 ", scr, " ", tr("badge_pt", lang))),
              tags$span(class = "tdl-badge pct",
                       paste0("\U2764 ", pos_pct, "% ", tr("badge_like", lang))),
              tags$span(class = "tdl-badge tp", paste0("\U2713 ", ml))
            ),
            tags$div(class = "tdl-actions",
              tags$a(href = "javascript:void(0)", class = "tdl-btn ex",
                onclick = paste0(
                  "event.stopPropagation();",
                  "Shiny.setInputValue('sel_dest_page','", d,
                  "',{priority:'event'});",
                  "Shiny.setInputValue('goto_destinasi',Date.now(),{priority:'event'});"),
                tr("btn_explore", lang)),
              if (!is.null(bk))
                tags$a(href = bk$traveloka, target = "_blank", class = "tdl-btn bk",
                       onclick = "event.stopPropagation();", tr("btn_book", lang))
            )
          )
        )
      })
    )
  })

  output$ui_tour_satisfaction <- renderUI({
    req(mode_rv() == "tour")
    lang <- lang_rv()
    if (nrow(sentiment_by) == 0) return(NULL)
    df_s <- sentiment_by %>%
      arrange(desc(positive_pct)) %>%
      select(destination_name, positive_pct)
    tags$div(class = "map-panel", style = "margin-top:14px;",
      tags$div(class = "map-panel-hd",
        ico("heart"), tr("box_satisfaction", lang)),
      tags$div(style = "padding:12px 16px;",
        lapply(seq_len(nrow(df_s)), function(i) {
          r   <- df_s[i, ]
          nm  <- sub(" Bali| Lombok", "", r$destination_name)
          pct <- round(r$positive_pct, 0)
          tags$div(style = "margin-bottom:10px;",
            tags$div(style = "display:flex;justify-content:space-between;margin-bottom:4px;",
              tags$span(style = "font-size:11.5px;font-weight:600;color:#374151;", nm),
              tags$span(style = "font-size:11.5px;font-weight:700;color:#0f766e;",
                       paste0(pct, "%"))
            ),
            tags$div(style = "height:6px;background:#f3f4f6;border-radius:3px;overflow:hidden;",
              tags$div(style = paste0(
                "height:100%;width:", pct,
                "%;background:linear-gradient(90deg,#0f766e,#14b8a6);",
                "border-radius:3px;transition:width .9s ease;"))
            )
          )
        })
      )
    )
  })

  # ── Government ranking list ──────────────────────────────────────────────
  output$ui_govt_ranking <- renderUI({
    req(mode_rv() == "govt")
    df <- if (nrow(dest_scores) > 0) {
      dest_scores %>% arrange(desc(composite_score)) %>%
        select(destination_name, composite_score)
    } else {
      tibble(destination_name = DEST_6,
             composite_score  = c(92.7, 62.1, 57.5, 54.8, 48.2, 45.5))
    }
    max_s <- max(df$composite_score, na.rm = TRUE)
    tags$div(style = "padding:4px 0;",
      lapply(seq_len(nrow(df)), function(i) {
        r     <- df[i, ]
        scr   <- round(r$composite_score, 1)
        pct_w <- round(scr / max_s * 100, 0)
        col   <- DEST_PAL[r$destination_name]
        if (is.na(col)) col <- "#14b8a6"
        rank_cls <- if (i <= 3) "exec-rank-num top" else "exec-rank-num"
        ico <- DEST_GEO %>% filter(destination_name == r$destination_name) %>%
          pull(icon) %>% first()
        tags$div(class = "exec-rank-row",
          tags$span(class = rank_cls, paste0("#", i)),
          tags$span(class = "exec-rank-name",
                    if (length(ico) > 0) paste(ico, r$destination_name)
                    else r$destination_name),
          tags$div(class = "exec-rank-bar-wrap",
            tags$div(class = "exec-rank-bar-bg",
              tags$div(class = "exec-rank-bar-fill",
                style = paste0("width:", pct_w,
                               "%;background:linear-gradient(90deg,",
                               col, ",", col, "cc);")))),
          tags$span(class = "exec-rank-score", paste0(scr))
        )
      })
    )
  })

  # ── Map (cached) ──────────────────────────────────────────────────────────
  output$map_dest <- renderLeaflet({
    req(mode_rv())
    df <- DEST_GEO
    if (nrow(sentiment_by) > 0)
      df <- left_join(df, sentiment_by %>%
                        select(destination_name, positive_pct, avg_rating),
                      by = "destination_name")
    else { df$positive_pct <- 75; df$avg_rating <- NA_real_ }
    df$positive_pct[is.na(df$positive_pct)] <- 75
    df$avg_rating[is.nan(df$avg_rating) | is.na(df$avg_rating)] <- NA_real_
    bar_c <- unname(DEST_PAL[df$destination_name])
    bar_c[is.na(bar_c)] <- "#888"

    if (nrow(dest_scores) > 0) {
      df <- left_join(df,
                      dest_scores %>% select(destination_name, composite_score),
                      by = "destination_name")
      df$composite_score[is.na(df$composite_score)] <- 50
    } else df$composite_score <- 50

    photo_urls <- DEST_PHOTOS[df$destination_name]
    maps_urls  <- MAPS_LINKS[df$destination_name]
    popup_html <- paste0(
      "<div style='font-family:Inter,sans-serif;min-width:230px;padding:0;overflow:hidden;border-radius:10px;'>",
      "<img src='", photo_urls, "' style='width:100%;height:115px;object-fit:cover;display:block;'>",
      "<div style='padding:11px 13px;'>",
      "<b style='font-size:14.5px;'>", df$icon, " ", df$destination_name,"</b><br>",
      "<em style='color:#64748b;font-size:11px;'>", df$desc_id, "</em>",
      "<hr style='margin:6px 0;border-color:#e2e8f0;'>",
      "<b>Region:</b> ", df$region, "<br>",
      "<b>Sentimen Positif:</b> ", round(df$positive_pct, 0), "%<br>",
      "<b>Avg Rating:</b> ", fmt_r(df$avg_rating), " \U2605<br>",
      "<b>Skor Komposit:</b> ", round(df$composite_score, 1), "/100<br>",
      "<a href='", maps_urls, "' target='_blank' style='display:inline-block;margin-top:8px;",
      "background:#0f766e;color:#fff;font-size:11px;font-weight:700;padding:5px 13px;",
      "border-radius:20px;text-decoration:none;'>\U0001F4CD Buka Google Maps</a>",
      "</div></div>"
    )
    leaflet(df, options = leafletOptions(zoomControl = TRUE,
                                         attributionControl = FALSE)) %>%
      addProviderTiles(providers$CartoDB.Positron) %>%
      addCircleMarkers(~lng, ~lat,
                       radius      = ~6 + composite_score / 12,
                       color       = bar_c,
                       fillColor   = bar_c,
                       fillOpacity = .85,
                       weight      = 2.5,
                       opacity     = 1,
                       popup       = popup_html,
                       label       = ~paste0(icon, " ", destination_name)) %>%
      setView(lng = 113, lat = -3, zoom = 5)
  }) %>% bindCache(mode_rv(), nrow(sentiment_by), nrow(dest_scores))

  output$tbl_summary <- renderDT({
    req(mode_rv() == "govt")
    df <- dash_summary
    if (nrow(df) == 0) return(datatable(tibble()))
    df %>%
      mutate(
        avg_rating = round(ifelse(is.nan(avg_rating) | is.na(avg_rating) | avg_rating == 0,
                                  NA_real_, avg_rating), 2),
        across(where(is.numeric), ~round(.x, 1))
      ) %>%
      datatable(options = list(pageLength = 6, dom = "t", scrollX = TRUE),
                rownames = FALSE, class = "compact hover stripe") %>%
      formatStyle("positive_pct",
                  background = styleColorBar(c(0, 100), "#a7f3d0"),
                  backgroundSize = "98% 70%", backgroundRepeat = "no-repeat",
                  backgroundPosition = "center")
  })

  output$ui_pipeline_info <- renderUI({
    req(mode_rv() == "govt")
    lang <- lang_rv()
    pipeline <- list(
      list(n = 1, col = "#0EA5E9", lbl_k = "pl_svm1", desc_k = "pl_svm1_d"),
      list(n = 2, col = "#10B981", lbl_k = "pl_svm2", desc_k = "pl_svm2_d"),
      list(n = 3, col = "#F97316", lbl_k = "pl_km",   desc_k = "pl_km_d"),
      list(n = 4, col = "#8B5CF6", lbl_k = "pl_lda",  desc_k = "pl_lda_d"),
      list(n = 5, col = "#EF4444", lbl_k = "pl_sar",  desc_k = "pl_sar_d")
    )
    tags$div(
      lapply(pipeline, function(m) {
        tags$div(
          style = paste0("display:flex;align-items:flex-start;gap:11px;",
                         "padding:10px 0;border-bottom:1px solid #f0f4f8;"),
          tags$div(style = paste0("background:", m$col, ";color:#fff;border-radius:50%;",
                                  "width:30px;height:30px;display:flex;align-items:center;",
                                  "justify-content:center;flex-shrink:0;font-size:12.5px;",
                                  "font-weight:800;"),
                   as.character(m$n)),
          tags$div(
            tags$div(style = "font-size:12.5px;font-weight:700;color:#0f172a;",
                     tr(m$lbl_k, lang)),
            tags$div(style = "font-size:11px;color:#64748b;margin-top:2px;",
                     tr(m$desc_k, lang))
          )
        )
      })
    )
  })

  # AI overview generator
  observeEvent(input$btn_ai_overview, {
    key <- api_key()
    lang <- lang_rv()
    if (nchar(trimws(key)) == 0) {
      showNotification(paste("\U26A0\UFE0F", tr("ai_static_note", lang)),
                       duration = 4, type = "warning")
      return()
    }
    withProgress(message = tr("ai_loading", lang), value = 0.6, {
      scores_txt <- if (nrow(dest_scores) > 0) {
        df_s <- dest_scores %>% arrange(desc(composite_score))
        paste(sprintf("%s (%.1f)", df_s$destination_name, df_s$composite_score),
              collapse = ", ")
      } else "Ubud (92.7), Toba (62.1), Labuan Bajo (57.5)"
      lang_instr <- if (lang == "en") "in English" else "dalam bahasa Indonesia"
      prompt <- paste0(
        "Anda konsultan pariwisata Indonesia. Berikan insight strategis ",
        lang_instr, " (5 poin bullet, singkat, actionable):\n",
        "Ranking: ", scores_txt, "\n",
        "SVM 96.6%, K-Means 4 cluster, LDA 7 topik, SARIMA 26 minggu.\n",
        "Fokus: prioritas promosi, intervensi, peluang.")
      result <- call_gemini(prompt, key)
      rv_ai_overview(if (!is.null(result)) result else NULL)
      if (is.null(result))
        showNotification("Gemini API gagal", duration = 4, type = "error")
    })
  })

  # Return reactives + helpers needed by other server modules
  list(
    api_key = api_key, mode_rv = mode_rv, lang_rv = lang_rv,
    sel_dest_rv = sel_dest_rv, rv_ai_dest = rv_ai_dest,
    rv_ai_overview = rv_ai_overview, rv_ai_sent = rv_ai_sent,
    rv_ai_profil = rv_ai_profil, rv_ai_fc = rv_ai_fc,
    rv_ai_rec = rv_ai_rec, rv_ai_explorer = rv_ai_explorer,
    rv_ai_destinasi = rv_ai_destinasi,
    counter_js = counter_js
  )
}
