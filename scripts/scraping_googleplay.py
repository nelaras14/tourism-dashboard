import os
import csv
import logging
import time
import random
from datetime import datetime

from google_play_scraper import reviews, Sort
from tqdm import tqdm

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR  = os.path.join(BASE_DIR, "data", "raw")
LOG_FILE = os.path.join(BASE_DIR, "scraping.log")
OUT_CSV  = os.path.join(RAW_DIR, "googleplay_reviews.csv")

os.makedirs(RAW_DIR, exist_ok=True)

# ---------------------------------------------------------------------------
# Logging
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
APPS = [
    {"name": "Traveloka", "app_id": "com.traveloka.android"},
    {"name": "Tiket.com", "app_id": "com.tiket.gits"},
    {"name": "PegiPegi",  "app_id": "com.pegipegi.android"},
]

KEYWORDS = [
    "bali", "lombok", "labuan bajo", "danau toba", "likupang",
    "canggu", "ubud", "wisata", "hotel", "destinasi",
]

MIN_REVIEWS  = 500
BATCH_SIZE   = 200   # max reviews per API call (library cap is 200)
DELAY        = (1.5, 3.5)   # seconds between batches
LANG         = "id"
COUNTRY      = "id"

CSV_FIELDS = [
    "app_name", "app_id", "score", "review_text",
    "date", "thumbs_up", "scraped_at",
]

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def rand_sleep():
    time.sleep(random.uniform(*DELAY))


def contains_keyword(text: str) -> bool:
    if not text:
        return False
    lower = text.lower()
    return any(kw in lower for kw in KEYWORDS)


def init_csv(path: str):
    if not os.path.exists(path):
        with open(path, "w", newline="", encoding="utf-8-sig") as f:
            csv.DictWriter(f, fieldnames=CSV_FIELDS).writeheader()


def append_csv(records: list[dict], path: str):
    with open(path, "a", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=CSV_FIELDS, extrasaction="ignore")
        writer.writerows(records)


def count_saved(path: str, app_id: str) -> int:
    if not os.path.exists(path):
        return 0
    count = 0
    with open(path, encoding="utf-8-sig") as f:
        for row in csv.DictReader(f):
            if row.get("app_id") == app_id:
                count += 1
    return count


def parse_record(entry: dict, app_name: str, app_id: str) -> dict:
    raw_date = entry.get("at")
    if isinstance(raw_date, datetime):
        date_str = raw_date.strftime("%Y-%m-%d")
    else:
        date_str = str(raw_date) if raw_date else ""

    return {
        "app_name":   app_name,
        "app_id":     app_id,
        "score":      entry.get("score", 0),
        "review_text": (entry.get("content") or "").strip(),
        "date":       date_str,
        "thumbs_up":  entry.get("thumbsUpCount", 0),
        "scraped_at": datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S"),
    }


# ---------------------------------------------------------------------------
# Per-app scraper
# ---------------------------------------------------------------------------
def scrape_app(app: dict) -> int:
    app_name = app["name"]
    app_id   = app["app_id"]

    already = count_saved(OUT_CSV, app_id)
    if already >= MIN_REVIEWS:
        log.info("Already have %d reviews for %s — skipping.", already, app_name)
        return already

    log.info("=== Scraping Google Play: %s (%s) ===", app_name, app_id)

    collected   = 0
    saved       = 0
    seen_ids    = set()
    next_token  = None

    # We fetch more than MIN_REVIEWS because keyword filter reduces the set.
    # Aim for 3× MIN_REVIEWS fetched to guarantee MIN_REVIEWS after filtering.
    fetch_target = MIN_REVIEWS * 3

    with tqdm(total=MIN_REVIEWS, desc=f"  {app_name}", unit="review", leave=False) as pbar:
        while saved < MIN_REVIEWS and collected < fetch_target:
            try:
                result, next_token = reviews(
                    app_id,
                    lang=LANG,
                    country=COUNTRY,
                    sort=Sort.NEWEST,
                    count=BATCH_SIZE,
                    continuation_token=next_token,
                )
            except Exception as exc:
                log.error("API error for %s: %s", app_name, exc)
                break

            if not result:
                log.info("No more reviews returned for %s.", app_name)
                break

            batch_records = []
            for entry in result:
                rev_id = entry.get("reviewId", "")
                if rev_id in seen_ids:
                    continue
                seen_ids.add(rev_id)
                collected += 1

                record = parse_record(entry, app_name, app_id)
                if contains_keyword(record["review_text"]):
                    batch_records.append(record)

            if batch_records:
                append_csv(batch_records, OUT_CSV)
                saved += len(batch_records)
                pbar.update(len(batch_records))
                log.info(
                    "  %s — fetched %d, matched %d, total saved %d",
                    app_name, len(result), len(batch_records), saved,
                )

            if next_token is None:
                log.info("Reached end of reviews for %s.", app_name)
                break

            rand_sleep()

    log.info("Done %s — %d matching reviews saved (fetched %d total).",
             app_name, saved, collected)
    return saved


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
def main():
    log.info("Google Play scraper started.")
    log.info("Output: %s", OUT_CSV)
    init_csv(OUT_CSV)

    summary = {}
    for app in APPS:
        try:
            n = scrape_app(app)
            summary[app["name"]] = n
        except Exception as exc:
            log.exception("Unexpected error for %s: %s", app["name"], exc)
            summary[app["name"]] = -1
        rand_sleep()

    # Summary table
    print("\n" + "=" * 52)
    print("  GOOGLE PLAY SCRAPING — SUMMARY")
    print("=" * 52)
    print(f"  {'App':<18} {'Saved':>8}  {'Keywords used'}")
    print("  " + "-" * 48)
    for name, count in summary.items():
        status = "OK" if count >= MIN_REVIEWS else ("PARTIAL" if count > 0 else "FAILED")
        print(f"  {name:<18} {count:>8}  {status}")
    print("=" * 52)
    kw_display = ", ".join(KEYWORDS[:5]) + f" … (+{len(KEYWORDS)-5} more)"
    print(f"\n  Filter keywords : {kw_display}")
    print(f"  Output file     : {OUT_CSV}")

    log.info("Google Play scraper finished. Summary: %s", summary)


if __name__ == "__main__":
    main()
