# =============================================================================
# Helper functions — formatting, plotly theme, Gemini, derived labels
# =============================================================================

fmt_r <- function(x) ifelse(is.nan(x)|is.na(x)|x==0,"N/A",sprintf("%.2f",x))

# ── Indonesian relative-time date parser ─────────────────────────────────────
# Google Maps reviews come with strings like "2 bulan lalu", "Diedit 5 tahun lalu",
# "sebulan lalu", "setahun lalu". Convert each to an absolute Date relative to ref.
parse_id_dates <- function(vec, ref = Sys.Date()) {
  v <- tolower(trimws(vec))
  v <- sub("^diedit\\s+", "", v)
  v <- sub("^sehari", "1 hari", v)
  v <- sub("^seminggu", "1 minggu", v)
  v <- sub("^sebulan", "1 bulan", v)
  v <- sub("^setahun", "1 tahun", v)
  m <- regmatches(v, regexec("^(\\d+)\\s*(hari|minggu|bulan|tahun)\\s*lalu", v))
  out <- rep(as.Date(NA), length(v))
  for (i in seq_along(m)) {
    g <- m[[i]]
    if (length(g) >= 3) {
      n <- suppressWarnings(as.integer(g[2])); u <- g[3]
      d <- switch(u, hari = n, minggu = n * 7,
                     bulan = n * 30, tahun = n * 365, NA_integer_)
      if (!is.na(d) && !is.na(n)) out[i] <- ref - d
    }
  }
  out
}

# ── Icon helper — emoji-based, NEVER renders as empty box ────────────────────
# Replaces shiny::icon() entirely. Emoji are part of every OS font stack so
# they don't depend on FontAwesome being downloaded/parsed correctly.
ICONS_EMOJI <- c(
  # menu / nav
  "house" = "\U0001F3E0", "home" = "\U0001F3E0",
  "umbrella-beach" = "\U0001F3D6\UFE0F",
  "face-smile" = "\U0001F60A", "face-smile-beam" = "\U0001F60A",
  "user-group" = "\U0001F465", "user-tag" = "\U0001F464",
  "chart-line" = "\U0001F4C8", "chart-area" = "\U0001F4C8",
  "chart-column" = "\U0001F4CA", "chart-bar" = "\U0001F4CA",
  "chart-pie" = "\U0001F967",
  "map" = "\U0001F5FA\UFE0F",
  "map-location-dot" = "\U0001F4CD", "map-marker" = "\U0001F4CD",
  "magnifying-glass-chart" = "\U0001F50E",
  "robot" = "\U0001F916",
  # sidebar info
  "eye" = "\U0001F441\UFE0F",
  "language" = "\U0001F310",
  "database" = "\U0001F4BE",
  "brain" = "\U0001F9E0",
  "location-dot" = "\U0001F4CD",
  # box titles
  "compass" = "\U0001F9ED",
  "ranking-star" = "\U0001F3C6",
  "table" = "\U0001F4CB", "table-list" = "\U0001F4CB",
  "gears" = "\U2699\UFE0F", "gear" = "\U2699\UFE0F",
  "filter" = "\U0001F50D",
  "sliders" = "\U0001F39B\UFE0F",
  "mobile-screen-button" = "\U0001F4F1", "mobile" = "\U0001F4F1",
  "hashtag" = "#\UFE0F\U20E3",
  "compass-drafting" = "\U0001F9F0",
  "plane-arrival" = "\U0001F6EC",
  "plane-departure" = "\U0001F6EB",
  "bullseye" = "\U0001F3AF",
  "medal" = "\U0001F3C5",
  "heart" = "\U2764\UFE0F",
  "landmark" = "\U0001F3DB\UFE0F",
  "scale-balanced" = "\U2696\UFE0F",
  "star-half-stroke" = "\U2B50",
  "comment-dots" = "\U0001F4AC", "comments" = "\U0001F4AC",
  "calendar-days" = "\U0001F4C5",
  "wand-magic-sparkles" = "\U2728",
  "key" = "\U0001F511",
  "circle-info" = "\U2139\UFE0F", "info-circle" = "\U2139\UFE0F",
  "server" = "\U0001F5A5\UFE0F",
  "times-circle" = "\U274C",
  "check-circle" = "\U2705", "check" = "\U2713",
  "spinner" = "\U23F3",
  "lightbulb" = "\U0001F4A1",
  "circle-question" = "\U2753",
  "users" = "\U0001F465"
)

ico <- function(name, ...) {
  emo <- ICONS_EMOJI[[name]]
  if (is.null(emo) || is.na(emo)) emo <- "\U2022"
  # Use <i> so shinydashboard::menuItem (which calls tagAssert(type="i")) accepts it
  shiny::tags$i(class = "ico-em", emo, role = "img", `aria-hidden` = "true")
}

# Modern plotly theme — applies to every chart via rp()
# Inter font, transparent bg, soft grid, smooth transitions, premium hover label
rp <- function(p) {
  p %>%
    plotly::config(responsive = TRUE, displayModeBar = FALSE,
                   doubleClick = "reset+autosize") %>%
    plotly::layout(
      paper_bgcolor = "transparent",
      plot_bgcolor  = "transparent",
      font = list(family = "'Inter','Segoe UI',sans-serif",
                  size = 11.5, color = "#1f2937"),
      margin = list(t = 28, b = 60, l = 55, r = 18),
      hoverlabel = list(
        bgcolor     = "rgba(15,23,42,.92)",
        bordercolor = "rgba(20,184,166,.6)",
        font        = list(family = "Inter", size = 12, color = "#fff")
      ),
      xaxis = list(
        showgrid    = FALSE,
        showline    = FALSE,
        zeroline    = FALSE,
        tickfont    = list(size = 11, color = "#475569"),
        title       = list(font = list(size = 11.5, color = "#64748b"))
      ),
      yaxis = list(
        showgrid    = TRUE,
        gridcolor   = "rgba(15,23,42,.06)",
        zeroline    = FALSE,
        tickfont    = list(size = 11, color = "#475569"),
        title       = list(font = list(size = 11.5, color = "#64748b"))
      ),
      transition = list(duration = 600, easing = "cubic-in-out"),
      legend = list(font = list(size = 11, color = "#334155"),
                    bgcolor = "rgba(255,255,255,0)")
    )
}

# ── Bar styling helper — rounded corners + white separator + soft outline ───
bar_marker <- function(colors, opacity = 0.92) {
  list(
    color = colors,
    opacity = opacity,
    line = list(color = "rgba(255,255,255,.85)", width = 1.5),
    cornerradius = 6
  )
}

# ── Gradient line fill helper — for area/line charts ────────────────────────
fill_alpha <- function(hex, a = 0.18) {
  rgb <- col2rgb(hex)
  sprintf("rgba(%d,%d,%d,%.3f)", rgb[1], rgb[2], rgb[3], a)
}

# ── Floating-segment stacked bar builder (style ref: image #22) ─────────────
# df_long must have columns: x_col (category), y_col (value 0..100 typically),
#                            seg_col (segment label), order = factor levels.
# Each segment becomes its own rounded "pill", separated by gap_pct.
floating_stacked_bar <- function(df_long, x_col, y_col, seg_col,
                                 seg_order, palette, gap_pct = 1.2,
                                 cornerradius = 14, hover_unit = "%") {
  df <- df_long
  df[[seg_col]] <- factor(df[[seg_col]], levels = seg_order)
  df <- df %>%
    dplyr::arrange(.data[[x_col]], .data[[seg_col]]) %>%
    dplyr::group_by(.data[[x_col]]) %>%
    dplyr::mutate(
      idx     = dplyr::row_number(),
      cum     = cumsum(.data[[y_col]]),
      base    = dplyr::lag(cum, default = 0) + (idx - 1) * gap_pct,
      height  = .data[[y_col]]
    ) %>%
    dplyr::ungroup()
  p <- plotly::plot_ly()
  for (s in seg_order) {
    d <- dplyr::filter(df, .data[[seg_col]] == s)
    if (nrow(d) == 0) next
    col <- palette[[s]] %||% "#94a3b8"
    p <- p %>% plotly::add_bars(
      x = d[[x_col]], y = d$height, base = d$base,
      name = s,
      marker = list(color = col, cornerradius = cornerradius,
                    line = list(color = "rgba(255,255,255,.92)", width = 2)),
      hovertemplate = paste0("<b>%{x}</b><br>", s,
                             ": %{y:.1f}", hover_unit, "<extra></extra>")
    )
  }
  p
}

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || is.na(a[1])) b else a

# ── Cluster icon by label keyword (fixes "Petualang Alam" issue) ──────────────
icon_for_cluster <- function(label) {
  if (is.na(label) || is.null(label) || nchar(label) == 0) return("\U0001F464")
  l <- tolower(label)
  if (grepl("pantai|kuliner|beach|cuisine", l)) return("\U0001F3D6\UFE0F")
  if (grepl("alam|petualang|nature|adventure", l)) return("\U0001F9D7")
  if (grepl("budaya|culture|heritage|museum", l)) return("\U0001F3DB\UFE0F")
  if (grepl("agro|sawah|pedesaan|rural", l))      return("\U0001F33E")
  if (grepl("diving|snorkel|laut|sea", l))        return("\U0001F93F")
  if (grepl("hotel|resort|akomodasi", l))         return("\U0001F3E8")
  "\U0001F464"
}

color_for_cluster <- function(label, fallback = "#0EA5E9") {
  if (is.na(label) || is.null(label)) return(fallback)
  l <- tolower(label)
  if (grepl("pantai|kuliner|beach", l))   return("#0EA5E9")
  if (grepl("alam|petualang|nature", l))  return("#F97316")
  if (grepl("budaya|culture", l))         return("#8B5CF6")
  if (grepl("agro|sawah|pedesaan", l))    return("#10B981")
  fallback
}

# ── LDA topic labels — derive a readable label from top words ─────────────────
TOPIC_LABEL_MAP <- list(
  list(re = "komodo|ranger|labuan|bajo|nasional", id = "Komodo & Taman Nasional", en = "Komodo & National Park"),
  list(re = "sawah|tegalalang|jal|donasi|masuk",  id = "Sawah & Spot Foto",       en = "Rice Fields & Photo Spots"),
  list(re = "batak|toba|silalahi|museum|adat",    id = "Budaya Batak & Heritage", en = "Batak Culture & Heritage"),
  list(re = "pantai|kuta|pasir|merese|seger",     id = "Pantai & Pasir Putih",    en = "Beaches & White Sand"),
  list(re = "nyelam|diving|bunaken|snorkel|coral",id = "Diving & Bunaken",        en = "Diving & Bunaken"),
  list(re = "hotel|resort|villa|akomodasi|stay",  id = "Akomodasi & Resort",      en = "Accommodation & Resorts"),
  list(re = "makan|enak|restoran|kuliner|food",   id = "Kuliner & Restoran",      en = "Cuisine & Restaurants"),
  list(re = "ramah|layan|service|orang|staff",    id = "Pelayanan & Keramahan",   en = "Service & Hospitality"),
  list(re = "itinerary|trip|day|tour|paket",      id = "Itinerary & Tour",        en = "Itinerary & Tours")
)

lda_topic_label <- function(top_words, lang = "id", fallback = NULL) {
  if (is.na(top_words) || is.null(top_words) || nchar(top_words) == 0)
    return(if (is.null(fallback)) "Topik" else fallback)
  tw <- tolower(top_words)
  for (m in TOPIC_LABEL_MAP) {
    if (grepl(m$re, tw)) return(if (lang == "en") m$en else m$id)
  }
  # fallback: first 2 distinct keywords title-cased
  parts <- strsplit(tw, ",")[[1]]
  parts <- trimws(parts)
  parts <- parts[nchar(parts) > 2][1:2]
  if (length(parts) == 0) return(if (is.null(fallback)) "Topik" else fallback)
  paste(toupper(substring(parts, 1, 1)), substring(parts, 2), sep = "", collapse = " & ")
}

build_topic_labels <- function(lda_keywords_df, lang = "id") {
  if (is.null(lda_keywords_df) || nrow(lda_keywords_df) == 0) {
    setNames(paste("Topik", 1:8), as.character(1:8))
  } else {
    setNames(
      vapply(seq_len(nrow(lda_keywords_df)), function(i) {
        lda_topic_label(lda_keywords_df$top_words[i], lang,
                        fallback = paste("Topik", lda_keywords_df$topic[i]))
      }, character(1)),
      as.character(lda_keywords_df$topic)
    )
  }
}

# ── KPI card component ────────────────────────────────────────────────────────
kpi_card <- function(label, value, sub1, sub2, color = "teal", icon_chr = "*") {
  shiny::tags$div(class = paste("kpi-card", paste0("c-", color)),
    shiny::tags$div(class = paste("kpi-icon", paste0("c-", color)), icon_chr),
    shiny::tags$div(class = "kpi-lbl", label),
    shiny::tags$div(class = "kpi-val", value),
    shiny::tags$div(class = "kpi-sub1", sub1),
    shiny::tags$div(class = "kpi-sub2", sub2)
  )
}

# ── AI insight box: shows static fallback OR dynamic Gemini response ──────────
ai_insight_box <- function(heading, static_bullets, dynamic_text = NULL,
                           btn_id = NULL, btn_label = "Generate AI Insight",
                           static_note = NULL) {
  shiny::tags$div(class = "ai-insight-card",
    shiny::tags$div(class = "ai-insight-head",
      shiny::tags$div(class = "ai-insight-title",
        shiny::tags$span(class = "ai-spark", "✨"),
        shiny::tags$span(heading)
      ),
      if (!is.null(btn_id))
        shiny::actionButton(btn_id, btn_label,
          icon = ico("wand-magic-sparkles"),
          class = "ai-btn ai-btn-sm")
    ),
    if (!is.null(dynamic_text) && nzchar(dynamic_text)) {
      shiny::tags$div(class = "ai-insight-body",
        shiny::HTML(gsub("\n", "<br>", dynamic_text))
      )
    } else {
      shiny::tags$div(class = "ai-insight-body",
        shiny::tags$ul(class = "ai-bullets",
          lapply(static_bullets, function(b) shiny::tags$li(b))
        ),
        if (!is.null(static_note))
          shiny::tags$div(class = "ai-static-note", static_note)
      )
    }
  )
}

# ── Gemini API call ───────────────────────────────────────────────────────────
call_gemini <- function(prompt, api_key) {
  if (is.null(api_key) || nchar(trimws(api_key)) == 0) return(NULL)
  key <- trimws(api_key)
  models <- c("gemini-2.5-flash", "gemini-2.0-flash", "gemini-2.0-flash-001")
  for (mdl in models) {
    result <- tryCatch({
      url  <- paste0("https://generativelanguage.googleapis.com/v1beta/models/",
                     mdl, ":generateContent?key=", key)
      body <- jsonlite::toJSON(
        list(contents = list(list(parts = list(list(text = prompt))))),
        auto_unbox = TRUE)
      resp <- httr::POST(url, body = body, httr::content_type_json(),
                         httr::timeout(30))
      sc <- httr::status_code(resp)
      if (sc == 200) {
        r <- jsonlite::parse_json(httr::content(resp, "text", encoding = "UTF-8"))
        txt <- tryCatch(r$candidates[[1]]$content$parts[[1]]$text,
                        error = function(e) NULL)
        list(ok = !is.null(txt), text = txt)
      } else if (sc == 404) {
        list(ok = FALSE, text = NULL)
      } else {
        list(ok = FALSE, text = NULL,
             err = paste("HTTP", sc, "-",
                         httr::content(resp, "text", encoding = "UTF-8")))
      }
    }, error = function(e) list(ok = FALSE, text = NULL, err = conditionMessage(e)))
    if (isTRUE(result$ok)) return(result$text)
    if (!is.null(result$err)) return(NULL)
  }
  NULL
}

call_gemini_debug <- function(prompt, api_key) {
  if (is.null(api_key) || nchar(trimws(api_key)) == 0)
    return(list(ok = FALSE, msg = "API key kosong."))
  key <- trimws(api_key)
  for (mdl in c("gemini-2.5-flash", "gemini-2.0-flash", "gemini-2.0-flash-001")) {
    url <- paste0("https://generativelanguage.googleapis.com/v1beta/models/",
                  mdl, ":generateContent?key=", key)
    body <- jsonlite::toJSON(
      list(contents = list(list(parts = list(list(text = prompt))))),
      auto_unbox = TRUE)
    resp <- tryCatch(
      httr::POST(url, body = body, httr::content_type_json(), httr::timeout(30)),
      error = function(e) return(list(ok = FALSE, msg = conditionMessage(e)))
    )
    if (is.list(resp) && !is.null(resp$ok)) return(resp)
    sc <- httr::status_code(resp)
    if (sc == 200) {
      r <- jsonlite::parse_json(httr::content(resp, "text", encoding = "UTF-8"))
      txt <- tryCatch(r$candidates[[1]]$content$parts[[1]]$text,
                      error = function(e) "OK")
      return(list(ok = TRUE, msg = paste("OK via", mdl), text = txt))
    }
    if (sc != 404) {
      err <- httr::content(resp, "text", encoding = "UTF-8")
      return(list(ok = FALSE,
                  msg = paste("HTTP", sc, "via", mdl, ":", substr(err, 1, 200))))
    }
  }
  list(ok = FALSE, msg = "Semua model tidak tersedia (404).")
}
