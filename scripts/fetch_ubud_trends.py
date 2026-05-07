"""
fetch_ubud_trends.py
Fetch Google Trends untuk Ubud (standalone) lalu merge ke
google_trends_destinations.csv yang sudah ada.

Ubud di-query bersama Canggu sebagai anchor point,
sehingga skala relatifnya bisa dibandingkan.
"""
import os, sys, time, logging
from datetime import date

if sys.stdout.encoding and sys.stdout.encoding.lower() != "utf-8":
    sys.stdout.reconfigure(encoding="utf-8")

try:
    import urllib3.util.retry as _retry_mod
    _OrigRetry = _retry_mod.Retry
    class _PatchedRetry(_OrigRetry):
        def __init__(self, *args, method_whitelist=None, allowed_methods=None, **kwargs):
            if method_whitelist is not None and allowed_methods is None:
                allowed_methods = method_whitelist
            super().__init__(*args, allowed_methods=allowed_methods, **kwargs)
    _retry_mod.Retry = _PatchedRetry
    import urllib3
    urllib3.util.Retry = _PatchedRetry
except Exception:
    pass

import pandas as pd
from pytrends.request import TrendReq
from pytrends.exceptions import TooManyRequestsError

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR  = os.path.join(BASE_DIR, "data", "raw")

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[logging.StreamHandler()],
)
log = logging.getLogger(__name__)

TIMEFRAME = f"2023-01-01 {date.today().isoformat()}"
GEO       = "ID"

# Query Ubud + Canggu bersama agar skala sebanding
# (Canggu sudah ada di destinations.csv sebagai anchor)
KEYWORDS  = ["Ubud", "Canggu"]

def main():
    log.info("Fetching Google Trends: %s  timeframe: %s", KEYWORDS, TIMEFRAME)

    pt = TrendReq(
        hl="id-ID", tz=420, timeout=(10, 30), retries=3, backoff_factor=1.0,
        requests_args={"headers": {"Accept-Language": "id-ID,id;q=0.9,en;q=0.8"}},
    )

    for attempt in range(1, 4):
        try:
            pt.build_payload(KEYWORDS, cat=0, timeframe=TIMEFRAME, geo=GEO)
            break
        except TooManyRequestsError:
            wait = 120 * attempt
            log.warning("Rate limited (attempt %d). Waiting %ds ...", attempt, wait)
            time.sleep(wait)
    else:
        log.error("Gagal fetch setelah 3 percobaan.")
        return

    df_new = pt.interest_over_time()
    if df_new.empty:
        log.error("Data kosong dari Google Trends.")
        return

    if "isPartial" in df_new.columns:
        df_new = df_new[df_new["isPartial"] == False].drop(columns=["isPartial"])
    df_new.index.name = "date"
    df_new = df_new.reset_index()
    df_new["date"] = pd.to_datetime(df_new["date"]).dt.date

    log.info("Fetched %d rows. Columns: %s", len(df_new), list(df_new.columns))

    # -----------------------------------------------------------------------
    # Merge Ubud ke google_trends_destinations.csv
    # Canggu dipakai sebagai anchor: scaling Ubud relative to existing Canggu
    # -----------------------------------------------------------------------
    dest_path = os.path.join(RAW_DIR, "google_trends_destinations.csv")
    if not os.path.exists(dest_path):
        log.error("google_trends_destinations.csv tidak ditemukan.")
        return

    df_dest = pd.read_csv(dest_path, encoding="utf-8-sig")
    df_dest["date"] = pd.to_datetime(df_dest["date"]).dt.date

    # Scaling: hitung rasio rata-rata Canggu di kedua dataset
    # untuk normalisasi Ubud ke skala yang sama
    merged_check = df_dest.merge(
        df_new[["date", "Canggu"]].rename(columns={"Canggu": "Canggu_new"}),
        on="date", how="inner"
    )

    if len(merged_check) > 0 and "Canggu" in df_dest.columns:
        canggu_old_mean = merged_check["Canggu"].mean()
        canggu_new_mean = merged_check["Canggu_new"].mean()
        if canggu_new_mean > 0:
            scale_factor = canggu_old_mean / canggu_new_mean
            log.info(
                "Scale factor Canggu (old %.2f / new %.2f) = %.4f",
                canggu_old_mean, canggu_new_mean, scale_factor
            )
        else:
            scale_factor = 1.0
            log.warning("Canggu_new mean = 0, scale factor = 1.0 (no scaling)")
    else:
        scale_factor = 1.0
        log.warning("Tidak bisa hitung scale factor, pakai 1.0")

    # Buat kolom Ubud yang sudah di-scale
    ubud_series = df_new[["date", "Ubud"]].copy()
    ubud_series["Ubud_scaled"] = (ubud_series["Ubud"] * scale_factor).round().astype(int)

    # Merge ke df_dest
    df_dest = df_dest.merge(
        ubud_series[["date", "Ubud_scaled"]].rename(columns={"Ubud_scaled": "Ubud"}),
        on="date", how="left"
    )
    df_dest["Ubud"] = df_dest["Ubud"].fillna(0).astype(int)

    # Simpan
    df_dest.to_csv(dest_path, index=False, encoding="utf-8-sig")
    log.info("Ubud berhasil ditambahkan ke %s (%d rows)", dest_path, len(df_dest))

    # Simpan juga file mentah Ubud+Canggu untuk referensi
    raw_path = os.path.join(RAW_DIR, "google_trends_ubud_raw.csv")
    df_new.to_csv(raw_path, index=False, encoding="utf-8-sig")
    log.info("Raw Ubud+Canggu disimpan ke %s", raw_path)

    # Summary
    print("\n" + "=" * 55)
    print("  UBUD GOOGLE TRENDS - SELESAI")
    print("=" * 55)
    print(f"  Periode  : {df_new['date'].min()} -> {df_new['date'].max()}")
    print(f"  Rows     : {len(df_new)}")
    print(f"  Ubud max : {df_new['Ubud'].max()}  (peak: {df_new.loc[df_new['Ubud'].idxmax(), 'date']})")
    print(f"  Canggu max (new batch): {df_new['Canggu'].max()}")
    print(f"  Scale factor applied : {scale_factor:.4f}")
    print(f"\n  Kolom di destinations.csv sekarang:")
    print(f"  {list(df_dest.columns)}")
    print("=" * 55)

if __name__ == "__main__":
    main()
