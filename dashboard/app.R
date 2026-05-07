# =============================================================================
# Smart Tourism Dashboard Indonesia v6.0
# Hybrid ML: SVM(2x) + K-Means + LDA + SARIMA | Multi-source Data
# 6 Destinasi Prioritas | R Shiny | Bilingual ID/EN | Dual Mode
# Modular: R/ subfolder hosts constants, i18n, helpers, css, ui, server modules
# =============================================================================

suppressPackageStartupMessages({
  library(shiny); library(shinydashboard); library(fontawesome)
  library(plotly); library(DT); library(leaflet)
  library(dplyr); library(tidyr); library(readr); library(scales)
  library(RColorBrewer); library(httr); library(jsonlite); library(lubridate)
  library(tibble)
})

# ── Locate processed data ────────────────────────────────────────────────────
APP_DIR  <- normalizePath(getwd(), mustWork = FALSE)
PROC_DIR <- if (dir.exists(file.path(APP_DIR,"data","processed")))
  file.path(APP_DIR,"data","processed") else
  file.path(APP_DIR,"..","data","processed")

safe_csv <- function(p, ...) {
  if (!file.exists(p)) return(tibble())
  tryCatch(read_csv(p, show_col_types = FALSE, ...),
           error = function(e) tibble())
}

# ── Load all processed data ──────────────────────────────────────────────────
labeled       <- safe_csv(file.path(PROC_DIR, "labeled_reviews.csv"))
sentiment_by  <- safe_csv(file.path(PROC_DIR, "sentiment_by_dest.csv"))
model_eval    <- safe_csv(file.path(PROC_DIR, "model_evaluation.csv"))
lda_terms     <- safe_csv(file.path(PROC_DIR, "lda_top_terms.csv"))
lda_by_dest   <- safe_csv(file.path(PROC_DIR, "lda_topic_by_dest.csv"))
lda_keywords  <- safe_csv(file.path(PROC_DIR, "lda_topic_keywords.csv"))
sarima_fc     <- safe_csv(file.path(PROC_DIR, "sarima_forecast.csv"))
trends_hist   <- safe_csv(file.path(PROC_DIR, "trends_historical.csv"))
dash_summary  <- safe_csv(file.path(PROC_DIR, "dashboard_summary.csv"))
clusters      <- safe_csv(file.path(PROC_DIR, "tourist_clusters.csv"))
cluster_prof  <- safe_csv(file.path(PROC_DIR, "cluster_profiles.csv"))
cluster_dest  <- safe_csv(file.path(PROC_DIR, "cluster_by_dest.csv"))
dest_scores   <- safe_csv(file.path(PROC_DIR, "destination_scores.csv"))
wisman_m      <- safe_csv(file.path(PROC_DIR, "wisman_monthly.csv"))
wisman_dest   <- safe_csv(file.path(PROC_DIR, "wisman_by_dest.csv"))
app_sat       <- safe_csv(file.path(PROC_DIR, "app_satisfaction.csv"))
play_labeled  <- safe_csv(file.path(PROC_DIR, "googleplay_labeled.csv"))

if ("svm_sentiment" %in% names(labeled))
  labeled <- dplyr::rename(labeled, sentiment_label = svm_sentiment)

# ── Source modules into THIS environment ─────────────────────────────────────
# local = TRUE keeps everything in app.R's scope so functions defined in the
# modules can resolve `labeled`, `dest_scores`, etc. via lexical lookup.
.mod_dir <- file.path(APP_DIR, "R")
if (!dir.exists(.mod_dir)) .mod_dir <- file.path("R")
for (.f in c("constants.R", "dest_info.R", "i18n.R",
             "helpers.R", "css.R", "ui.R",
             "server_core.R", "server_tabs.R")) {
  .src <- file.path(.mod_dir, .f)
  if (!file.exists(.src)) stop("Missing module: ", .src)
  source(.src, local = TRUE)
}
rm(.mod_dir, .f, .src)

# ── UI / Server ──────────────────────────────────────────────────────────────
ui <- build_ui()

server <- function(input, output, session) {
  ctx <- server_core(input, output, session)
  server_tabs(input, output, session, ctx)
}

shinyApp(ui, server)
