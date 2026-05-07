"""
TripAdvisor review scraper — Selenium + BeautifulSoup
Smart Tourism Dashboard (Indonesia)

Uses headless Chrome to bypass TripAdvisor's bot-detection (403s on plain requests).
"""

import os
import re
import csv
import time
import random
import logging
from datetime import datetime

from selenium import webdriver
from selenium.webdriver.chrome.service import Service
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.common.by import By
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from selenium.common.exceptions import TimeoutException, WebDriverException
from webdriver_manager.chrome import ChromeDriverManager
from fake_useragent import UserAgent
from bs4 import BeautifulSoup
from tqdm import tqdm

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR  = os.path.join(BASE_DIR, "data", "raw")
LOG_FILE = os.path.join(BASE_DIR, "scraping.log")
OUT_CSV  = os.path.join(RAW_DIR, "tripadvisor_reviews.csv")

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
BASE_URL    = "https://www.tripadvisor.com"
MIN_REVIEWS = 200
PAGE_SIZE   = 10
DELAY       = (3.0, 6.0)
PAGE_LOAD_TIMEOUT = 25   # seconds

DESTINATIONS = [
    {
        "name":         "Canggu Bali",
        "query":        "Canggu Bali tourism attractions",
        "fallback_url": "https://www.tripadvisor.com/Tourism-g11737454-Canggu_Canggu_District_Bali-Vacations.html",
    },
    {
        "name":         "Ubud Bali",
        "query":        "Ubud Bali tourism attractions",
        "fallback_url": "https://www.tripadvisor.com/Tourism-g297701-Ubud_Bali-Vacations.html",
    },
    {
        "name":         "Labuan Bajo",
        "query":        "Labuan Bajo Flores tourism",
        "fallback_url": "https://www.tripadvisor.com/Tourism-g1145441-Labuan_Bajo_West_Manggarai_Regency_East_Nusa_Tenggara-Vacations.html",
    },
    {
        "name":         "Mandalika Lombok",
        "query":        "Mandalika Lombok tourism",
        "fallback_url": "https://www.tripadvisor.com/Tourism-g294254-Lombok_West_Nusa_Tenggara-Vacations.html",
    },
    {
        "name":         "Danau Toba",
        "query":        "Danau Toba Lake Sumatra tourism",
        "fallback_url": "https://www.tripadvisor.com/Tourism-g660631-Lake_Toba_North_Sumatra-Vacations.html",
    },
    {
        "name":         "Likupang",
        "query":        "Likupang North Sulawesi tourism",
        "fallback_url": "https://www.tripadvisor.com/Tourism-g294229-North_Sulawesi-Vacations.html",
    },
]

CSV_FIELDS = [
    "destination_name", "rating", "review_title", "review_text",
    "review_date", "reviewer_country", "trip_type", "scraped_at",
]

# ---------------------------------------------------------------------------
# WebDriver factory
# ---------------------------------------------------------------------------
_ua = UserAgent()

def build_driver() -> webdriver.Chrome:
    opts = Options()
    opts.add_argument("--headless=new")
    opts.add_argument("--no-sandbox")
    opts.add_argument("--disable-dev-shm-usage")
    opts.add_argument("--disable-blink-features=AutomationControlled")
    opts.add_argument(f"--user-agent={_ua.random}")
    opts.add_argument("--window-size=1920,1080")
    opts.add_argument("--lang=en-US")
    opts.add_experimental_option("excludeSwitches", ["enable-automation"])
    opts.add_experimental_option("useAutomationExtension", False)

    service = Service(ChromeDriverManager().install())
    driver  = webdriver.Chrome(service=service, options=opts)

    # Mask webdriver flag
    driver.execute_cdp_cmd(
        "Page.addScriptToEvaluateOnNewDocument",
        {"source": "Object.defineProperty(navigator,'webdriver',{get:()=>undefined})"},
    )
    driver.set_page_load_timeout(PAGE_LOAD_TIMEOUT)
    return driver


def rand_sleep(lo: float = DELAY[0], hi: float = DELAY[1]):
    time.sleep(random.uniform(lo, hi))


# ---------------------------------------------------------------------------
# TripAdvisor navigation
# ---------------------------------------------------------------------------
def _extract_attraction_link(soup: BeautifulSoup) -> str | None:
    """Return first matching attraction/hotel/tourism page href from parsed HTML."""
    for a in soup.find_all("a", href=True):
        href = a["href"]
        if re.search(r"/(Attraction_Review|Tourism|Hotel_Review)-", href):
            full = href.split("?")[0].split("#")[0]
            return full if full.startswith("http") else BASE_URL + full
    for a in soup.find_all("a", href=True):
        href = a["href"]
        if href.startswith("/") and "-Reviews-" in href:
            return BASE_URL + href.split("?")[0].split("#")[0]
    return None


def search_attraction_url(driver: webdriver.Chrome, query: str) -> str | None:
    """Use TripAdvisor search to find the attraction/hotel review page URL."""
    search_url = f"{BASE_URL}/Search?q={query.replace(' ', '+')}"
    try:
        driver.get(search_url)
        # Wait for body first, then give JS time to render results
        WebDriverWait(driver, PAGE_LOAD_TIMEOUT).until(
            EC.presence_of_element_located((By.TAG_NAME, "body"))
        )
        # Try up to 3 times with increasing waits for JS result links to appear
        for wait_secs in (3, 5, 8):
            rand_sleep(wait_secs, wait_secs + 1)
            soup = BeautifulSoup(driver.page_source, "html.parser")
            url  = _extract_attraction_link(soup)
            if url:
                log.info("Found attraction page: %s", url)
                return url
    except TimeoutException:
        log.warning("Page load timeout for search: %s", query)

    log.warning("Search yielded no attraction link for: %s", query)
    return None


def resolve_attraction_url(driver: webdriver.Chrome, dest: dict) -> str | None:
    """
    Try search first; if that fails, load the fallback Tourism page and
    look for a specific attraction/hotel review link on that page.
    """
    url = search_attraction_url(driver, dest["query"])
    if url:
        return url

    fallback = dest.get("fallback_url")
    if not fallback:
        return None

    log.info("Trying fallback Tourism page: %s", fallback)
    try:
        driver.get(fallback)
        WebDriverWait(driver, PAGE_LOAD_TIMEOUT).until(
            EC.presence_of_element_located((By.TAG_NAME, "body"))
        )
        for wait_secs in (3, 5):
            rand_sleep(wait_secs, wait_secs + 2)
            soup = BeautifulSoup(driver.page_source, "html.parser")

            # Look for a hotel/attraction review page linked from the Tourism page
            for a in soup.find_all("a", href=True):
                href = a["href"]
                if re.search(r"/(Hotel_Review|Attraction_Review)-", href):
                    full = href.split("?")[0].split("#")[0]
                    full = full if full.startswith("http") else BASE_URL + full
                    log.info("Found review page via fallback: %s", full)
                    return full

        # If no specific review page found, use the Tourism page itself
        # (review parsing will still work if it contains embedded reviews)
        log.info("Using Tourism page directly: %s", fallback)
        return fallback

    except TimeoutException:
        log.warning("Timeout loading fallback page: %s", fallback)
        return None


def build_page_url(base_url: str, offset: int) -> str:
    """Inject -orN- pagination token into TripAdvisor URL."""
    if offset == 0:
        return base_url
    return re.sub(
        r"(-Reviews-)(.+\.html)",
        lambda m: f"{m.group(1)}or{offset}-{m.group(2)}",
        base_url,
    )


# ---------------------------------------------------------------------------
# Review parsers
# ---------------------------------------------------------------------------
def parse_rating(container) -> int:
    for title_tag in container.find_all("title"):
        m = re.search(r"(\d)\s+of\s+5", title_tag.text, re.I)
        if m:
            return int(m.group(1))
    for tag in container.find_all(class_=re.compile(r"bubble_(\d0)")):
        for cls in tag.get("class", []):
            m = re.search(r"bubble_(\d)0", cls)
            if m:
                return int(m.group(1))
    for tag in container.find_all(attrs={"aria-label": True}):
        m = re.search(r"(\d)\s+of\s+5", tag["aria-label"], re.I)
        if m:
            return int(m.group(1))
    # 2024 layout: svg title with rating
    for tag in container.find_all("svg"):
        for t in tag.find_all("title"):
            m = re.search(r"(\d(?:\.\d)?)\s*(?:of\s*5)?", t.text)
            if m:
                try:
                    v = float(m.group(1))
                    if 1.0 <= v <= 5.0:
                        return round(v)
                except ValueError:
                    pass
    return 0


def parse_review_text(container) -> tuple[str, str]:
    title = ""
    body  = ""

    for sel in ["a.noQuotes", "span[data-automation='reviewTitle']",
                "div.quote a", "span.noQuotes", "div[data-test-target='review-title'] span"]:
        tag = container.select_one(sel)
        if tag:
            title = tag.get_text(strip=True)
            break

    for sel in [
        "p.partial_entry",
        "span[data-automation='reviewText']",
        "div.entry p",
        "q.IRsGHoPm",
        "span.yCeTE",
        "div[class*='reviewText']",
        "span[data-test-target='review-text']",
        "div[data-test-target='review-body'] span",
    ]:
        tag = container.select_one(sel)
        if tag:
            body = tag.get_text(separator=" ", strip=True)
            body = re.sub(r"\s*(\.{3}|…)\s*(More|Selengkapnya)\s*$", "", body).strip()
            break

    return title, body


def parse_date(container) -> str:
    for pattern in [
        r"Date of experience[:\s]+(.+)",
        r"Reviewed\s+(.+)",
        r"Tanggal pengalaman[:\s]+(.+)",
    ]:
        m = re.search(pattern, container.get_text(" "), re.I)
        if m:
            return m.group(1).strip()[:30]

    for sel in ["span.ratingDate", "span[data-automation='reviewDate']",
                "div.prw_rup span[title]",
                "span[data-test-target='review-date']"]:
        tag = container.select_one(sel)
        if tag:
            return (tag.get("title") or tag.get_text(strip=True))[:30]
    return ""


def parse_reviewer_country(container) -> str:
    for sel in [
        "span.default span.userLocation",
        "span[class*='userLocation']",
        "div.memberOverlayLink span",
        "span[data-automation='reviewerLocation']",
        "span[data-test-target='reviewer-location']",
    ]:
        tag = container.select_one(sel)
        if tag:
            return tag.get_text(strip=True)
    return ""


def parse_trip_type(container) -> str:
    tag = container.find(string=re.compile(r"Trip type|Jenis perjalanan", re.I))
    if tag and tag.parent:
        return tag.parent.get_text(strip=True).replace("Trip type:", "").strip()[:50]
    return ""


def extract_reviews_from_page(soup: BeautifulSoup, destination_name: str) -> list[dict]:
    containers = (
        soup.select("div[data-reviewid]")
        or soup.select("div.review-container")
        or soup.select("div._c")
        or soup.select("div.listContainer div.listing")
        or soup.find_all("div", attrs={"data-automation": "reviewCard"})
    )

    records = []
    for c in containers:
        title, body = parse_review_text(c)
        if not body:
            continue
        records.append({
            "destination_name": destination_name,
            "rating":           parse_rating(c),
            "review_title":     title,
            "review_text":      body,
            "review_date":      parse_date(c),
            "reviewer_country": parse_reviewer_country(c),
            "trip_type":        parse_trip_type(c),
            "scraped_at":       datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S"),
        })
    return records


# ---------------------------------------------------------------------------
# CSV helpers
# ---------------------------------------------------------------------------
def init_csv(path: str):
    if not os.path.exists(path):
        with open(path, "w", newline="", encoding="utf-8-sig") as f:
            csv.DictWriter(f, fieldnames=CSV_FIELDS).writeheader()


def append_csv(records: list[dict], path: str):
    with open(path, "a", newline="", encoding="utf-8-sig") as f:
        csv.DictWriter(f, fieldnames=CSV_FIELDS, extrasaction="ignore").writerows(records)


def count_existing(path: str, destination: str) -> int:
    if not os.path.exists(path):
        return 0
    count = 0
    with open(path, encoding="utf-8-sig") as f:
        for row in csv.DictReader(f):
            if row.get("destination_name") == destination:
                count += 1
    return count


# ---------------------------------------------------------------------------
# Per-destination scraper
# ---------------------------------------------------------------------------
def scrape_destination(driver: webdriver.Chrome, dest: dict) -> int:
    name  = dest["name"]
    query = dest["query"]
    log.info("=== Scraping TripAdvisor: %s ===", name)

    already = count_existing(OUT_CSV, name)
    if already >= MIN_REVIEWS:
        log.info("Already have %d reviews for %s — skipping.", already, name)
        return already

    attraction_url = resolve_attraction_url(driver, dest)
    if not attraction_url:
        log.error("Could not find TripAdvisor page for '%s'. Skipping.", name)
        return 0

    rand_sleep()

    collected   = already
    offset      = already
    seen_texts  = set()
    total_saved = 0

    with tqdm(total=MIN_REVIEWS, initial=already,
              desc=f"  {name}", unit="review", leave=False) as pbar:

        while collected < MIN_REVIEWS:
            page_url = build_page_url(attraction_url, offset)
            log.info("Fetching offset=%d: %s", offset, page_url)

            try:
                driver.get(page_url)
                WebDriverWait(driver, PAGE_LOAD_TIMEOUT).until(
                    EC.presence_of_element_located((By.TAG_NAME, "body"))
                )
                rand_sleep(2, 4)
            except TimeoutException:
                log.warning("Timeout loading page at offset %d for %s.", offset, name)
                break
            except WebDriverException as exc:
                log.error("WebDriver error at offset %d: %s", offset, exc)
                break

            soup    = BeautifulSoup(driver.page_source, "html.parser")
            records = extract_reviews_from_page(soup, name)

            new_records = []
            for r in records:
                key = r["review_text"][:120]
                if key not in seen_texts:
                    seen_texts.add(key)
                    new_records.append(r)

            if not new_records:
                log.info("No new reviews at offset %d — end of results.", offset)
                break

            append_csv(new_records, OUT_CSV)
            collected   += len(new_records)
            total_saved += len(new_records)
            pbar.update(len(new_records))
            log.info("  %s: +%d reviews (total %d)", name, len(new_records), collected)

            offset += PAGE_SIZE
            rand_sleep()

    log.info("Finished %s — %d reviews saved this run.", name, total_saved)
    return collected


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
def main():
    log.info("TripAdvisor scraper (Selenium) started.")
    log.info("Output: %s", OUT_CSV)
    init_csv(OUT_CSV)

    driver  = build_driver()
    summary = {}

    try:
        for dest in DESTINATIONS:
            name = dest["name"]
            try:
                total = scrape_destination(driver, dest)
                summary[name] = total
            except Exception as exc:
                log.exception("Unexpected error for '%s': %s", name, exc)
                summary[name] = -1
            rand_sleep(*DELAY)
    finally:
        driver.quit()
        log.info("WebDriver closed.")

    # Summary
    print("\n" + "=" * 55)
    print("  TRIPADVISOR SCRAPING - SUMMARY")
    print("=" * 55)
    print(f"  {'Destination':<28} {'Reviews':>8}  {'Status'}")
    print("  " + "-" * 50)
    for name, count in summary.items():
        status = "OK" if count >= MIN_REVIEWS else ("PARTIAL" if count > 0 else "FAILED")
        print(f"  {name:<28} {count:>8}  {status}")
    print("=" * 55)
    print(f"\n  Output: {OUT_CSV}")

    log.info("TripAdvisor scraper finished. Summary: %s", summary)


if __name__ == "__main__":
    main()
