"""
TripAdvisor Indonesia Travel Forum scraper
requests + BeautifulSoup — no Selenium required for forum pages

Methodology: Andariesta & Wasesa (2022)
  Journal of Tourism Futures, DOI: 10.1108/JTF-10-2021-0239

Collects forum TOPICS (not reviews) from:
  https://www.tripadvisor.com/ShowForum-g294225-i7219-Indonesia

Outputs:
  data/raw/tripadvisor_forum_raw.csv      — one row per topic
  data/raw/tripadvisor_forum_monthly.csv  — aggregated by YYYY-MM
"""

import os
import re
import json
import time
import random
import logging
from collections import defaultdict
from datetime import datetime, timedelta

import pandas as pd
from bs4 import BeautifulSoup
import undetected_chromedriver as uc
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.common.by import By
from selenium.common.exceptions import TimeoutException

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR  = os.path.join(BASE_DIR, "data", "raw")
LOG_FILE = os.path.join(BASE_DIR, "scraping.log")
OUT_RAW  = os.path.join(RAW_DIR, "tripadvisor_forum_raw.csv")
OUT_AGG  = os.path.join(RAW_DIR, "tripadvisor_forum_monthly.csv")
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
FORUM_URL  = "https://www.tripadvisor.com/ShowForum-g294225-i7219-Indonesia.html"
BASE_TA    = "https://www.tripadvisor.com"
DELAY      = (2.0, 4.0)          # polite delay between pages
MAX_PAGES  = 120                  # safety cap (~3 000 topics at 25/page)
PAGE_SIZE  = 25                   # TripAdvisor forum shows 25 topics/page

# Destination keyword map — used to tag each topic title
DEST_KEYWORDS: dict[str, list[str]] = {
    "Bali":         ["bali"],
    "Canggu":       ["canggu"],
    "Ubud":         ["ubud"],
    "Lombok":       ["lombok"],
    "Mandalika":    ["mandalika", "kuta lombok"],
    "Labuan Bajo":  ["labuan bajo", "labuanbajo", "komodo", "flores"],
    "Danau Toba":   ["danau toba", "lake toba", "toba", "samosir"],
    "Likupang":     ["likupang", "bunaken", "manado"],
}

# ---------------------------------------------------------------------------
# Browser-based fetcher (undetected_chromedriver)
# TripAdvisor uses Akamai Bot Manager — requires real browser JS execution.
# We use uc just as an HTTP transport; all parsing stays in BeautifulSoup.
# ---------------------------------------------------------------------------
def _build_driver() -> uc.Chrome:
    opts = uc.ChromeOptions()
    opts.add_argument("--window-size=1280,900")
    opts.add_argument("--lang=en-US")
    opts.add_argument("--no-sandbox")
    opts.add_argument("--disable-dev-shm-usage")
    return uc.Chrome(options=opts, version_main=None)


def _dismiss_consent(driver: uc.Chrome):
    """Click any cookie/privacy consent button."""
    try:
        btn = WebDriverWait(driver, 8).until(
            EC.element_to_be_clickable((By.XPATH,
                "//button[contains(translate(.,'ABCDEFGHIJKLMNOPQRSTUVWXYZ',"
                "'abcdefghijklmnopqrstuvwxyz'),'accept') or "
                "contains(translate(.,'ABCDEFGHIJKLMNOPQRSTUVWXYZ',"
                "'abcdefghijklmnopqrstuvwxyz'),'agree') or "
                "contains(translate(.,'ABCDEFGHIJKLMNOPQRSTUVWXYZ',"
                "'abcdefghijklmnopqrstuvwxyz'),'i agree')]"))
        )
        driver.execute_script("arguments[0].click();", btn)
        time.sleep(1.5)
        log.info("Dismissed consent dialog.")
    except (TimeoutException, Exception):
        pass


def _warm_up(driver: uc.Chrome):
    """Navigate naturally: homepage → Indonesia tourism page → forum.
    Establishes cookies and mimics human browsing before hitting the forum.
    """
    steps = [
        ("https://www.tripadvisor.com/", 4, 7),
        ("https://www.tripadvisor.com/Tourism-g294225-Indonesia-Vacations.html", 3, 5),
    ]
    for url, lo, hi in steps:
        try:
            driver.get(url)
            _dismiss_consent(driver)
            # Simulate reading the page
            driver.execute_script("window.scrollTo(0, document.body.scrollHeight * 0.4);")
            time.sleep(random.uniform(lo, hi))
            driver.execute_script("window.scrollTo(0, 0);")
            time.sleep(random.uniform(1, 2))
            log.info("Warm-up: visited %s", url[:60])
        except Exception as exc:
            log.warning("Warm-up step failed: %s", exc)


def _is_blocked(html: str) -> bool:
    """Return True only for definitive bot-detection pages, not consent dialogs."""
    indicators = [
        'id="px-captcha"',          # PerimeterX CAPTCHA
        'id="challenge-form"',      # Cloudflare challenge
        'class="g-recaptcha"',      # reCAPTCHA
        '"challengeType"',          # Akamai challenge JSON
        'data-sitekey=',            # any CAPTCHA sitekey
    ]
    hl = html.lower()
    return any(ind.lower() in hl for ind in indicators)


def fetch(url: str, driver: uc.Chrome, retries: int = 2) -> str | None:
    """Load URL in the browser; wait for forum links; return page source."""
    for attempt in range(1, retries + 1):
        try:
            driver.get(url)
            # Wait up to 25 s for topic links or any TA nav to appear
            try:
                WebDriverWait(driver, 25).until(
                    EC.presence_of_element_located((By.XPATH,
                        "//a[contains(@href,'ShowTopic')] | "
                        "//a[contains(@href,'ShowForum')] | "
                        "//*[@id='BODY_BLOCK_JQUERY_REFLOW']"))
                )
            except TimeoutException:
                pass
            _dismiss_consent(driver)
            time.sleep(random.uniform(2, 3))
            # Scroll gently to trigger lazy loading
            driver.execute_script("window.scrollTo(0, 600);")
            time.sleep(random.uniform(1, 2))
            return driver.page_source
        except Exception as exc:
            log.warning("Driver fetch error (attempt %d): %s", attempt, exc)
            time.sleep(random.uniform(5, 10))
    return None

# ---------------------------------------------------------------------------
# Date parsing
# ---------------------------------------------------------------------------
_MONTH_MAP = {
    "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5,  "jun": 6,
    "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12,
}

def parse_date(raw: str) -> datetime | None:
    if not raw:
        return None
    raw = raw.strip()
    now = datetime.now()

    # Relative: "X hours/minutes ago" → today
    if re.search(r'\b(hour|minute|second)s?\s+ago\b', raw, re.I):
        return now
    # Relative: "yesterday"
    if re.search(r'\byesterday\b', raw, re.I):
        return now - timedelta(days=1)
    # Relative: "X days ago"
    m = re.search(r'(\d+)\s+days?\s+ago', raw, re.I)
    if m:
        return now - timedelta(days=int(m.group(1)))

    # Standard formats
    for fmt in (
        "%B %d, %Y", "%b %d, %Y",
        "%B %d %Y",  "%b %d %Y",
        "%d %B %Y",  "%d %b %Y",
        "%Y-%m-%d",  "%m/%d/%Y", "%d/%m/%Y",
    ):
        try:
            return datetime.strptime(raw, fmt)
        except ValueError:
            pass

    # "Apr 23, 2024" embedded in longer string
    m = re.search(r'([A-Za-z]{3,9})\s+(\d{1,2}),?\s+(\d{4})', raw)
    if m:
        mon = _MONTH_MAP.get(m.group(1)[:3].lower())
        if mon:
            try:
                return datetime(int(m.group(3)), mon, int(m.group(2)))
            except ValueError:
                pass

    # "MM/YYYY" or "Mon YYYY"
    m = re.search(r'([A-Za-z]{3,9})\s+(\d{4})', raw)
    if m:
        mon = _MONTH_MAP.get(m.group(1)[:3].lower())
        if mon:
            return datetime(int(m.group(2)), mon, 1)

    return None

# ---------------------------------------------------------------------------
# Destination detection
# ---------------------------------------------------------------------------
def detect_destinations(title: str) -> list[str]:
    tl = title.lower()
    found = [dest for dest, kws in DEST_KEYWORDS.items() if any(k in tl for k in kws)]
    return found or ["Other"]

# ---------------------------------------------------------------------------
# HTML → topics
# ---------------------------------------------------------------------------
def _extract_int(text: str) -> int:
    m = re.search(r'(\d[\d,]*)', text or "")
    return int(m.group(1).replace(",", "")) if m else 0


def _try_json_embed(html: str) -> list[dict]:
    """TripAdvisor sometimes embeds forum data in JSON within <script> tags."""
    topics = []
    for script in BeautifulSoup(html, "html.parser").find_all("script"):
        content = script.string or ""
        # Look for pageContext / redux state patterns
        for pattern in (
            r'window\.__INIT_STATE__\s*=\s*(\{.*?\});',
            r'"topicList"\s*:\s*(\[.*?\])',
            r'"forumTopics"\s*:\s*(\[.*?\])',
        ):
            m = re.search(pattern, content, re.S)
            if not m:
                continue
            try:
                data = json.loads(m.group(1))
                # Recursively search for objects with "title" + ("replies"|"replyCount")
                def _walk(obj):
                    if isinstance(obj, list):
                        for item in obj:
                            _walk(item)
                    elif isinstance(obj, dict):
                        title = obj.get("title") or obj.get("subject") or ""
                        replies = (obj.get("replies") or obj.get("replyCount")
                                   or obj.get("numReplies") or 0)
                        date_raw = (obj.get("lastPostDate") or obj.get("postDate")
                                    or obj.get("createdDate") or "")
                        if title and len(title) > 8:
                            topics.append({
                                "topic_title":       title,
                                "posting_date_raw":  str(date_raw),
                                "num_comments":      int(replies) if str(replies).isdigit() else 0,
                            })
                        for v in obj.values():
                            if isinstance(v, (dict, list)):
                                _walk(v)
                _walk(data)
                if topics:
                    log.info("JSON embed: extracted %d topics.", len(topics))
                    return topics
            except (json.JSONDecodeError, TypeError, RecursionError):
                pass
    return []


def parse_forum_page(html: str) -> list[dict]:
    """Parse one forum listing page → list of topic dicts."""
    soup = BeautifulSoup(html, "html.parser")
    topics: list[dict] = []

    # ── Strategy 1: ShowTopic anchor links (most reliable cross-version) ──
    seen_titles: set[str] = set()
    for a in soup.find_all("a", href=re.compile(r"ShowTopic", re.I)):
        title = a.get_text(strip=True)
        if not title or len(title) < 6 or title in seen_titles:
            continue
        seen_titles.add(title)

        container = a.find_parent(["tr", "li", "div"])
        date_raw  = ""
        replies   = 0

        if container:
            # Date: look for spans/tds containing month abbreviations or ISO dates
            for el in container.find_all(["span", "td", "div"]):
                txt = el.get_text(strip=True)
                if re.search(r'\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec|\d{4})\b', txt, re.I):
                    # Prefer shorter strings (avoid grabbing full paragraphs)
                    if len(txt) < 30 and not date_raw:
                        date_raw = txt
                        break

            # Reply count: digit-only td/span adjacent to the link's parent,
            # or text matching "N replies"
            for el in container.find_all(["td", "span", "div"]):
                txt = el.get_text(strip=True)
                if re.match(r'^\d+$', txt):
                    replies = int(txt)
                    break
                m = re.search(r'(\d+)\s*(replies?|posts?|comments?)', txt, re.I)
                if m:
                    replies = int(m.group(1))
                    break

        topics.append({
            "topic_title":      title,
            "posting_date_raw": date_raw,
            "num_comments":     replies,
        })

    if topics:
        return topics

    # ── Strategy 2: Structured row selectors ──
    selectors = [
        "div.topic-listing > div",
        "div[class*='topicListing'] > div",
        "div[class*='forum'] tr",
        "table.forum-table tr",
        "ul.forum-list > li",
        ".listItem",
    ]
    for sel in selectors:
        rows = soup.select(sel)
        if not rows:
            continue
        for row in rows:
            a = row.find("a", href=re.compile(r"ShowTopic", re.I))
            if not a:
                continue
            title = a.get_text(strip=True)
            if not title or len(title) < 6:
                continue
            date_raw = ""
            for sel2 in ("span.date", "td.date", ".lastPostDate", "[class*='date']"):
                el = row.select_one(sel2)
                if el:
                    date_raw = el.get_text(strip=True)
                    break
            replies = 0
            for sel2 in ("td.replies", "span.replies", ".replyCount", "[class*='reply']"):
                el = row.select_one(sel2)
                if el:
                    replies = _extract_int(el.get_text())
                    break
            topics.append({
                "topic_title":      title,
                "posting_date_raw": date_raw,
                "num_comments":     replies,
            })
        if topics:
            return topics

    # ── Strategy 3: JSON embed in <script> ──
    return _try_json_embed(html)


# ---------------------------------------------------------------------------
# Pagination
# ---------------------------------------------------------------------------
def next_page_url(html: str, current_url: str, page_num: int) -> str | None:
    """Return URL for the next forum page, or None if we're at the end."""
    soup = BeautifulSoup(html, "html.parser")

    # Explicit "Next" link
    for cand in soup.find_all("a"):
        text  = cand.get_text(strip=True).lower()
        aria  = (cand.get("aria-label") or "").lower()
        if text in ("next", "›", "»", "next page") or "next" in aria:
            href = cand.get("href", "")
            if href:
                return href if href.startswith("http") else BASE_TA + href

    # No "Next" button found — build offset URL manually
    # TripAdvisor forum format: ShowForum-...-Indonesia-o<offset>.html
    # Verify there ARE topics on the current page before continuing
    topic_links = soup.find_all("a", href=re.compile(r"ShowTopic", re.I))
    if len(topic_links) < 3:       # fewer than 3 topics → likely the last page
        return None

    offset = page_num * PAGE_SIZE  # page_num is 1-based after first fetch
    # Insert -o<offset> before the .html suffix (or append if no .html)
    base = re.sub(r'(-o\d+)?(\.html)?$', '', current_url)
    return f"{base}-o{offset}.html"


# ---------------------------------------------------------------------------
# Monthly aggregation (Andariesta & Wasesa 2022)
# ---------------------------------------------------------------------------
def aggregate_monthly(records: list[dict]) -> list[dict]:
    dest_cols = [f"dest_{d.lower().replace(' ', '_')}" for d in DEST_KEYWORDS]
    bucket: dict[tuple, dict] = defaultdict(
        lambda: {"total_posts": 0, "total_comments": 0,
                 **{c: 0 for c in dest_cols}}
    )

    for rec in records:
        dt: datetime | None = rec.get("_dt")
        if not dt:
            continue
        key = (dt.year, dt.month)
        bucket[key]["total_posts"]    += 1
        bucket[key]["total_comments"] += rec.get("num_comments", 0)
        for dest in rec.get("_dests", []):
            if dest != "Other":
                col = f"dest_{dest.lower().replace(' ', '_')}"
                if col in bucket[key]:
                    bucket[key][col] += 1

    rows = []
    for (year, month), vals in sorted(bucket.items()):
        rows.append({
            "year":   year,
            "month":  month,
            "periode": f"{year}-{month:02d}",
            **vals,
        })
    return rows


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
def main():
    log.info("TripAdvisor Indonesia Forum scraper started.")
    log.info("Ref: Andariesta & Wasesa (2022) — JTF DOI: 10.1108/JTF-10-2021-0239")
    log.info("Target: %s", FORUM_URL)

    driver   = _build_driver()
    raw_rows: list[dict] = []
    url      = FORUM_URL
    page_num = 0

    try:
        _warm_up(driver)

        while url and page_num < MAX_PAGES:
            page_num += 1
            log.info("Page %3d -> %s", page_num, url[:90])

            html = fetch(url, driver)
            if html is None:
                log.error("Page %d failed after retries — stopping.", page_num)
                break

            if _is_blocked(html):
                debug_path = os.path.join(RAW_DIR, "ta_forum_blocked_page.html")
                with open(debug_path, "w", encoding="utf-8") as f:
                    f.write(html)
                log.error("Bot-detection CAPTCHA on page %d — saved debug HTML to %s",
                          page_num, debug_path)
                break

            topics = parse_forum_page(html)
            if not topics:
                log.info("No topics on page %d — end of forum.", page_num)
                break

            log.info("  -> %d topics extracted.", len(topics))
            raw_rows.extend(topics)

            time.sleep(random.uniform(*DELAY))
            url = next_page_url(html, url, page_num)

    finally:
        try:
            driver.quit()
        except Exception:
            pass

    if not raw_rows:
        log.error("No topics collected.")
        return

    # ── Enrich records ──────────────────────────────────────────────────────
    enriched: list[dict] = []
    for t in raw_rows:
        dt    = parse_date(t["posting_date_raw"])
        dests = detect_destinations(t["topic_title"])
        enriched.append({
            "topic_title":           t["topic_title"],
            "posting_date_raw":      t["posting_date_raw"],
            "posting_date":          dt.strftime("%Y-%m-%d") if dt else "",
            "num_comments":          t["num_comments"],
            "destination_mentioned": ", ".join(dests),
            "_dt":    dt,
            "_dests": dests,
        })

    # ── Save raw CSV ────────────────────────────────────────────────────────
    df_raw = pd.DataFrame([
        {k: v for k, v in r.items() if not k.startswith("_")}
        for r in enriched
    ])
    df_raw.drop_duplicates(subset=["topic_title"], keep="first", inplace=True)
    df_raw.to_csv(OUT_RAW, index=False, encoding="utf-8-sig")
    log.info("Raw saved: %d topics -> %s", len(df_raw), OUT_RAW)

    deduped_titles  = set(df_raw["topic_title"])
    enriched_dedup  = [r for r in enriched if r["topic_title"] in deduped_titles]

    # ── Monthly aggregation ─────────────────────────────────────────────────
    monthly_rows = aggregate_monthly(enriched_dedup)
    df_agg = pd.DataFrame(monthly_rows)
    df_agg.to_csv(OUT_AGG, index=False, encoding="utf-8-sig")
    log.info("Monthly aggregation saved: %d months -> %s", len(df_agg), OUT_AGG)

    # ── Summary ─────────────────────────────────────────────────────────────
    print("\n" + "=" * 60)
    print("TripAdvisor Indonesia Forum — Scraping Complete")
    print("=" * 60)
    print(f"Pages scraped          : {page_num}")
    print(f"Raw topics collected   : {len(raw_rows)}")
    print(f"Unique topics (deduped): {len(df_raw)}")
    dated = df_raw[df_raw["posting_date"] != ""]
    if not dated.empty:
        print(f"Date range             : {dated['posting_date'].min()} -> {dated['posting_date'].max()}")
    print(f"\nDestination mentions (from topic titles):")
    dest_counts: dict[str, int] = {}
    for r in enriched_dedup:
        for d in r["_dests"]:
            dest_counts[d] = dest_counts.get(d, 0) + 1
    for dest, cnt in sorted(dest_counts.items(), key=lambda x: -x[1]):
        bar = "#" * min(cnt // max(1, max(dest_counts.values()) // 20), 20)
        print(f"  {dest:<18} {cnt:>5}  {bar}")
    print(f"\nMonthly data           : {len(monthly_rows)} periods")
    if monthly_rows:
        print(f"Period span            : {monthly_rows[0]['periode']} -> {monthly_rows[-1]['periode']}")
    print(f"\nOutput files:")
    print(f"  Raw     : {OUT_RAW}")
    print(f"  Monthly : {OUT_AGG}")
    print("=" * 60)


if __name__ == "__main__":
    main()
