"""
TripAdvisor Reviews Scraper - requests + BeautifulSoup
No API key required. Uses proper rotation and delays.

Install: pip install requests beautifulsoup4 lxml fake-useragent
"""

import csv
import random
import re
import time
from datetime import datetime
from pathlib import Path

import requests
from bs4 import BeautifulSoup

# ---------------------------------------------------------------------------
# TripAdvisor attraction IDs for each destination
# Find these from tripadvisor.com: search destination → copy URL ID
# ---------------------------------------------------------------------------
DESTINATIONS = {
    "Labuan Bajo": [
        "g1028834",   # Labuan Bajo
        "g946528",    # Komodo National Park
    ],
    "Ubud Bali": [
        "g297701",    # Ubud
        "g4429466",   # Tegallalang Rice Terraces
    ],
    "Canggu Bali": [
        "g8561263",   # Canggu
        "g946528",    # Canggu beach area
    ],
    "Mandalika Lombok": [
        "g297712",    # Lombok
        "g946535",    # Kuta Lombok
    ],
    "Danau Toba": [
        "g297720",    # Lake Toba
        "g297719",    # Samosir Island
    ],
    "Likupang": [
        "g297717",    # North Sulawesi / Manado area
    ],
}

# Use attraction review pages
BASE_URL = "https://www.tripadvisor.com"

TARGET_PER_DEST = 100
OUTPUT_FILE     = Path("data/raw/tripadvisor_reviews.csv")

HEADERS = ["destination_name","rating","review_title","review_text",
           "review_date","reviewer_country","trip_type","scraped_at"]

USER_AGENTS = [
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36",
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:132.0) Gecko/20100101 Firefox/132.0",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_6_1) AppleWebKit/605.1.15 "
    "(KHTML, like Gecko) Version/18.0 Safari/605.1.15",
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/129.0.0.0 Safari/537.36 Edg/129.0.0.0",
]


def get_headers():
    return {
        "User-Agent": random.choice(USER_AGENTS),
        "Accept-Language": "en-US,en;q=0.9,id;q=0.8",
        "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
        "Accept-Encoding": "gzip, deflate, br",
        "Connection": "keep-alive",
        "Referer": "https://www.tripadvisor.com/",
    }


def get_session():
    s = requests.Session()
    s.headers.update(get_headers())
    return s


def parse_reviews_from_html(html, destination_name):
    """Parse review cards from TripAdvisor HTML."""
    soup        = BeautifulSoup(html, "lxml")
    reviews     = []
    scraped_at  = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    # Review containers — TripAdvisor changes classes frequently
    containers = (
        soup.select("div[data-reviewid]") or
        soup.select("div.review-container") or
        soup.select("div._c")
    )

    for card in containers:
        try:
            # Rating
            rating_el = (card.select_one("svg[aria-label]") or
                         card.select_one("span.ui_bubble_rating") or
                         card.select_one("[class*='bubble_']"))
            rating = 0
            if rating_el:
                aria = rating_el.get("aria-label","")
                m = re.search(r"(\d)", aria)
                if m:
                    rating = int(m.group(1))
                cls = " ".join(rating_el.get("class",[]))
                m = re.search(r"bubble_(\d)0", cls)
                if m:
                    rating = int(m.group(1))

            # Title
            title_el = (card.select_one("a.title span") or
                        card.select_one("span.noQuotes") or
                        card.select_one("div.quote span"))
            title = title_el.get_text(strip=True) if title_el else ""

            # Review text
            text_el = (card.select_one("div.partial_entry") or
                       card.select_one("p.partial_entry") or
                       card.select_one("div.entry span") or
                       card.select_one("q.XllAv span"))
            text = text_el.get_text(strip=True) if text_el else ""
            if not text and not title:
                continue

            # Date
            date_el = (card.select_one("span.ratingDate") or
                       card.select_one("span[class*='date']") or
                       card.select_one("div.prw_rup"))
            date_str = ""
            if date_el:
                date_str = date_el.get("title","") or date_el.get_text(strip=True)

            # Country
            country_el = card.select_one("span.userLocation") or \
                         card.select_one("div[class*='locInfo']")
            country = country_el.get_text(strip=True) if country_el else ""

            # Trip type
            trip_el = card.select_one("span.trip_type") or \
                      card.select_one("span[class*='tripType']")
            trip_type = trip_el.get_text(strip=True) if trip_el else ""

            reviews.append({
                "destination_name": destination_name,
                "rating":           rating,
                "review_title":     title,
                "review_text":      text.replace("\n"," "),
                "review_date":      date_str,
                "reviewer_country": country,
                "trip_type":        trip_type,
                "scraped_at":       scraped_at,
            })
        except Exception:
            continue

    return reviews


def scrape_attraction(session, dest_name, geo_id, n_pages=4):
    """Scrape reviews for a specific TripAdvisor geo/attraction ID."""
    reviews = []
    page_size = 10  # TripAdvisor shows 10 reviews per page

    # Build URL for attraction reviews
    # Format: /Attraction_Review-g{geo_id}-Reviews-{attraction}-Destination.html
    # Or just geo page: /Tourism-g{geo_id}-Destination.html
    url_base = f"{BASE_URL}/Tourism-{geo_id}-Attractions.html"

    for page_num in range(n_pages):
        offset = page_num * page_size
        if page_num == 0:
            url = url_base
        else:
            # TripAdvisor pagination: -oa{offset}
            url = url_base.replace(".html", f"-oa{offset}.html")

        print(f"    Fetching page {page_num+1}: {url[:80]}...")
        try:
            time.sleep(random.uniform(2.5, 5.0))
            resp = session.get(url, timeout=20)
            if resp.status_code == 200:
                page_reviews = parse_reviews_from_html(resp.text, dest_name)
                reviews.extend(page_reviews)
                print(f"    Found {len(page_reviews)} reviews on page {page_num+1}")
                if len(page_reviews) == 0:
                    break
            elif resp.status_code == 403:
                print(f"    BLOCKED (403) — wait and retry")
                time.sleep(random.uniform(30, 60))
                break
            else:
                print(f"    HTTP {resp.status_code}")
                break
        except requests.exceptions.RequestException as e:
            print(f"    Request failed: {e}")
            break

    return reviews


def main():
    OUTPUT_FILE.parent.mkdir(parents=True, exist_ok=True)

    file_exists = OUTPUT_FILE.exists() and OUTPUT_FILE.stat().st_size > 100
    f_out   = open(OUTPUT_FILE, "a", newline="", encoding="utf-8")
    writer  = csv.DictWriter(f_out, fieldnames=HEADERS)
    if not file_exists:
        writer.writeheader()

    session = get_session()

    print("="*60)
    print("TripAdvisor Reviews Scraper")
    print(f"Target: {TARGET_PER_DEST} reviews per destination")
    print("="*60)

    total_scraped = 0
    for dest_name, geo_ids in DESTINATIONS.items():
        print(f"\n[{dest_name}]")
        dest_total = 0

        for geo_id in geo_ids:
            if dest_total >= TARGET_PER_DEST:
                break
            n_pages = max(2, (TARGET_PER_DEST - dest_total) // 10 + 1)
            reviews = scrape_attraction(session, dest_name, geo_id, n_pages=n_pages)
            for r in reviews:
                writer.writerow(r)
            f_out.flush()
            dest_total  += len(reviews)
            total_scraped += len(reviews)
            print(f"  {geo_id}: {len(reviews)} reviews")

            # Rotate user-agent between geo IDs
            session.headers["User-Agent"] = random.choice(USER_AGENTS)
            time.sleep(random.uniform(8, 15))

        print(f"  Total {dest_name}: {dest_total}")

    f_out.close()
    print("\n" + "="*60)
    print(f"Selesai! Total scraped: {total_scraped}")
    print(f"Output: {OUTPUT_FILE}")
    print("="*60)


if __name__ == "__main__":
    main()
