import os
import time
import random
import logging
import pandas as pd
from datetime import datetime
from langdetect import detect, LangDetectException

import undetected_chromedriver as uc
from selenium.webdriver.common.by import By
from selenium.webdriver.common.keys import Keys
from selenium.webdriver.common.action_chains import ActionChains
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from selenium.common.exceptions import (
    TimeoutException, NoSuchElementException, StaleElementReferenceException
)

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR  = os.path.join(BASE_DIR, "data", "raw")
LOG_FILE = os.path.join(BASE_DIR, "scraping.log")
OUT_CSV  = os.path.join(RAW_DIR, "gmaps_reviews.csv")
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
# Config — Mandalika listed first for quick test run
# ---------------------------------------------------------------------------
DESTINATIONS = [
    {
        "name": "Mandalika Lombok",
        "url":  "https://www.google.com/maps/place/Pantai+Kuta+Lombok/@-8.8947518,116.2831703,15z/data=!4m6!3m5!1s0x2dcda9d5c27174e5:0x7189bdd6dc8af5b!8m2!3d-8.8947518!4d116.2831703!16s%2Fg%2F122jkpp4",
    },
    {
        "name":  "Canggu Bali",
        "query": "Finns Beach Club Canggu Bali",
    },
    {
        "name":  "Ubud Bali",
        "query": "Tegalalang Rice Terrace Ubud Bali",
    },
    {
        "name": "Labuan Bajo",
        "url":  "https://www.google.com/maps/place/Komodo+National+Park/@-8.527716,119.4833198,14z/data=!4m6!3m5!1s0x2db4f8f329ac91b9:0xb1a1078870e0d162!8m2!3d-8.527716!4d119.4833198!16zL20vMDJ6cGhm",
    },
    # Danau Toba — multiple sources combined until 200 total
    {"name": "Danau Toba", "query": "Huta Siallagan Ambarita Samosir Island"},
    {"name": "Danau Toba", "query": "Museum Batak TB Silalahi Balige"},
    {"name": "Danau Toba", "query": "Pantai Pasir Putih Parbaba Samosir"},
    # Likupang — Bunaken marine park area, multiple sources
    {"name": "Likupang", "query": "Two Fish Divers Bunaken Manado"},
    {"name": "Likupang", "query": "Arto Moro Bunaken Manado Sulawesi"},
    {"name": "Likupang", "query": "Bunaken Island Manado Sulawesi"},
]

MIN_REVIEWS      = 200   # per pass (positive pass)
NEG_TARGET       = 80    # target ulasan negatif (1-3 bintang) per destinasi
SCROLL_PAUSE     = (2.5, 4.5)
MAX_NO_CHANGE    = 12       # consecutive no-new-card scrolls before giving up
CHECKPOINT_EVERY = 100      # save to CSV every N new reviews
PROGRESS_EVERY   = 50       # print progress every N reviews
MAX_RETRIES      = 3        # per-destination retry attempts
WAIT_TIMEOUT     = 25


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def rand_sleep(lo: float = 2.0, hi: float = 4.0):
    time.sleep(random.uniform(lo, hi))


def detect_language(text: str) -> str:
    if not text or len(text.strip()) < 10:
        return "unknown"
    try:
        return detect(text)
    except LangDetectException:
        return "unknown"


def build_driver() -> uc.Chrome:
    opts = uc.ChromeOptions()
    opts.add_argument("--window-size=1280,900")
    opts.add_argument("--lang=en-US")
    opts.add_argument("--no-sandbox")
    opts.add_argument("--disable-dev-shm-usage")
    driver = uc.Chrome(options=opts, version_main=147)
    return driver


def dismiss_consent(driver: uc.Chrome):
    try:
        btn = WebDriverWait(driver, 5).until(
            EC.element_to_be_clickable((By.XPATH,
                "//button[.//span[contains(text(),'Accept all')] or "
                ".//span[contains(text(),'Reject all')] or "
                ".//span[contains(text(),'Setuju')] or "
                "contains(@aria-label,'Accept')]"
            ))
        )
        driver.execute_script("arguments[0].click();", btn)
        time.sleep(1.5)
        log.info("Dismissed consent dialog.")
    except TimeoutException:
        pass


def save_reviews(records: list[dict], path: str):
    if not records:
        return
    df_new = pd.DataFrame(records)
    n_unique_ids = df_new["review_id"].nunique() if "review_id" in df_new.columns else 0
    log.info("save_reviews: %d records, %d unique review_ids incoming.", len(records), n_unique_ids)
    if os.path.exists(path):
        df_existing = pd.read_csv(path, encoding="utf-8-sig")
        df_combined = pd.concat([df_existing, df_new], ignore_index=True)
        # Prefer review_id dedup (stable Google Maps ID); fall back to name+text
        if "review_id" in df_combined.columns and df_combined["review_id"].notna().any():
            df_combined.drop_duplicates(
                subset=["destination_name", "review_id"], keep="first", inplace=True
            )
        else:
            df_combined.drop_duplicates(
                subset=["destination_name", "reviewer_name", "review_text"],
                keep="first", inplace=True,
            )
    else:
        df_combined = df_new

    # Retry up to 3 times — handles file locked in Excel
    for attempt in range(3):
        try:
            df_combined.to_csv(path, index=False, encoding="utf-8-sig")
            log.info("Saved %d records → %s (total rows: %d)",
                     len(df_new), path, len(df_combined))
            return
        except PermissionError:
            backup = path.replace(".csv", f"_backup{attempt+1}.csv")
            log.warning("Permission denied on %s (attempt %d) — trying %s", path, attempt+1, backup)
            try:
                df_combined.to_csv(backup, index=False, encoding="utf-8-sig")
                log.info("Saved to backup: %s", backup)
                return
            except Exception:
                time.sleep(2)
    log.error("Could not save reviews after 3 attempts — data may be lost!")


# ---------------------------------------------------------------------------
# Review parsing
# ---------------------------------------------------------------------------
def expand_review(driver: uc.Chrome, review_el):
    try:
        btn = review_el.find_element(By.CSS_SELECTOR, "button.w8nwRe")
        driver.execute_script("arguments[0].click();", btn)
        time.sleep(0.4)
    except NoSuchElementException:
        pass


def parse_review(driver: uc.Chrome, review_el, destination_name: str) -> dict | None:
    try:
        # Unique review ID from the data attribute — use as dedup key
        review_id = review_el.get_attribute("data-review-id") or ""

        expand_review(driver, review_el)

        # Reviewer name — try multiple selectors in case class changes
        name = ""
        for sel in ["div.d4r55", "div[class*='fontBodySmall']", "a.al6Kxe"]:
            try:
                candidate = review_el.find_element(By.CSS_SELECTOR, sel).text.strip()
                if candidate:
                    name = candidate
                    break
            except NoSuchElementException:
                continue
        if not name:
            name = "Unknown"

        # Rating — span.kvMYJc aria-label
        rating = 0
        try:
            rating_span = review_el.find_element(By.CSS_SELECTOR, "span.kvMYJc")
            label = rating_span.get_attribute("aria-label") or ""
            for token in label.split():
                if token.isdigit():
                    rating = int(token)
                    break
        except NoSuchElementException:
            pass

        # Review text — try multiple selectors
        text = ""
        for sel in ["span.wiI7pd", "span[class*='review']", "div[data-expandable-section]"]:
            try:
                candidate = review_el.find_element(By.CSS_SELECTOR, sel).text.strip()
                if candidate:
                    text = candidate
                    break
            except NoSuchElementException:
                continue

        # Date
        date_str = ""
        for sel in ["span.rsqaWe", "span[class*='date']"]:
            try:
                candidate = review_el.find_element(By.CSS_SELECTOR, sel).text.strip()
                if candidate:
                    date_str = candidate
                    break
            except NoSuchElementException:
                continue

        return {
            "destination_name": destination_name,
            "review_id":        review_id,
            "reviewer_name":    name,
            "rating":           rating,
            "review_text":      text,
            "review_date":      date_str,
            "review_language":  detect_language(text),
            "scraped_at":       datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S"),
        }
    except StaleElementReferenceException:
        return None


# ---------------------------------------------------------------------------
# Reviews tab navigation
# ---------------------------------------------------------------------------
def click_reviews_tab(driver: uc.Chrome):
    # Wait for place tabs to render
    try:
        WebDriverWait(driver, WAIT_TIMEOUT).until(
            EC.presence_of_element_located((By.CSS_SELECTOR, "button[data-tab-index]"))
        )
        time.sleep(2)
    except TimeoutException:
        time.sleep(3)

    # JS substring scan across all tab buttons
    clicked = driver.execute_script("""
        var tabs = document.querySelectorAll('button[data-tab-index]');
        for (var i = 0; i < tabs.length; i++) {
            var txt  = (tabs[i].textContent || '').toLowerCase();
            var aria = (tabs[i].getAttribute('aria-label') || '').toLowerCase();
            var matchReview = txt.indexOf('ulasan') !== -1 || txt.indexOf('review') !== -1 ||
                              aria.indexOf('ulasan') !== -1 || aria.indexOf('review') !== -1;
            var notWrite = aria.indexOf('tulis') === -1 && aria.indexOf('write') === -1 &&
                           txt.indexOf('tulis') === -1;
            if (matchReview && notWrite) {
                tabs[i].scrollIntoView(true);
                tabs[i].click();
                return (tabs[i].textContent || tabs[i].getAttribute('aria-label') || '').trim().slice(0,50);
            }
        }
        return null;
    """)
    if clicked:
        rand_sleep(2, 3)
        log.info("Clicked Reviews tab: %r", clicked)
        return True

    # Fallback: "Lihat semua ulasan" / "See all reviews"
    fallback = driver.execute_script("""
        var WORDS = ['semua ulasan', 'all reviews', 'see all', 'lihat semua'];
        var all = document.querySelectorAll('button, a, [role="button"]');
        for (var i = 0; i < all.length; i++) {
            var t = (all[i].textContent || '').toLowerCase();
            for (var j = 0; j < WORDS.length; j++) {
                if (t.indexOf(WORDS[j]) !== -1) {
                    all[i].scrollIntoView(true);
                    all[i].click();
                    return t.trim().slice(0, 50);
                }
            }
        }
        return null;
    """)
    if fallback:
        rand_sleep(2, 3)
        log.info("Clicked 'see all reviews' fallback: %r", fallback)
        return True

    log.warning("Reviews tab not found — proceeding as-is.")
    return False


def sort_reviews_by_lowest(driver: uc.Chrome) -> bool:
    """
    Multiple strategies to reach lowest-rated reviews:
    1. data-value direct click (ratingLow)
    2. Sort button → text scan for 'terendah'/'lowest'
    3. Star rating filter bar (click 1★ / 2★ row)
    """
    rand_sleep(1, 2)

    # ── Strategy 1: direct data-value attribute ─────────────────────────────
    result = driver.execute_script("""
        for (var el of document.querySelectorAll('[data-value]')) {
            var v = (el.getAttribute('data-value') || '').toLowerCase();
            if (v.includes('ratinglow') || v.includes('rating_low') || v === 'low') {
                el.scrollIntoView(true); el.click(); return 'data-value: ' + v;
            }
        }
        return null;
    """)
    if result:
        rand_sleep(2.5, 4)
        log.info("Sorted by lowest (direct data-value): %r", result)
        return True

    # ── Strategy 2: open sort dropdown → full text scan ────────────────────
    sort_clicked = driver.execute_script("""
        var ARIA = ['sort reviews','urutkan ulasan','sort','urutkan','trier','sortieren'];
        // Scan by aria-label exact/partial match
        for (var btn of document.querySelectorAll('button,[role="button"]')) {
            var a = (btn.getAttribute('aria-label') || '').toLowerCase().trim();
            var t = (btn.textContent || '').toLowerCase().trim();
            for (var s of ARIA) {
                if ((a === s || t === s || a.startsWith(s)) && btn.offsetParent) {
                    btn.scrollIntoView(true); btn.click(); return 'aria/text: ' + (a||t);
                }
            }
        }
        // Try class-based selectors
        for (var sel of ['button.g88MCb','button[jsaction*="sort"]',
                         'button[jsaction*="Sort"]','button[data-sort-id]']) {
            var el = document.querySelector(sel);
            if (el && el.offsetParent) { el.click(); return sel; }
        }
        return null;
    """)

    if sort_clicked:
        rand_sleep(1.5, 2.5)
        # Scan every visible text node for "terendah" / "lowest"
        low_opt = driver.execute_script("""
            var LOW = ['terendah','lowest','low rating','rating rendah','paling rendah',
                       'most critical','ratinglow'];
            // Walk all text nodes
            var walker = document.createTreeWalker(
                document.body, NodeFilter.SHOW_TEXT, null, false);
            var node;
            while ((node = walker.nextNode())) {
                var t = (node.textContent || '').trim().toLowerCase();
                if (t.length === 0 || t.length > 60) continue;
                for (var kw of LOW) {
                    if (t.includes(kw)) {
                        var el = node.parentElement;
                        for (var depth = 0; depth < 5 && el; depth++) {
                            if (el.offsetParent) { el.click(); return 'text: ' + t; }
                            el = el.parentElement;
                        }
                    }
                }
            }
            // Fallback: last visible menu item
            var items = Array.from(document.querySelectorAll(
                '[role="option"],[role="menuitem"],[role="menuitemradio"],'
                + 'li[jsaction],div[data-value]'
            )).filter(function(e){ return e.offsetParent !== null; });
            if (items.length >= 3) {
                var last = items[items.length - 1];
                last.click();
                return 'last-item: ' + last.textContent.trim().slice(0,40);
            }
            return null;
        """)

        if low_opt:
            rand_sleep(2.5, 4)
            log.info("Sorted by lowest (text scan): %r", low_opt)
            return True

        # Close dropdown with Escape
        try:
            driver.find_element(By.TAG_NAME, "body").send_keys(Keys.ESCAPE)
        except Exception:
            pass
        rand_sleep(0.5, 1)

    # ── Strategy 3: click star rating filter bar (1★ / 2★) ─────────────────
    result = driver.execute_script("""
        // aria-label patterns
        var STAR_ARIA = ['1 star','1 bintang','filter by 1','filter 1',
                         '2 star','2 bintang','filter by 2'];
        for (var el of document.querySelectorAll('[aria-label]')) {
            var lbl = (el.getAttribute('aria-label') || '').toLowerCase();
            for (var p of STAR_ARIA) {
                if (lbl.includes(p) && el.offsetParent) {
                    el.click(); return 'star-aria: ' + lbl.slice(0,50);
                }
            }
        }
        // Rating distribution table — last rows = lowest stars
        for (var tbl of document.querySelectorAll('table')) {
            var rows = Array.from(tbl.querySelectorAll('tr'))
                           .filter(function(r){ return r.offsetParent !== null; });
            if (rows.length >= 4) {
                rows[rows.length - 1].click();
                return 'table-row-last (1★)';
            }
        }
        // Look for clickable divs near star icons
        var divs = document.querySelectorAll('div[tabindex="0"],button');
        for (var d of divs) {
            var t = (d.textContent || '').trim();
            if ((t === '1' || t === '2') && d.offsetParent &&
                d.closest('[role="feed"], [data-section-id]') === null) {
                d.click(); return 'star-div: ' + t;
            }
        }
        return null;
    """)

    if result:
        rand_sleep(2.5, 4)
        log.info("Star filter clicked: %r", result)
        return True

    log.warning("All 3 strategies failed to sort/filter by lowest rating.")
    return False


# ---------------------------------------------------------------------------
# Scroll + collect with card-count progress detection
# ---------------------------------------------------------------------------
def collect_reviews(driver: uc.Chrome, dest_name: str,
                    max_reviews: int = MIN_REVIEWS,
                    rating_filter: int | None = None) -> list[dict]:
    """
    rating_filter: if set, only keep reviews with rating <= rating_filter.
    Useful for the negative pass (rating_filter=3).
    """
    time.sleep(3)

    feed_el = None

    # 1. div[role="feed"] — canonical reviews feed
    try:
        feed_el = WebDriverWait(driver, 40).until(
            EC.presence_of_element_located((By.CSS_SELECTOR, "div[role='feed']"))
        )
        log.info("Found div[role='feed'] for '%s'.", dest_name)
    except TimeoutException:
        pass

    # 2. Fallback: m6QErb panel that contains review cards
    if feed_el is None:
        try:
            WebDriverWait(driver, 15).until(
                EC.presence_of_element_located(
                    (By.CSS_SELECTOR, "div[data-review-id], div.jftiEf"))
            )
            for panel in driver.find_elements(By.CSS_SELECTOR, "div.m6QErb"):
                if panel.find_elements(By.CSS_SELECTOR, "div[data-review-id], div.jftiEf"):
                    feed_el = panel
                    log.info("Found review panel (div.m6QErb) for '%s'.", dest_name)
                    break
        except TimeoutException:
            pass

    if feed_el is None:
        log.error("Reviews container not found for '%s'.", dest_name)
        return []

    # Wait up to 15s for the first review card to appear inside feed_el
    try:
        WebDriverWait(driver, 15).until(
            lambda d: len(feed_el.find_elements(
                By.CSS_SELECTOR, "div[data-review-id], div.jftiEf")) > 0
        )
        log.info("First review card ready for '%s'.", dest_name)
    except TimeoutException:
        log.warning("No review cards appeared for '%s' — trying anyway.", dest_name)

    # If div[role='feed'] was found but is empty, fall back to m6QErb panel
    try:
        cards_check = feed_el.find_elements(By.CSS_SELECTOR, "div[data-review-id], div.jftiEf")
    except StaleElementReferenceException:
        cards_check = []
    if not cards_check:
        log.warning("'%s': feed has no cards — trying div.m6QErb fallback.", dest_name)
        fallback_feed = None
        for panel in driver.find_elements(By.CSS_SELECTOR, "div.m6QErb"):
            if panel.find_elements(By.CSS_SELECTOR, "div[data-review-id], div.jftiEf"):
                fallback_feed = panel
                log.info("Found m6QErb fallback panel for '%s'.", dest_name)
                break
        if fallback_feed is not None:
            feed_el = fallback_feed
        elif not cards_check:
            log.error("Reviews container has no cards for '%s'.", dest_name)
            return []

    # Scrollable ancestor: find the element whose scrollHeight > clientHeight
    scroll_el = driver.execute_script("""
        var el = arguments[0];
        if (el.scrollHeight > el.clientHeight + 10) return el;
        el = el.parentElement;
        while (el && el !== document.body) {
            var ov = window.getComputedStyle(el).overflowY;
            if ((ov === 'auto' || ov === 'scroll') && el.scrollHeight > el.clientHeight + 10)
                return el;
            el = el.parentElement;
        }
        return arguments[0];
    """, feed_el)

    collected: dict[str, dict] = {}
    no_change_count = 0
    last_checkpoint = 0
    last_progress   = 0

    while True:
        try:
            review_els = feed_el.find_elements(By.CSS_SELECTOR, "div[data-review-id]")
            if not review_els:
                review_els = feed_el.find_elements(By.CSS_SELECTOR, "div.jftiEf")
        except StaleElementReferenceException:
            log.warning("feed_el stale for '%s' — stopping.", dest_name)
            break

        cur_card_count = len(review_els)

        before = len(collected)
        for el in review_els:
            rec = parse_review(driver, el, dest_name)
            if rec and (rec["review_text"] or rec["rating"] > 0):
                # Apply rating filter for negative pass
                if rating_filter is not None and rec["rating"] > rating_filter and rec["rating"] > 0:
                    continue
                # Prefer review_id as key; fall back to name+text
                key = rec["review_id"] or f"{rec['reviewer_name']}|{rec['review_text'][:80]}"
                if key not in collected:
                    collected[key] = rec

        after = len(collected)
        log.info("[%s] %d cards in feed, %d unique collected.", dest_name, cur_card_count, after)

        if after - last_progress >= PROGRESS_EVERY and after > last_progress:
            print(f"  [{dest_name}] {after} reviews collected...")
            last_progress = (after // PROGRESS_EVERY) * PROGRESS_EVERY

        if after - last_checkpoint >= CHECKPOINT_EVERY:
            save_reviews(list(collected.values()), OUT_CSV)
            last_checkpoint = after

        if after >= max_reviews:
            log.info("Reached %d reviews for '%s'.", max_reviews, dest_name)
            break

        # Scroll strategy:
        # 1. scrollIntoView on last card → triggers Google Maps IntersectionObserver
        # 2. keyboard END key on scroll_el → reliable human-like scroll event
        # 3. scrollTop = scrollHeight on scroll_el → ensures container is at bottom
        try:
            driver.execute_script("""
                var feed   = arguments[0];
                var scroll = arguments[1];
                var cards  = feed.querySelectorAll('div[data-review-id], div.jftiEf');
                if (cards.length > 0)
                    cards[cards.length - 1].scrollIntoView({block: 'nearest'});
                scroll.scrollTop = scroll.scrollHeight;
            """, feed_el, scroll_el)
            try:
                ActionChains(driver).move_to_element(scroll_el).click() \
                    .send_keys(Keys.END).perform()
            except Exception:
                pass
        except Exception as exc:
            log.warning("Scroll error: %s — stopping.", exc)
            break

        time.sleep(random.uniform(*SCROLL_PAUSE))

        # Progress measured by card count (more reliable than scrollHeight)
        try:
            new_card_count = len(feed_el.find_elements(
                By.CSS_SELECTOR, "div[data-review-id], div.jftiEf"))
        except StaleElementReferenceException:
            break

        if new_card_count > cur_card_count or after > before:
            no_change_count = 0
            if new_card_count > cur_card_count:
                log.info("[%s] Feed grew: %d → %d cards.", dest_name, cur_card_count, new_card_count)
        else:
            no_change_count += 1
            if no_change_count >= MAX_NO_CHANGE:
                log.info("No progress after %d scrolls — %d reviews.", no_change_count, after)
                break

    log.info("Finished '%s': %d reviews.", dest_name, len(collected))
    return list(collected.values())


# ---------------------------------------------------------------------------
# Per-destination scrape
# ---------------------------------------------------------------------------
def _load_place(driver: uc.Chrome, destination: dict):
    """Navigate to the place page. Uses direct URL if provided, else search."""
    name  = destination["name"]
    url   = destination.get("url")
    query = destination.get("query", name)

    if url:
        driver.get(url)
        rand_sleep(4, 6)
        dismiss_consent(driver)
        rand_sleep(2, 3)
        # Detect redirect to bare coordinate map (invalid place ID)
        if "/@" in driver.current_url and "/place//" in driver.current_url.replace("%2F", "/"):
            log.warning("URL redirected to area map — falling back to search for '%s'.", name)
            url = None  # fall through to search below

    if not url:
        search_url = f"https://www.google.com/maps/search/?api=1&query={query.replace(' ', '+')}"
        driver.get(search_url)
        rand_sleep(4, 6)
        dismiss_consent(driver)
        rand_sleep(2, 3)

        # Click best-matching search result (score by query keyword overlap)
        try:
            WebDriverWait(driver, WAIT_TIMEOUT).until(
                EC.presence_of_element_located((By.CSS_SELECTOR, ".hfpxzc"))
            )
            candidates = driver.find_elements(By.CSS_SELECTOR, ".hfpxzc")
            if candidates:
                keywords = [w.lower() for w in query.split() if len(w) > 2]
                best_idx, best_score = 0, -1
                for i, c in enumerate(candidates[:5]):
                    label = (c.get_attribute("aria-label") or "").lower()
                    score = sum(1 for kw in keywords if kw in label)
                    if score > best_score:
                        best_score, best_idx = score, i
                log.info("Picking result #%d (score %d) for '%s'.", best_idx, best_score, name)
                driver.execute_script("arguments[0].click();", candidates[best_idx])
                rand_sleep(4, 6)
                log.info("Clicked search result for '%s'.", name)
        except TimeoutException:
            log.warning("No search results found for '%s'.", name)

    log.info("Loaded: %s", driver.current_url[:100])


def scrape_destination(driver: uc.Chrome, destination: dict,
                       max_reviews: int = MIN_REVIEWS,
                       sort_lowest: bool = False,
                       rating_filter: int | None = None) -> list[dict]:
    name = destination["name"]
    log.info("=== Scraping: %s (sort_lowest=%s) ===", name, sort_lowest)

    _load_place(driver, destination)
    click_reviews_tab(driver)

    if sort_lowest:
        sorted_ok = sort_reviews_by_lowest(driver)
        if not sorted_ok:
            log.warning("[%s] Could not sort by lowest — skipping negative pass.", name)
            return []

    return collect_reviews(driver, name,
                           max_reviews=max_reviews,
                           rating_filter=rating_filter)


# ---------------------------------------------------------------------------
# Entry point with per-destination retry
# ---------------------------------------------------------------------------
def get_existing_counts(path: str) -> dict:
    """Return {dest_name: {total, negative}} from existing CSV."""
    if not os.path.exists(path):
        return {}
    import pandas as _pd
    df = _pd.read_csv(path, encoding="utf-8-sig")
    counts = {}
    for name, grp in df.groupby("destination_name"):
        neg = int((grp["rating"].between(1, 3, inclusive="both")).sum())
        counts[str(name)] = {"total": len(grp), "negative": neg}
    return counts


def main():
    log.info("Smart Tourism Dashboard — Google Maps Scraper started.")
    log.info("Output: %s", OUT_CSV)

    driver = build_driver()
    total_saved = 0

    # De-duplicate destination list for pass-1 (unique names)
    seen_names: set = set()
    unique_dests: list = []
    for d in DESTINATIONS:
        if d["name"] not in seen_names:
            unique_dests.append(d)
            seen_names.add(d["name"])
    # But keep all entries for multi-source destinations (e.g. Danau Toba)
    # Pass-1 uses ALL DESTINATIONS entries (as before); Pass-2 uses unique_dests.

    try:
        # ── PASS 1: Regular scrape (most relevant / default order) ──────────
        print("\n" + "="*60)
        print(" PASS 1: Regular reviews (default sort)")
        print("="*60)
        for dest in DESTINATIONS:
            dest_name = dest["name"]

            existing = get_existing_counts(OUT_CSV)
            existing_total = existing.get(dest_name, {}).get("total", 0)
            if existing_total >= MIN_REVIEWS:
                log.info("Pass-1 skip '%s' — already %d reviews.", dest_name, existing_total)
                print(f"[{dest_name}] Pass-1 skipped — {existing_total} reviews already.")
                continue

            reviews = []
            for attempt in range(1, MAX_RETRIES + 1):
                log.info("[%s] Pass-1 attempt %d/%d", dest_name, attempt, MAX_RETRIES)
                try:
                    reviews = scrape_destination(driver, dest, max_reviews=MIN_REVIEWS)
                    if reviews:
                        break
                    log.warning("[%s] Pass-1 attempt %d: 0 reviews.", dest_name, attempt)
                except Exception as exc:
                    log.exception("[%s] Pass-1 attempt %d crashed: %s", dest_name, attempt, exc)
                    try: driver.quit()
                    except Exception: pass
                    driver = build_driver()
                if attempt < MAX_RETRIES:
                    rand_sleep(8, 15)

            if reviews:
                save_reviews(reviews, OUT_CSV)
                total_saved += len(reviews)
                print(f"[{dest_name}] Pass-1: {len(reviews)} reviews saved.")
            else:
                log.error("[%s] Pass-1: no reviews after %d attempts.", dest_name, MAX_RETRIES)

            rand_sleep(5, 10)

        # ── PASS 2: Negative pass (sort by lowest rating) ───────────────────
        print("\n" + "="*60)
        print(f" PASS 2: Negative reviews (sort by lowest, target {NEG_TARGET}/dest)")
        print("="*60)
        for dest in unique_dests:
            dest_name = dest["name"]

            existing = get_existing_counts(OUT_CSV)
            existing_neg = existing.get(dest_name, {}).get("negative", 0)
            if existing_neg >= NEG_TARGET:
                log.info("Pass-2 skip '%s' — already %d negative reviews.", dest_name, existing_neg)
                print(f"[{dest_name}] Pass-2 skipped — {existing_neg} negative reviews already.")
                continue

            need = NEG_TARGET - existing_neg
            print(f"[{dest_name}] Pass-2: need {need} more negative reviews (rating ≤ 3).")

            reviews = []
            for attempt in range(1, MAX_RETRIES + 1):
                log.info("[%s] Pass-2 attempt %d/%d", dest_name, attempt, MAX_RETRIES)
                try:
                    reviews = scrape_destination(
                        driver, dest,
                        max_reviews=need + 30,   # collect a little extra
                        sort_lowest=True,
                        rating_filter=3
                    )
                    if reviews:
                        break
                    log.warning("[%s] Pass-2 attempt %d: 0 reviews.", dest_name, attempt)
                except Exception as exc:
                    log.exception("[%s] Pass-2 attempt %d crashed: %s", dest_name, attempt, exc)
                    try: driver.quit()
                    except Exception: pass
                    driver = build_driver()
                if attempt < MAX_RETRIES:
                    rand_sleep(8, 15)

            if reviews:
                save_reviews(reviews, OUT_CSV)
                total_saved += len(reviews)
                neg_collected = sum(1 for r in reviews if 1 <= r.get("rating", 0) <= 3)
                print(f"[{dest_name}] Pass-2: {len(reviews)} records saved "
                      f"({neg_collected} with rating ≤ 3).")
            else:
                log.warning("[%s] Pass-2: could not collect negative reviews.", dest_name)

            rand_sleep(5, 10)

    finally:
        try:
            driver.quit()
        except Exception:
            pass

    log.info("Done. Total reviews saved this run: %d → %s", total_saved, OUT_CSV)
    print(f"\nDone. {total_saved} reviews saved to {OUT_CSV}")

    # Print summary
    existing = get_existing_counts(OUT_CSV)
    print("\nRingkasan per destinasi:")
    for name, counts in sorted(existing.items()):
        neg_pct = round(counts['negative'] / counts['total'] * 100, 1) if counts['total'] > 0 else 0
        print(f"  {name:<22} total={counts['total']:4d}  neg(≤3★)={counts['negative']:3d} ({neg_pct}%)")


if __name__ == "__main__":
    main()
