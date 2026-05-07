# =============================================================================
# Deploy Smart Tourism Dashboard ke shinyapps.io
# Pakai: source("deploy.R")  — atau jalankan baris demi baris
# =============================================================================

# ── Prasyarat ────────────────────────────────────────────────────────────────
# 1. Sudah daftar di https://www.shinyapps.io
# 2. Sudah jalankan rsconnect::setAccountInfo(name=, token=, secret=) sekali
#    (copy dari shinyapps.io → Account → Tokens)

if (!requireNamespace("rsconnect", quietly = TRUE)) install.packages("rsconnect")

ROOT      <- normalizePath(".", mustWork = TRUE)
APP_DIR   <- file.path(ROOT, "dashboard")
DATA_SRC  <- file.path(ROOT, "data", "processed")
DATA_DEST <- file.path(APP_DIR, "data", "processed")

stopifnot(
  "app.R tidak ditemukan"           = file.exists(file.path(APP_DIR, "app.R")),
  "data/processed/ tidak ditemukan" = dir.exists(DATA_SRC)
)

# ── Sync data ke folder dashboard ────────────────────────────────────────────
cat("[1/4] Sync data ke folder dashboard…\n")
dir.create(DATA_DEST, recursive = TRUE, showWarnings = FALSE)
files_rel <- list.files(DATA_SRC, recursive = TRUE)
n_copied  <- 0L
n_failed  <- 0L
for (rel in files_rel) {
  src <- file.path(DATA_SRC,  rel)
  dst <- file.path(DATA_DEST, rel)
  dir.create(dirname(dst), recursive = TRUE, showWarnings = FALSE)
  ok <- file.copy(src, dst, overwrite = TRUE, copy.date = TRUE)
  if (isTRUE(ok)) n_copied <- n_copied + 1L else n_failed <- n_failed + 1L
}
cat(sprintf("     %d file disalin (%d gagal)\n", n_copied, n_failed))
if (n_copied == 0) stop("Tidak ada file yang disalin — cek path DATA_SRC: ", DATA_SRC)

# ── Hitung ukuran bundle ─────────────────────────────────────────────────────
cat("[2/4] Cek ukuran bundle…\n")
all_files <- list.files(APP_DIR, recursive = TRUE, full.names = TRUE,
                        all.files = FALSE)
ignored   <- readLines(file.path(APP_DIR, ".rscignore"), warn = FALSE)
ignored   <- ignored[nzchar(ignored) & !startsWith(ignored, "#")]
matched   <- character(0)
for (pat in ignored) {
  glob <- utils::glob2rx(pat)
  matched <- c(matched, all_files[grepl(glob, basename(all_files))])
}
keep    <- setdiff(all_files, matched)
size_mb <- sum(file.size(keep)) / 1024^2
cat(sprintf("     %d file akan diupload, total %.2f MB (limit shinyapps free: 1 GB)\n",
            length(keep), size_mb))

# ── Cek rsconnect account ────────────────────────────────────────────────────
cat("[3/4] Cek akun rsconnect…\n")
acc <- rsconnect::accounts()
if (nrow(acc) == 0) {
  stop("Belum set akun. Jalankan dulu:\n",
       "  rsconnect::setAccountInfo(name='YOUR_ACCOUNT', ",
       "token='YOUR_TOKEN', secret='YOUR_SECRET')")
}
cat("     Akun aktif:", paste(acc$name, collapse = ", "), "\n")

# ── Deploy ───────────────────────────────────────────────────────────────────
cat("[4/4] Deploy ke shinyapps.io…\n")
cat("     (Bisa 5–15 menit di deploy pertama — semua R packages dibangun di server)\n\n")

rsconnect::deployApp(
  appDir       = APP_DIR,
  appName      = "smart-tourism-id",
  appTitle     = "Smart Tourism Dashboard Indonesia",
  appFiles     = NULL,
  forceUpdate  = TRUE,
  launch.browser = TRUE
)

cat("\nSelesai. App live di: https://", acc$name[1], ".shinyapps.io/smart-tourism-id/\n", sep = "")
cat("Jangan lupa set GEMINI_API_KEY di shinyapps.io dashboard → app → Settings → Variables\n")
