library(readr); library(dplyr)
df <- read_csv("C:/Users/ASUS/tourism-dashboard/data/processed/labeled_reviews.csv", show_col_types=FALSE)
cat("Distribusi prob_positive:\n")
cat(sprintf("  >=0.97   : %d (%.1f%%)\n", sum(df$prob_positive>=0.97), mean(df$prob_positive>=0.97)*100))
cat(sprintf("  0.90-0.97: %d (%.1f%%)\n", sum(df$prob_positive>=0.90 & df$prob_positive<0.97), mean(df$prob_positive>=0.90 & df$prob_positive<0.97)*100))
cat(sprintf("  0.70-0.90: %d (%.1f%%)\n", sum(df$prob_positive>=0.70 & df$prob_positive<0.90), mean(df$prob_positive>=0.70 & df$prob_positive<0.90)*100))
cat(sprintf("  0.35-0.70: %d (%.1f%%)\n", sum(df$prob_positive>0.35 & df$prob_positive<0.70), mean(df$prob_positive>0.35 & df$prob_positive<0.70)*100))
cat(sprintf("  <=0.35   : %d (%.1f%%)\n", sum(df$prob_positive<=0.35), mean(df$prob_positive<=0.35)*100))
cat(sprintf("\nQuantiles: Q10=%.3f Q25=%.3f Q50=%.3f Q75=%.3f Q90=%.3f\n",
  quantile(df$prob_positive,0.10), quantile(df$prob_positive,0.25),
  quantile(df$prob_positive,0.50), quantile(df$prob_positive,0.75),
  quantile(df$prob_positive,0.90)))
