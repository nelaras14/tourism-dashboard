# Quick patch to fix K-Means cluster labels and destination composite scores
suppressPackageStartupMessages({
  library(readr); library(dplyr); library(tidyr); library(scales)
})

PROC_DIR <- "data/processed"

# ---- Fix cluster labels ----
profiles <- read_csv(file.path(PROC_DIR, "cluster_profiles.csv"), show_col_types=FALSE)
cat("Before fix:\n"); print(profiles[,1:3])

# Manually assign unique labels based on top_words inspection
fix_label <- function(row) {
  w <- tolower(row$top_words)
  if (grepl("komodo|pulau|nasional|ranger|bajo|bunaken|selam", w))
    "Petualang Alam"
  else if (grepl("sawah|asering|donasi|foto|tegallalang|pura|subak", w))
    "Agrowisata & Pedesaan"
  else if (grepl("batak|museum|budaya|silalahi|toba|adat|danau", w))
    "Wisatawan Budaya"
  else
    "Wisatawan Pantai & Kuliner"
}

profiles$cluster_label <- sapply(seq_len(nrow(profiles)), function(i) {
  fix_label(as.list(profiles[i,]))
})

# Ensure uniqueness (greedy)
used_labels <- character(0)
profiles$cluster_label <- sapply(seq_len(nrow(profiles)), function(i) {
  lbl <- profiles$cluster_label[i]
  if (lbl %in% used_labels) {
    fallbacks <- c("Wisatawan Pantai & Kuliner","Agrowisata & Pedesaan",
                   "Petualang Alam","Wisatawan Budaya")
    lbl <- fallbacks[!fallbacks %in% used_labels][1]
  }
  used_labels <<- c(used_labels, lbl)
  lbl
})

cat("\nAfter fix:\n"); print(profiles[,c("cluster","cluster_label","pct_reviews")])
write_csv(profiles, file.path(PROC_DIR, "cluster_profiles.csv"))

# Update cluster assignments with new labels
clusters <- read_csv(file.path(PROC_DIR, "tourist_clusters.csv"), show_col_types=FALSE)
label_map <- setNames(profiles$cluster_label, profiles$cluster)
clusters <- clusters %>%
  mutate(cluster_label = label_map[as.character(cluster)])
write_csv(clusters, file.path(PROC_DIR, "tourist_clusters.csv"))

# Update cluster_by_dest
by_dest <- read_csv(file.path(PROC_DIR, "cluster_by_dest.csv"), show_col_types=FALSE)
by_dest <- clusters %>%
  filter(!is.na(destination_name)) %>%
  group_by(destination_name, cluster_label) %>%
  summarise(count=n(), .groups="drop") %>%
  group_by(destination_name) %>%
  mutate(pct=round(count/sum(count)*100,1)) %>%
  ungroup()
write_csv(by_dest, file.path(PROC_DIR, "cluster_by_dest.csv"))

cat("\nCluster distribution per destination:\n")
print(by_dest)

# ---- Fix destination scores (vol_score uses total_reviews, all ~200, boring) ----
# Replace vol_score with avg_search_vol normalized
dest_s <- read_csv(file.path(PROC_DIR, "destination_scores.csv"), show_col_types=FALSE)
dash_s <- read_csv(file.path(PROC_DIR, "dashboard_summary.csv"), show_col_types=FALSE)

if ("avg_search_vol" %in% names(dash_s)) {
  dest_s <- dest_s %>%
    left_join(dash_s %>% select(destination_name, avg_search_vol), by="destination_name") %>%
    mutate(
      vol_score = rescale(replace_na(avg_search_vol, 0), to=c(0,100)),
      composite_score = round(
        sent_score  * 0.35 + rat_score * 0.25 +
        trend_score * 0.25 + vol_score * 0.15, 1
      )
    ) %>%
    arrange(desc(composite_score))
}

cat("\nRevised destination ranking:\n")
print(dest_s %>% select(destination_name, sent_score, rat_score, trend_score, vol_score, composite_score))
write_csv(dest_s, file.path(PROC_DIR, "destination_scores.csv"))

cat("\n[OK] Patch selesai.\n")
