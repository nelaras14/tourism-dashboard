# =============================================================================
# Smart Tourism Dashboard Indonesia v5.0
# Pipeline ML: SVM (x2) + K-Means + LDA + SARIMA
# Multi-source: GMaps + Google Play + Google Trends + BPS + Kemenpar
# =============================================================================

suppressPackageStartupMessages({
  library(readr);    library(dplyr);      library(tidyr)
  library(stringr);  library(tidytext);   library(stopwords)
  library(tokenizers); library(e1071);    library(caret)
  library(topicmodels); library(ggplot2); library(forecast)
  library(reshape2);  library(lubridate); library(Matrix)
  library(scales)
})

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE_DIR <- tryCatch({
  normalizePath(file.path(dirname(commandArgs(trailingOnly=FALSE)[
    grep("--file=", commandArgs(trailingOnly=FALSE))][1] |>
    sub("--file=", "", x=_)), ".."), mustWork=FALSE)
}, error = function(e) normalizePath(".."))
if (!dir.exists(BASE_DIR) || BASE_DIR == "..") BASE_DIR <- normalizePath("..")

RAW_DIR   <- file.path(BASE_DIR, "data", "raw")
PROC_DIR  <- file.path(BASE_DIR, "data", "processed")
MODEL_DIR <- file.path(PROC_DIR, "models")

dir.create(PROC_DIR,  showWarnings = FALSE, recursive = TRUE)
dir.create(MODEL_DIR, showWarnings = FALSE, recursive = TRUE)

cat("=============================================================\n")
cat(" Smart Tourism Dashboard v5.0 - ML Pipeline\n")
cat(" SVM(2x) + K-Means + LDA + SARIMA | Multi-source\n")
cat("=============================================================\n\n")

DESTINATIONS <- c("Mandalika Lombok", "Canggu Bali", "Ubud Bali",
                   "Labuan Bajo", "Danau Toba", "Likupang")

TREND_MAP <- c(
  "Labuan Bajo" = "Labuan Bajo",
  "Likupang"    = "Likupang",
  "Mandalika"   = "Mandalika Lombok",
  "Danau Toba"  = "Danau Toba",
  "Canggu"      = "Canggu Bali",
  "Ubud"        = "Ubud Bali"
)

# =============================================================================
# 1. LOAD DATA
# =============================================================================
cat(">>> [1/8] Loading all data sources ...\n")

gmaps_path    <- file.path(RAW_DIR, "gmaps_reviews.csv")
play_path     <- file.path(RAW_DIR, "googleplay_reviews.csv")
forum_path    <- file.path(RAW_DIR, "tripadvisor_forum_raw.csv")
trends_path   <- file.path(RAW_DIR, "google_trends_destinations.csv")
kemenpar_path <- file.path(RAW_DIR, "kemenpar_wisman_combined.csv")

if (!file.exists(gmaps_path))
  stop("gmaps_reviews.csv tidak ditemukan. Jalankan scraping_gmaps.py dulu.")

gmaps <- read_csv(gmaps_path, show_col_types = FALSE) %>%
  mutate(doc_id = row_number())
cat(sprintf("    [OK] GMaps reviews      : %d baris\n", nrow(gmaps)))

play_raw <- if (file.exists(play_path)) {
  df <- read_csv(play_path, show_col_types = FALSE)
  cat(sprintf("    [OK] Google Play        : %d baris\n", nrow(df)))
  df
} else { cat("    [--] Google Play        : skip\n"); NULL }

forum <- if (file.exists(forum_path)) {
  df <- read_csv(forum_path, show_col_types = FALSE)
  cat(sprintf("    [OK] TripAdvisor forum  : %d baris\n", nrow(df)))
  df
} else { cat("    [--] TripAdvisor forum  : skip\n"); NULL }

trends <- if (file.exists(trends_path)) {
  df <- read_csv(trends_path, show_col_types = FALSE) %>%
    mutate(date = as.Date(date)) %>% arrange(date)
  cat(sprintf("    [OK] Google Trends      : %d minggu\n", nrow(df)))
  df
} else { cat("    [--] Google Trends      : skip\n"); NULL }

kemenpar_raw <- if (file.exists(kemenpar_path)) {
  df <- read_csv(kemenpar_path, show_col_types = FALSE)
  cat(sprintf("    [OK] Kemenpar Wisman    : %d baris\n", nrow(df)))
  df
} else { cat("    [--] Kemenpar Wisman    : skip\n"); NULL }

# =============================================================================
# 2. TEXT PREPROCESSING
# =============================================================================
cat("\n>>> [2/8] Text preprocessing ...\n")

sw_id <- unique(c(
  tryCatch(stopwords("id", source = "stopwords-iso"), error = function(e) character(0)),
  c("yang","dan","di","ke","dari","untuk","dengan","ini","itu","ada","juga",
    "sudah","bisa","kami","anda","saya","kita","ya","yg","ga","gak","tidak",
    "tp","tapi","banget","sangat","sekali","lagi","kalau","karena","jadi",
    "lebih","sih","deh","dong","nih","wah","lho","kak","ku","mu","nya","pun",
    "aja","saja","bgt","dgn","utk","krn","dr","sy","lg","sdh","blm","mau",
    "makan","pergi","tempat","wisata","destinasi","indonesia","bali","lombok")
))
sw_en  <- tryCatch(stopwords("en", source = "stopwords-iso"), error = function(e) character(0))
all_sw <- unique(c(sw_id, sw_en))

clean_text <- function(x) {
  x %>% as.character() %>% str_to_lower() %>%
    str_replace_all("https?://\\S+|www\\.\\S+", " ") %>%
    str_replace_all("[^a-z\\s]", " ") %>%
    str_replace_all("\\s+", " ") %>% str_trim()
}

stem_id <- function(words) {
  words %>%
    str_replace("^(me|mem|men|meng|meny|ber|ter|ke|se|di|pe|per|pem|pen|peng)+", "") %>%
    str_replace("(kan|an|nya|ku|mu|lah|kah)$", "")
}

pos_kw <- c("bagus","enak","keren","indah","cantik","ramah","nyaman",
            "bersih","seru","memuaskan","mantap","luar biasa","terbaik",
            "wow","top","oke","puas","senang","menyenangkan","asik","asyik",
            "spektakuler","amazing","great","good","excellent","beautiful",
            "nice","best","love","perfect","fantastic","wonderful","recommend",
            "clean","friendly","helpful","awesome","superb","enjoy","enjoyed",
            "worth","impressed","outstanding","comfort","stunning","breathtaking",
            "worth it","highly recommend","must visit","wajib","must see")
neg_kw <- c("kecewa","mengecewakan","buruk","jelek","kotor","bau","jorok",
            "mahal","tidak puas","tidak layak","parah","sampah","bohong",
            "penipuan","tidak bersih","tidak ramah","lambat","rusak","bocor",
            "berisik","berantakan","disappointing","dirty","bad","terrible",
            "awful","horrible","disgusting","worst","poor","rude","overpriced",
            "expensive","rip","scam","waste","crowded","smell","broken",
            "unhelpful","unfriendly","slow","waited","long queue",
            "antri","mengantri","macet","penuh sesak","panas sekali",
            "terlalu ramai","tidak terawat","sampah berserakan","fasilitas buruk",
            "harga tidak sesuai","tidak worth","parkir susah","tiket mahal",
            "tidak direkomendasikan","buang uang","over rated","overrated",
            "not worth","waste of money","skip this","tourist trap","rip off",
            "poorly maintained","no toilet","toilet kotor","tidak ada fasilitas",
            "minim fasilitas","tidak terawat","refund","gagal","error","lambat respon",
            "tidak diproses","susah","ribet","tidak bisa","tidak berhasil")

lexicon_sent <- function(text) {
  tx <- tolower(as.character(text))
  np <- sum(sapply(pos_kw, function(w) grepl(w, tx, fixed = TRUE)))
  nn <- sum(sapply(neg_kw, function(w) grepl(w, tx, fixed = TRUE)))
  if (nn > 0 & nn >= np) "negative"
  else if (np > 0) "positive"
  else "neutral"
}

count_neg_kw <- function(text) {
  tx <- tolower(as.character(text))
  sum(sapply(neg_kw, function(w) grepl(w, tx, fixed = TRUE)))
}

# Preprocess GMaps
gmaps <- gmaps %>%
  mutate(
    clean_text    = clean_text(review_text),
    lexicon_label = sapply(review_text, lexicon_sent),
    neg_count     = sapply(review_text, count_neg_kw),
    sentiment     = case_when(
      rating == 0                  ~ lexicon_label,
      rating <= 2                  ~ "negative",
      rating == 3 & neg_count >= 1 ~ "negative",
      rating == 3                  ~ "positive",
      rating == 4 & neg_count >= 3 ~ "negative",
      rating == 4                  ~ "positive",
      rating == 5                  ~ "positive",
      TRUE                         ~ "positive"
    )
  )

cat("    Distribusi label GMaps:\n"); print(table(gmaps$sentiment))

# Tokenize GMaps
tokens_gmaps <- gmaps %>%
  select(doc_id, destination_name, sentiment, clean_text) %>%
  unnest_tokens(word, clean_text) %>%
  filter(!word %in% all_sw, nchar(word) > 2) %>%
  mutate(word = stem_id(word)) %>%
  filter(nchar(word) > 2)

# All texts for LDA (GMaps + Forum)
all_texts <- gmaps %>% select(doc_id, destination_name, clean_text) %>%
  mutate(source = "gmaps")

if (!is.null(forum)) {
  forum_clean <- forum %>%
    mutate(
      doc_id           = nrow(gmaps) + row_number(),
      clean_text       = clean_text(topic_title),
      destination_name = if_else(
        destination_mentioned %in% c("Bali","Canggu","Ubud"),
        paste(destination_mentioned, "Bali"), destination_mentioned),
      source = "forum"
    ) %>% select(doc_id, destination_name, clean_text, source)
  all_texts <- bind_rows(all_texts, forum_clean)
}

tokens_all <- all_texts %>%
  unnest_tokens(word, clean_text) %>%
  filter(!word %in% all_sw, nchar(word) > 2) %>%
  mutate(word = stem_id(word)) %>%
  filter(nchar(word) > 2)

cat(sprintf("    Total token semua sumber: %d\n", nrow(tokens_all)))

# =============================================================================
# 3. SVM #1 — DESTINATION SENTIMENT (GMAPS)
# =============================================================================
cat("\n>>> [3/8] SVM #1: Destination Sentiment Analysis (GMaps) ...\n")

vocab_svm <- tokens_gmaps %>%
  distinct(doc_id, word) %>%
  count(word, name = "doc_freq") %>%
  filter(doc_freq >= 3) %>% pull(word)

cat(sprintf("    Vocabulary SVM : %d kata\n", length(vocab_svm)))

tfidf_svm <- tokens_gmaps %>%
  filter(word %in% vocab_svm) %>%
  count(doc_id, word) %>%
  bind_tf_idf(word, doc_id, n) %>%
  select(doc_id, word, tf_idf) %>%
  pivot_wider(names_from = word, values_from = tf_idf, values_fill = 0)

ml_data <- gmaps %>%
  filter(sentiment %in% c("positive","negative")) %>%
  select(doc_id, destination_name, sentiment, rating, review_text) %>%
  inner_join(tfidf_svm, by = "doc_id") %>%
  mutate(sentiment = factor(sentiment, levels = c("positive","negative")))

feature_cols <- setdiff(names(ml_data),
  c("doc_id","destination_name","sentiment","rating","review_text"))

n_pos <- sum(ml_data$sentiment == "positive")
n_neg <- sum(ml_data$sentiment == "negative")
cat(sprintf("    Data SVM: %d total (pos=%d, neg=%d, rasio=%.1f:1)\n",
            nrow(ml_data), n_pos, n_neg, n_pos/max(n_neg,1)))

set.seed(42)
train_idx <- createDataPartition(ml_data$sentiment, p = 0.8, list = FALSE)
train_df  <- ml_data[train_idx, ]
test_df   <- ml_data[-train_idx, ]
X_train <- as.matrix(train_df[, feature_cols])
X_test  <- as.matrix(test_df[, feature_cols])
y_train <- train_df$sentiment
y_test  <- test_df$sentiment

w_neg <- min(8, max(1, round(n_pos / max(n_neg, 1))))
cat(sprintf("    Class weights: negative=%d, positive=1\n", w_neg))

svm_model <- svm(X_train, y_train, kernel = "radial", cost = 1,
                 gamma = 1 / ncol(X_train),
                 class.weights = c(negative = w_neg, positive = 1),
                 probability = TRUE)

svm_pred <- predict(svm_model, X_test)
cm_svm   <- confusionMatrix(svm_pred, y_test, positive = "positive")
acc <- round(cm_svm$overall["Accuracy"] * 100, 2)
kap <- round(cm_svm$overall["Kappa"], 4)
f1  <- round(cm_svm$byClass["F1"] * 100, 2)
cat(sprintf("    Accuracy=%.2f%%  Kappa=%.4f  F1=%.2f%%\n", acc, kap, f1))

# Predict for ALL reviews
missing_tfidf <- gmaps %>% select(doc_id) %>%
  left_join(
    tokens_gmaps %>% filter(word %in% vocab_svm) %>%
      count(doc_id, word) %>% bind_tf_idf(word, doc_id, n) %>%
      select(doc_id, word, tf_idf) %>%
      pivot_wider(names_from = word, values_from = tf_idf, values_fill = 0),
    by = "doc_id"
  )
for (mc in setdiff(feature_cols, names(missing_tfidf))) missing_tfidf[[mc]] <- 0
X_all <- as.matrix(missing_tfidf[, feature_cols])
X_all[is.na(X_all)] <- 0

prob_all <- attr(predict(svm_model, X_all, probability = TRUE), "probabilities")

labeled_reviews <- gmaps %>%
  mutate(
    prob_positive = round(prob_all[, "positive"], 4),
    prob_negative = round(prob_all[, "negative"], 4),
    svm_sentiment = case_when(
      prob_positive >= 0.97 ~ "positive",
      prob_positive <= 0.70 ~ "negative",
      TRUE                  ~ "neutral"
    ),
    rating_label  = sentiment
  ) %>%
  select(doc_id, destination_name, rating, review_text, review_date,
         review_language, rating_label, svm_sentiment,
         prob_positive, prob_negative)

cat("    Distribusi SVM 3-class:\n")
print(table(labeled_reviews$svm_sentiment))

write_csv(labeled_reviews, file.path(PROC_DIR, "labeled_reviews.csv"))

sentiment_by_dest <- labeled_reviews %>%
  group_by(destination_name) %>%
  summarise(
    total_reviews     = n(),
    avg_rating        = round(mean(ifelse(rating > 0, rating, NA), na.rm = TRUE), 3),
    positive_count    = sum(svm_sentiment == "positive"),
    neutral_count     = sum(svm_sentiment == "neutral"),
    negative_count    = sum(svm_sentiment == "negative"),
    positive_pct      = round(mean(svm_sentiment == "positive") * 100, 1),
    neutral_pct       = round(mean(svm_sentiment == "neutral")  * 100, 1),
    negative_pct      = round(mean(svm_sentiment == "negative") * 100, 1),
    avg_prob_positive = round(mean(prob_positive), 3),
    .groups = "drop"
  )

write_csv(sentiment_by_dest, file.path(PROC_DIR, "sentiment_by_dest.csv"))

eval_df <- tibble(
  model      = "SVM Destination Sentiment (GMaps)",
  task       = "Sentiment Analysis",
  data_source= "Google Maps Reviews",
  n_train    = nrow(train_df),
  n_test     = nrow(test_df),
  accuracy   = round(cm_svm$overall["Accuracy"], 4),
  precision  = round(cm_svm$byClass["Precision"], 4),
  recall     = round(cm_svm$byClass["Recall"], 4),
  f1         = round(cm_svm$byClass["F1"], 4),
  kappa      = round(cm_svm$overall["Kappa"], 4)
)

saveRDS(list(model = svm_model, vocab = vocab_svm, cm = cm_svm, eval = eval_df),
        file.path(MODEL_DIR, "svm_model.rds"))
cat("    Saved -> labeled_reviews.csv, sentiment_by_dest.csv\n")

# =============================================================================
# 4. SVM #2 — TRAVEL APP SATISFACTION (GOOGLE PLAY)
# =============================================================================
cat("\n>>> [4/8] SVM #2: Travel App Satisfaction (Google Play) ...\n")

play_eval_df <- NULL
play_labeled <- NULL

if (!is.null(play_raw) && nrow(play_raw) > 50) {
  play <- play_raw %>%
    filter(!is.na(review_text), !is.na(score)) %>%
    filter(score != 3) %>%  # hilangkan rating netral
    mutate(
      doc_id_play   = row_number(),
      clean_text    = clean_text(review_text),
      play_label    = factor(
        ifelse(score >= 4, "satisfied", "dissatisfied"),
        levels = c("satisfied","dissatisfied")
      )
    )

  cat(sprintf("    Google Play data: %d reviews (sat=%d, dis=%d)\n",
              nrow(play),
              sum(play$play_label == "satisfied"),
              sum(play$play_label == "dissatisfied")))

  tokens_play <- play %>%
    select(doc_id_play, play_label, clean_text) %>%
    unnest_tokens(word, clean_text) %>%
    filter(!word %in% all_sw, nchar(word) > 2) %>%
    mutate(word = stem_id(word)) %>%
    filter(nchar(word) > 2)

  vocab_play <- tokens_play %>%
    distinct(doc_id_play, word) %>%
    count(word, name = "doc_freq") %>%
    filter(doc_freq >= 2) %>% pull(word)

  tfidf_play <- tokens_play %>%
    filter(word %in% vocab_play) %>%
    count(doc_id_play, word) %>%
    bind_tf_idf(word, doc_id_play, n) %>%
    select(doc_id_play, word, tf_idf) %>%
    pivot_wider(names_from = word, values_from = tf_idf, values_fill = 0)

  ml_play <- play %>%
    select(doc_id_play, app_name, play_label, score, review_text) %>%
    inner_join(tfidf_play, by = "doc_id_play")

  feat_play <- setdiff(names(ml_play),
    c("doc_id_play","app_name","play_label","score","review_text"))

  set.seed(42)
  tr_idx_p  <- createDataPartition(ml_play$play_label, p = 0.8, list = FALSE)
  tr_play   <- ml_play[tr_idx_p, ]
  te_play   <- ml_play[-tr_idx_p, ]

  n_sat  <- sum(tr_play$play_label == "satisfied")
  n_dis  <- sum(tr_play$play_label == "dissatisfied")
  w_dis  <- min(5, max(1, round(n_sat / max(n_dis, 1))))

  svm_play <- svm(as.matrix(tr_play[, feat_play]),
                  tr_play$play_label,
                  kernel = "radial", cost = 1,
                  gamma  = 1 / length(feat_play),
                  class.weights = c(dissatisfied = w_dis, satisfied = 1),
                  probability = TRUE)

  pred_play <- predict(svm_play, as.matrix(te_play[, feat_play]))
  cm_play   <- confusionMatrix(pred_play, te_play$play_label, positive = "satisfied")
  acc_p <- round(cm_play$overall["Accuracy"] * 100, 2)
  kap_p <- round(cm_play$overall["Kappa"], 4)
  cat(sprintf("    Play SVM: Accuracy=%.2f%%  Kappa=%.4f\n", acc_p, kap_p))

  # Predict all play reviews
  prob_play_all <- attr(predict(svm_play,
    as.matrix(tfidf_play[, intersect(feat_play, names(tfidf_play))]),
    probability = TRUE), "probabilities")

  play_labeled <- play %>%
    select(doc_id_play, app_name, score, review_text, date) %>%
    mutate(
      prob_satisfied  = round(prob_play_all[, "satisfied"], 4),
      play_sentiment  = ifelse(prob_satisfied >= 0.6, "satisfied", "dissatisfied")
    )

  write_csv(play_labeled, file.path(PROC_DIR, "googleplay_labeled.csv"))

  app_satisfaction <- play_labeled %>%
    group_by(app_name) %>%
    summarise(
      total_reviews   = n(),
      avg_score       = round(mean(score, na.rm = TRUE), 2),
      satisfied_count = sum(play_sentiment == "satisfied"),
      dissatisfied_count = sum(play_sentiment == "dissatisfied"),
      satisfied_pct   = round(mean(play_sentiment == "satisfied") * 100, 1),
      .groups = "drop"
    ) %>%
    arrange(desc(satisfied_pct))

  write_csv(app_satisfaction, file.path(PROC_DIR, "app_satisfaction.csv"))
  cat("    Saved -> googleplay_labeled.csv, app_satisfaction.csv\n")
  print(app_satisfaction)

  play_eval_df <- tibble(
    model      = "SVM Travel App Satisfaction (Google Play)",
    task       = "App Satisfaction",
    data_source= "Google Play Reviews",
    n_train    = nrow(tr_play),
    n_test     = nrow(te_play),
    accuracy   = round(cm_play$overall["Accuracy"], 4),
    precision  = round(cm_play$byClass["Precision"], 4),
    recall     = round(cm_play$byClass["Recall"], 4),
    f1         = round(cm_play$byClass["F1"], 4),
    kappa      = round(cm_play$overall["Kappa"], 4)
  )

  saveRDS(list(model = svm_play, vocab = vocab_play, cm = cm_play),
          file.path(MODEL_DIR, "svm_play_model.rds"))
} else {
  cat("    Google Play data tidak cukup, skip SVM #2.\n")
}

# Gabung evaluasi kedua SVM
all_eval <- bind_rows(eval_df, play_eval_df)
write_csv(all_eval, file.path(PROC_DIR, "model_evaluation.csv"))
cat("    Saved -> model_evaluation.csv\n")

# =============================================================================
# 5. K-MEANS — TOURIST PROFILING
# =============================================================================
cat("\n>>> [5/8] K-Means: Tourist Profiling ...\n")

# TF-IDF for ALL GMaps reviews (all sentiments)
vocab_km <- tokens_gmaps %>%
  distinct(doc_id, word) %>%
  count(word, name = "doc_freq") %>%
  filter(doc_freq >= 5, doc_freq <= nrow(gmaps) * 0.85) %>%
  pull(word)

tfidf_km <- tokens_gmaps %>%
  filter(word %in% vocab_km) %>%
  count(doc_id, word) %>%
  bind_tf_idf(word, doc_id, n) %>%
  select(doc_id, word, tf_idf) %>%
  pivot_wider(names_from = word, values_from = tf_idf, values_fill = 0)

X_km <- as.matrix(tfidf_km[, -1])

# Cosine normalization untuk K-Means
row_norms <- sqrt(rowSums(X_km^2))
row_norms[row_norms == 0] <- 1
X_km_norm <- X_km / row_norms

cat(sprintf("    Matrix K-Means: %d dok x %d fitur\n", nrow(X_km_norm), ncol(X_km_norm)))

# K-Means k=4 (4 tipe turis berdasarkan literatur pariwisata)
set.seed(42)
km_result <- kmeans(X_km_norm, centers = 4, nstart = 30, iter.max = 200)

# Identifikasi label cluster dari top terms
cluster_top_words <- sapply(1:4, function(k) {
  center <- km_result$centers[k, ]
  names(sort(center, decreasing = TRUE))[1:12]
})

cat("\n    Top kata per cluster K-Means:\n")
for (k in 1:4) {
  cat(sprintf("    Cluster %d: %s\n", k, paste(cluster_top_words[, k][1:8], collapse = ", ")))
}

# Auto-label clusters berdasarkan kata kunci (heuristic)
label_cluster <- function(k) {
  words <- cluster_top_words[, k]
  nature_score   <- sum(words %in% c("komodo","laut","pulau","snorkel","alam","dive","hutan","pantai","pasir","karang"))
  culture_score  <- sum(words %in% c("budaya","museum","batak","adat","tradisi","sawah","pura","candi","upacara"))
  food_score     <- sum(words %in% c("makan","kuliner","kafe","resto","enak","cafe","food","drink","coffee","beach","bar"))
  accom_score    <- sum(words %in% c("hotel","villa","resort","kamar","nginap","stay","pool","spa","room","ubud","canggu"))
  scores <- c(
    "Petualang Alam"     = nature_score,
    "Wisatawan Budaya"   = culture_score,
    "Food & Lifestyle"   = food_score,
    "Wisatawan Premium"  = accom_score
  )
  names(which.max(scores))
}

cluster_labels_map <- setNames(
  sapply(1:4, label_cluster),
  as.character(1:4)
)
cat("\n    Label cluster:\n")
print(cluster_labels_map)

# Save cluster assignments
tourist_clusters <- tfidf_km %>%
  select(doc_id) %>%
  mutate(
    cluster       = km_result$cluster,
    cluster_label = cluster_labels_map[as.character(km_result$cluster)]
  ) %>%
  left_join(gmaps %>% select(doc_id, destination_name, rating, svm_sentiment = sentiment),
            by = "doc_id")

write_csv(tourist_clusters, file.path(PROC_DIR, "tourist_clusters.csv"))

# Cluster profiles (top words per cluster)
cluster_profiles <- data.frame(
  cluster       = 1:4,
  cluster_label = unname(cluster_labels_map),
  top_words     = sapply(1:4, function(k) paste(cluster_top_words[, k][1:10], collapse = ", ")),
  n_reviews     = as.integer(table(km_result$cluster)),
  pct_reviews   = round(as.numeric(table(km_result$cluster)) / nrow(X_km_norm) * 100, 1),
  stringsAsFactors = FALSE
)
write_csv(cluster_profiles, file.path(PROC_DIR, "cluster_profiles.csv"))

# Cluster distribution per destination
cluster_by_dest <- tourist_clusters %>%
  group_by(destination_name, cluster_label) %>%
  summarise(count = n(), .groups = "drop") %>%
  group_by(destination_name) %>%
  mutate(pct = round(count / sum(count) * 100, 1)) %>%
  ungroup()
write_csv(cluster_by_dest, file.path(PROC_DIR, "cluster_by_dest.csv"))

cat("    Saved -> tourist_clusters.csv, cluster_profiles.csv, cluster_by_dest.csv\n")
cat(sprintf("    Inertia (WSS): %.2f\n", km_result$tot.withinss))

saveRDS(list(model = km_result, vocab = vocab_km, labels = cluster_labels_map,
             top_words = cluster_top_words),
        file.path(MODEL_DIR, "kmeans_model.rds"))

# =============================================================================
# 6. LDA — TOPIC MODELING
# =============================================================================
cat("\n>>> [6/8] LDA Topic Modeling ...\n")

vocab_lda <- tokens_all %>%
  distinct(doc_id, word) %>%
  count(word, name = "doc_freq") %>%
  filter(doc_freq >= 3, doc_freq <= nrow(all_texts) * 0.9) %>%
  pull(word)

dtm_data <- tokens_all %>%
  filter(word %in% vocab_lda) %>%
  count(doc_id, word) %>%
  cast_dtm(doc_id, word, n)

cat(sprintf("    DTM: %d dok x %d kata  |  Vocab LDA: %d\n",
            nrow(dtm_data), ncol(dtm_data), length(vocab_lda)))

cat("    Evaluasi perplexity k=3..7 ...\n")
set.seed(42)
k_values <- 3:7
perplexity_scores <- numeric(length(k_values))
for (i in seq_along(k_values)) {
  lm_tmp <- LDA(dtm_data, k = k_values[i], method = "Gibbs",
                control = list(seed = 42, burnin = 100, iter = 500, thin = 10))
  perplexity_scores[i] <- perplexity(lm_tmp, newdata = dtm_data)
  cat(sprintf("    k=%d  perplexity=%.2f\n", k_values[i], perplexity_scores[i]))
}

optimal_k <- k_values[which.min(perplexity_scores)]
cat(sprintf("    Optimal k = %d\n", optimal_k))

lda_model <- LDA(dtm_data, k = optimal_k, method = "Gibbs",
                 control = list(seed = 42, burnin = 200, iter = 1000, thin = 10))

top_terms <- tidy(lda_model, matrix = "beta") %>%
  group_by(topic) %>% slice_max(beta, n = 15) %>% ungroup() %>%
  arrange(topic, desc(beta))

topic_keywords <- top_terms %>%
  group_by(topic) %>%
  summarise(top_words = paste(term[1:5], collapse = ", "), .groups = "drop")

cat("\n    Top kata per topik LDA:\n")
for (i in 1:optimal_k) {
  words <- top_terms %>% filter(topic == i) %>% pull(term)
  cat(sprintf("    Topik %d: %s\n", i, paste(words[1:8], collapse = ", ")))
}

doc_topics <- tidy(lda_model, matrix = "gamma") %>%
  group_by(document) %>% slice_max(gamma, n = 1) %>% ungroup() %>%
  rename(doc_id = document, dominant_topic = topic, topic_prob = gamma) %>%
  mutate(doc_id = as.integer(doc_id))

doc_topics_full <- all_texts %>%
  select(doc_id, destination_name, source) %>%
  inner_join(doc_topics, by = "doc_id")

topic_dist_dest <- doc_topics_full %>%
  group_by(destination_name, dominant_topic) %>%
  summarise(count = n(), .groups = "drop") %>%
  group_by(destination_name) %>%
  mutate(pct = round(count / sum(count) * 100, 1)) %>% ungroup()

write_csv(top_terms,       file.path(PROC_DIR, "lda_top_terms.csv"))
write_csv(doc_topics_full, file.path(PROC_DIR, "lda_doc_topics.csv"))
write_csv(topic_dist_dest, file.path(PROC_DIR, "lda_topic_by_dest.csv"))
write_csv(topic_keywords,  file.path(PROC_DIR, "lda_topic_keywords.csv"))
saveRDS(list(model = lda_model, top_terms = top_terms,
             doc_topics = doc_topics_full, topic_dist_dest = topic_dist_dest,
             optimal_k = optimal_k,
             perplexity_eval = data.frame(k = k_values, perplexity = perplexity_scores)),
        file.path(MODEL_DIR, "lda_model.rds"))
cat("    Saved -> lda_*.csv\n")

# =============================================================================
# 7. SARIMA — DEMAND FORECASTING (GOOGLE TRENDS)
# =============================================================================
cat("\n>>> [7/8] SARIMA Forecasting ...\n")

if (!is.null(trends)) {
  dest_cols        <- setdiff(names(trends), "date")
  forecast_horizon <- 26
  all_forecasts    <- list()

  for (col in dest_cols) {
    dest_label <- TREND_MAP[col]
    if (is.na(dest_label)) dest_label <- col
    ts_data <- ts(trends[[col]], frequency = 52)
    tryCatch({
      fit <- auto.arima(ts_data, seasonal = TRUE, stepwise = TRUE,
                        approximation = TRUE, max.p = 3, max.q = 3,
                        max.P = 2, max.Q = 2)
      fc  <- forecast(fit, h = forecast_horizon)
      last_date    <- max(trends$date)
      future_dates <- seq(last_date + 7, by = "week", length.out = forecast_horizon)
      all_forecasts[[col]] <- tibble(
        destination_name = dest_label,
        keyword          = col,
        date             = future_dates,
        forecast         = round(pmax(as.numeric(fc$mean), 0), 1),
        lower_80         = round(pmax(as.numeric(fc$lower[, 1]), 0), 1),
        upper_80         = round(pmin(as.numeric(fc$upper[, 1]), 100), 1),
        lower_95         = round(pmax(as.numeric(fc$lower[, 2]), 0), 1),
        upper_95         = round(pmin(as.numeric(fc$upper[, 2]), 100), 1),
        model            = as.character(fit)
      )
      cat(sprintf("    %s -> %s  avg_fc=%.1f\n",
                  col, as.character(fit), mean(all_forecasts[[col]]$forecast)))
    }, error = function(e) cat(sprintf("    GAGAL %s: %s\n", col, e$message)))
  }

  if (length(all_forecasts) > 0) {
    forecast_df <- bind_rows(all_forecasts)
    write_csv(forecast_df, file.path(PROC_DIR, "sarima_forecast.csv"))
    trends_long <- trends %>%
      pivot_longer(-date, names_to = "keyword", values_to = "search_index") %>%
      mutate(destination_name = TREND_MAP[keyword]) %>%
      filter(!is.na(destination_name))
    write_csv(trends_long, file.path(PROC_DIR, "trends_historical.csv"))
    saveRDS(list(forecasts = all_forecasts, forecast_df = forecast_df,
                 trends_long = trends_long),
            file.path(MODEL_DIR, "sarima_models.rds"))
    cat("    Saved -> sarima_forecast.csv, trends_historical.csv\n")
  }
} else {
  cat("    Google Trends tidak tersedia, skip.\n")
  forecast_df <- tibble()
}

# =============================================================================
# 8. WISMAN DATA PROCESSING (BPS + KEMENPAR) + FINAL SUMMARY
# =============================================================================
cat("\n>>> [8/8] Wisman Data + Final Summary ...\n")

# ---- Kemenpar monthly arrivals ----
wisman_monthly <- NULL
if (!is.null(kemenpar_raw)) {
  wisman_monthly <- kemenpar_raw %>%
    distinct(tahun, bulan_num, .keep_all = TRUE) %>%
    mutate(
      tahun    = as.integer(tahun),
      bulan    = as.integer(bulan_num),
      date     = as.Date(paste(tahun, bulan, "01", sep = "-")),
      bali     = suppressWarnings(as.numeric(ngurah_rai_bali)),
      ntb      = suppressWarnings(as.numeric(bil_ntb)),
      sulut    = suppressWarnings(as.numeric(sam_ratulangi_sulut)),
      total    = suppressWarnings(as.numeric(total_seluruh_pintu))
    ) %>%
    filter(!is.na(date), tahun >= 2022) %>%
    select(date, tahun, bulan, bali, ntb, sulut, total) %>%
    arrange(date)

  # Map ports ke destinasi (as proxy)
  # Bali → Canggu + Ubud; NTB → Mandalika; Sulut → Likupang
  wisman_by_dest <- wisman_monthly %>%
    pivot_longer(c(bali, ntb, sulut), names_to = "port", values_to = "arrivals") %>%
    mutate(
      destination_name = case_when(
        port == "bali"  ~ "Bali (Canggu+Ubud)",
        port == "ntb"   ~ "Mandalika Lombok",
        port == "sulut" ~ "Likupang",
        TRUE            ~ port
      )
    ) %>%
    filter(!is.na(arrivals)) %>%
    select(date, destination_name, arrivals, port)

  write_csv(wisman_monthly,  file.path(PROC_DIR, "wisman_monthly.csv"))
  write_csv(wisman_by_dest,  file.path(PROC_DIR, "wisman_by_dest.csv"))
  cat(sprintf("    Saved -> wisman_monthly.csv (%d baris)\n", nrow(wisman_monthly)))
  cat(sprintf("    Saved -> wisman_by_dest.csv (%d baris)\n", nrow(wisman_by_dest)))
} else {
  cat("    Kemenpar data tidak tersedia, skip.\n")
}

# ---- Composite destination scores ----
# Skor komposit = sentimen (35%) + rating (25%) + tren digital (25%) + volume (15%)
dest_scores <- sentiment_by_dest %>%
  filter(destination_name %in% DESTINATIONS) %>%
  select(destination_name, positive_pct, avg_rating, total_reviews)

if (exists("forecast_df") && nrow(forecast_df) > 0) {
  fc_avg <- forecast_df %>%
    group_by(destination_name) %>%
    summarise(avg_fc = mean(forecast, na.rm = TRUE), .groups = "drop")
  dest_scores <- dest_scores %>% left_join(fc_avg, by = "destination_name")
} else {
  dest_scores <- dest_scores %>% mutate(avg_fc = NA_real_)
}

dest_scores <- dest_scores %>%
  mutate(
    sent_score   = positive_pct,
    rat_score    = rescale(pmax(
      ifelse(is.nan(avg_rating) | is.na(avg_rating) | avg_rating == 0, 0, avg_rating),
      0), to = c(0, 100)),
    trend_score  = rescale(replace_na(avg_fc, 0), to = c(0, 100)),
    vol_score    = rescale(total_reviews, to = c(0, 100)),
    composite_score = round(
      sent_score  * 0.35 + rat_score   * 0.25 +
      trend_score * 0.25 + vol_score   * 0.15, 1
    )
  ) %>%
  arrange(desc(composite_score))

write_csv(dest_scores, file.path(PROC_DIR, "destination_scores.csv"))
cat("    Saved -> destination_scores.csv\n")
cat("\n    Ranking destinasi:\n")
print(dest_scores %>% select(destination_name, sent_score, rat_score,
                              trend_score, vol_score, composite_score),
      n = 10, row.names = FALSE)

# ---- Dashboard summary ----
dashboard_summary <- sentiment_by_dest %>%
  left_join(
    doc_topics_full %>%
      filter(source == "gmaps") %>%
      count(destination_name, dominant_topic) %>%
      group_by(destination_name) %>% slice_max(n, n = 1) %>% ungroup() %>%
      select(destination_name, main_topic = dominant_topic),
    by = "destination_name"
  )

if (!is.null(trends)) {
  trends_avg <- trends %>% select(-date) %>%
    summarise(across(everything(), mean, na.rm = TRUE)) %>%
    pivot_longer(everything(), names_to = "keyword", values_to = "avg_search_vol") %>%
    mutate(destination_name = TREND_MAP[keyword]) %>%
    filter(!is.na(destination_name)) %>% select(destination_name, avg_search_vol)
  dashboard_summary <- dashboard_summary %>%
    left_join(trends_avg, by = "destination_name") %>%
    mutate(avg_search_vol = replace_na(avg_search_vol, 0))
}

write_csv(dashboard_summary, file.path(PROC_DIR, "dashboard_summary.csv"))

saveRDS(list(
  labeled_reviews   = labeled_reviews,
  sentiment_dest    = sentiment_by_dest,
  dashboard_summary = dashboard_summary,
  lda_top_terms     = top_terms,
  lda_doc_topics    = doc_topics_full,
  lda_topic_dist    = topic_dist_dest,
  lda_topic_keywords= topic_keywords,
  optimal_k         = optimal_k,
  tourist_clusters  = tourist_clusters,
  cluster_profiles  = cluster_profiles,
  cluster_by_dest   = cluster_by_dest,
  dest_scores       = dest_scores,
  destinations      = DESTINATIONS
), file.path(MODEL_DIR, "dashboard_data.rds"))

# =============================================================================
# FINAL SUMMARY
# =============================================================================
cat("\n")
cat("=============================================================\n")
cat(" PIPELINE SELESAI — OUTPUT FILES\n")
cat("=============================================================\n")

outputs <- c(
  file.path(PROC_DIR, "labeled_reviews.csv"),
  file.path(PROC_DIR, "sentiment_by_dest.csv"),
  file.path(PROC_DIR, "model_evaluation.csv"),
  file.path(PROC_DIR, "googleplay_labeled.csv"),
  file.path(PROC_DIR, "app_satisfaction.csv"),
  file.path(PROC_DIR, "tourist_clusters.csv"),
  file.path(PROC_DIR, "cluster_profiles.csv"),
  file.path(PROC_DIR, "cluster_by_dest.csv"),
  file.path(PROC_DIR, "lda_top_terms.csv"),
  file.path(PROC_DIR, "lda_doc_topics.csv"),
  file.path(PROC_DIR, "lda_topic_by_dest.csv"),
  file.path(PROC_DIR, "sarima_forecast.csv"),
  file.path(PROC_DIR, "trends_historical.csv"),
  file.path(PROC_DIR, "wisman_monthly.csv"),
  file.path(PROC_DIR, "wisman_by_dest.csv"),
  file.path(PROC_DIR, "destination_scores.csv"),
  file.path(PROC_DIR, "dashboard_summary.csv"),
  file.path(MODEL_DIR, "svm_model.rds"),
  file.path(MODEL_DIR, "svm_play_model.rds"),
  file.path(MODEL_DIR, "kmeans_model.rds"),
  file.path(MODEL_DIR, "lda_model.rds"),
  file.path(MODEL_DIR, "sarima_models.rds"),
  file.path(MODEL_DIR, "dashboard_data.rds")
)

for (f in outputs) {
  if (file.exists(f)) cat(sprintf("  [OK] %-45s %7.1f KB\n",
    basename(f), file.size(f) / 1024))
  else cat(sprintf("  [--] %-45s belum dibuat\n", basename(f)))
}

cat("=============================================================\n")
cat(sprintf(" SVM #1 Accuracy : %.2f%%  Kappa=%.4f\n", acc, kap))
if (!is.null(play_eval_df))
  cat(sprintf(" SVM #2 Accuracy : %.2f%%  Kappa=%.4f\n", acc_p, kap_p))
cat(sprintf(" K-Means k=4     : WSS=%.2f\n", km_result$tot.withinss))
cat(sprintf(" LDA k optimal   : %d topik\n", optimal_k))
cat("=============================================================\n")
