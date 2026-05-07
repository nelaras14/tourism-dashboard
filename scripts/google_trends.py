import os
import sys
import time
import logging
from datetime import date

# Force UTF-8 output so Unicode box-drawing characters print on Windows
if sys.stdout.encoding and sys.stdout.encoding.lower() != "utf-8":
    sys.stdout.reconfigure(encoding="utf-8")

# ── Monkey-patch: urllib3 ≥ 2.0 renamed method_whitelist → allowed_methods.
# pytrends 4.9.2 still uses the old name, so we shim it here.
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

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR  = os.path.join(BASE_DIR, "data", "raw")
LOG_FILE = os.path.join(BASE_DIR, "scraping.log")

os.makedirs(RAW_DIR, exist_ok=True)

# ---------------------------------------------------------------------------
# Logging — appends to the same scraping.log used by other scripts
# ---------------------------------------------------------------------------
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[
        logging.FileHandler(LOG_FILE, encoding="utf-8"),
        logging.StreamHandler(),
    ],
)
log = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------
TIMEFRAME  = f"2023-01-01 {date.today().isoformat()}"
GEO        = "ID"
RATE_LIMIT_PAUSE = 60       # seconds between group requests (Google TOS)
RETRY_PAUSE      = 120      # seconds to wait after a 429 / TooManyRequests
MAX_RETRIES      = 3

KEYWORD_GROUPS = [
    {
        "label":    "nomad",
        "out_stem": "google_trends_nomad",
        "keywords": [
            "co-working space Bali",
            "digital nomad Indonesia",
            "visa digital nomad",
            "long term stay Bali",
            "remote work Bali",
        ],
    },
    {
        "label":    "destinations",
        "out_stem": "google_trends_destinations",
        "keywords": [
            "Labuan Bajo",
            "Likupang",
            "Mandalika",
            "Danau Toba",
            "Canggu",
        ],
    },
    {
        "label":    "overtourism",
        "out_stem": "google_trends_overtourism",
        "keywords": [
            "harga sewa Bali",
            "Bali too crowded",
            "overtourism Bali",
            "gentrifikasi Bali",
            "biaya hidup Bali",
        ],
    },
]


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def build_pytrends() -> TrendReq:
    """Return a TrendReq session with Indonesian locale headers."""
    return TrendReq(
        hl="id-ID",
        tz=420,            # UTC+7 WIB
        timeout=(10, 30),
        retries=2,
        backoff_factor=0.5,
        requests_args={"headers": {"Accept-Language": "id-ID,id;q=0.9,en;q=0.8"}},
    )


def fetch_with_retry(pt: TrendReq, keywords: list[str], timeframe: str, geo: str) -> TrendReq:
    """Build payload with automatic retry on rate-limit errors."""
    for attempt in range(1, MAX_RETRIES + 1):
        try:
            pt.build_payload(keywords, cat=0, timeframe=timeframe, geo=geo, gprop="")
            return pt
        except TooManyRequestsError:
            if attempt == MAX_RETRIES:
                raise
            log.warning(
                "Rate-limited by Google (attempt %d/%d). Waiting %ds …",
                attempt, MAX_RETRIES, RETRY_PAUSE * attempt,
            )
            time.sleep(RETRY_PAUSE * attempt)
    return pt   # unreachable, but satisfies type checkers


def get_interest_over_time(pt: TrendReq, keywords: list[str]) -> pd.DataFrame:
    df = pt.interest_over_time()
    if df.empty:
        log.warning("interest_over_time returned empty DataFrame.")
        return df
    if "isPartial" in df.columns:
        df = df[df["isPartial"] == False].drop(columns=["isPartial"])
    df.index.name = "date"
    df = df.reset_index()
    df["date"] = pd.to_datetime(df["date"]).dt.date
    return df


def get_interest_by_region(pt: TrendReq, keywords: list[str]) -> pd.DataFrame:
    df = pt.interest_by_region(resolution="REGION", inc_low_vol=True, inc_geo_code=True)
    if df.empty:
        log.warning("interest_by_region returned empty DataFrame.")
        return df
    df.index.name = "region"
    return df.reset_index()


def save(df: pd.DataFrame, path: str, label: str):
    df.to_csv(path, index=False, encoding="utf-8-sig")
    log.info("Saved %s → %s  (%d rows × %d cols)", label, path, *df.shape)


def print_summary(label: str, df_time: pd.DataFrame, df_region: pd.DataFrame, keywords: list[str]):
    sep = "─" * 60
    print(f"\n{sep}")
    print(f"  Group : {label.upper()}")
    print(sep)

    if not df_time.empty:
        print(f"  Period  : {df_time['date'].min()}  →  {df_time['date'].max()}")
        print(f"  Rows    : {len(df_time)}")
        print("  Keyword peak interest (max index):")
        for kw in keywords:
            if kw in df_time.columns:
                peak_val  = df_time[kw].max()
                peak_date = df_time.loc[df_time[kw].idxmax(), "date"]
                print(f"    {kw:<35} {peak_val:>3}  (peak: {peak_date})")
    else:
        print("  interest_over_time : no data")

    if not df_region.empty:
        print(f"\n  interest_by_region : {len(df_region)} regions")
        top = df_region.copy()
        # Sum across all keyword columns for an overall ranking
        kw_cols = [c for c in df_region.columns if c in keywords]
        if kw_cols:
            top["_total"] = top[kw_cols].sum(axis=1)
            top5 = top.nlargest(5, "_total")[["region"] + kw_cols]
            print("  Top 5 regions:")
            print(top5.to_string(index=False))
    else:
        print("  interest_by_region : no data")

    print(sep)


# ---------------------------------------------------------------------------
# Main collection loop
# ---------------------------------------------------------------------------
def collect_group(pt: TrendReq, group: dict) -> tuple[pd.DataFrame, pd.DataFrame]:
    label    = group["label"]
    keywords = group["keywords"]
    log.info("Collecting group: %s  |  keywords: %s", label, keywords)

    fetch_with_retry(pt, keywords, TIMEFRAME, GEO)

    df_time   = get_interest_over_time(pt, keywords)
    # Small pause between API calls within the same group
    time.sleep(5)
    df_region = get_interest_by_region(pt, keywords)

    return df_time, df_region


def main():
    log.info("Google Trends collector started.  Timeframe: %s  Geo: %s", TIMEFRAME, GEO)

    pt = build_pytrends()
    results = {}

    for idx, group in enumerate(KEYWORD_GROUPS):
        label    = group["label"]
        out_stem = group["out_stem"]

        try:
            df_time, df_region = collect_group(pt, group)

            # Save both tables
            time_path   = os.path.join(RAW_DIR, f"{out_stem}.csv")
            region_path = os.path.join(RAW_DIR, f"{out_stem}_by_region.csv")

            if not df_time.empty:
                save(df_time,   time_path,   f"{label} / over_time")
            if not df_region.empty:
                save(df_region, region_path, f"{label} / by_region")

            results[label] = (df_time, df_region, group["keywords"])

        except TooManyRequestsError:
            log.error("Exhausted retries for group '%s'. Skipping.", label)
            results[label] = (pd.DataFrame(), pd.DataFrame(), group["keywords"])
        except Exception as exc:
            log.exception("Unexpected error for group '%s': %s", label, exc)
            results[label] = (pd.DataFrame(), pd.DataFrame(), group["keywords"])

        # Rate-limit pause between groups (skip after the last one)
        if idx < len(KEYWORD_GROUPS) - 1:
            log.info("Waiting %ds before next group (rate-limit courtesy pause) …", RATE_LIMIT_PAUSE)
            for remaining in range(RATE_LIMIT_PAUSE, 0, -10):
                print(f"  Next group in {remaining}s …", end="\r", flush=True)
                time.sleep(min(10, remaining))
            print(" " * 40, end="\r")   # clear the countdown line

    # ------------------------------------------------------------------
    # Summary
    # ------------------------------------------------------------------
    print("\n" + "=" * 60)
    print("  GOOGLE TRENDS COLLECTION - SUMMARY")
    print("=" * 60)
    for label, (df_time, df_region, keywords) in results.items():
        print_summary(label, df_time, df_region, keywords)

    saved_files = [
        f for f in os.listdir(RAW_DIR) if f.startswith("google_trends")
    ]
    print(f"\nFiles written to {RAW_DIR}/")
    for f in sorted(saved_files):
        fpath = os.path.join(RAW_DIR, f)
        size  = os.path.getsize(fpath)
        print(f"  {f:<50} {size/1024:>7.1f} KB")

    log.info("Google Trends collector finished.")


if __name__ == "__main__":
    main()
