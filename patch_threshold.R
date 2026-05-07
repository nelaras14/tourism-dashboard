library(readr); library(dplyr)
PROC <- "C:/Users/ASUS/tourism-dashboard/data/processed"

df <- read_csv(file.path(PROC, "labeled_reviews.csv"), show_col_types=FALSE)

# Terapkan threshold baru: pos>=0.97, neg<=0.70, sisanya neutral
df <- df %>%
  mutate(svm_sentiment = case_when(
    prob_positive >= 0.97 ~ "positive",
    prob_positive <= 0.70 ~ "negative",
    TRUE                  ~ "neutral"
  ))

cat("Distribusi baru:\n"); print(table(df$svm_sentiment))

# Update sentiment_by_dest
sent <- df %>%
  group_by(destination_name) %>%
  summarise(
    total_reviews     = n(),
    avg_rating        = round(mean(ifelse(rating>0,rating,NA), na.rm=TRUE), 3),
    positive_count    = sum(svm_sentiment=="positive"),
    neutral_count     = sum(svm_sentiment=="neutral"),
    negative_count    = sum(svm_sentiment=="negative"),
    positive_pct      = round(mean(svm_sentiment=="positive")*100, 1),
    neutral_pct       = round(mean(svm_sentiment=="neutral")*100,  1),
    negative_pct      = round(mean(svm_sentiment=="negative")*100, 1),
    avg_prob_positive = round(mean(prob_positive), 3),
    .groups = "drop"
  )

cat("\nRingkasan per destinasi:\n")
print(as.data.frame(sent[, c("destination_name","positive_pct","neutral_pct","negative_pct")]),
      row.names=FALSE)

write_csv(df,   file.path(PROC, "labeled_reviews.csv"))
write_csv(sent, file.path(PROC, "sentiment_by_dest.csv"))
cat("\nSaved.\n")
