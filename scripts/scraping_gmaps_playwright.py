"""
Google Maps Reviews Scraper - Playwright v4
Flow: Search query -> click first result -> click Reviews tab -> scroll -> extract

Install:
    pip install playwright
    playwright install chromium
"""

import asyncio
import csv
import re
import random
from datetime import datetime
from pathlib import Path

try:
    from playwright.async_api import async_playwright, TimeoutError as PWTimeout
except ImportError:
    print("INSTALL: pip install playwright && playwright install chromium")
    exit(1)

# ---------------------------------------------------------------------------
# Config — specific attraction search queries per destination
# ---------------------------------------------------------------------------
DESTINATIONS = {
    "Mandalika Lombok": [
        "Pantai Kuta Mandalika Lombok",
        "Pantai Tanjung Aan Lombok",
        "Mandalika Resort Lombok",
        "Pantai Selong Belanak Lombok",
        "Bukit Merese Lombok",
    ],
    "Canggu Bali": [
        "Pantai Berawa Canggu Bali",
        "Pantai Batu Bolong Canggu",
        "Echo Beach Canggu Bali",
        "Old Man's Canggu Bali",
        "Finns Beach Club Bali",
    ],
    "Ubud Bali": [
        "Sacred Monkey Forest Sanctuary Ubud",
        "Tegallalang Rice Terraces Ubud",
        "Puri Saren Ubud Palace",
        "Campuhan Ridge Walk Ubud",
        "Tirta Empul Temple Bali",
    ],
    "Labuan Bajo": [
        "Pink Beach Komodo Labuan Bajo",
        "Batu Cermin Cave Labuan Bajo",
        "Goa Rangko Labuan Bajo",
        "Pulau Padar Komodo",
        "Bukit Cinta Labuan Bajo",
    ],
    "Danau Toba": [
        "Pulau Samosir Danau Toba",
        "Bukit Indah Simarjarunjung Toba",
        "Pantai Pasir Putih Parapat Toba",
        "Air Terjun Situmurun Toba",
        "Tongging Danau Toba",
    ],
    "Likupang": [
        "Pantai Paal Likupang Minahasa Utara",
        "Pantai Pulisan Likupang",
        "Pulau Lihaga Likupang",
        "Pantai Kinunang Likupang",
        "Taman Wisata Alam Batu Putih Likupang",
    ],
}

TARGET_PER_DEST = 200
OUTPUT_FILE     = Path("data/raw/gmaps_reviews_playwright.csv")
LOG_FILE        = Path("scraping_playwright.log")

FIELDNAMES = ["destination_name", "reviewer_name", "rating", "review_text",
              "review_date", "review_language", "scraped_at"]


def log(msg):
    ts = datetime.now().strftime("%H:%M:%S")
    line = f"[{ts}] {msg}"
    print(line)
    with open(LOG_FILE, "a", encoding="utf-8") as f:
        f.write(line + "\n")


def load_existing(fp):
    counts = {}
    if not fp.exists():
        return counts
    try:
        with open(fp, encoding="utf-8") as f:
            for row in csv.DictReader(f):
                d = row.get("destination_name", "")
                counts[d] = counts.get(d, 0) + 1
    except Exception:
        pass
    return counts


async def is_place_panel_open(page):
    """Check if a specific place's detail panel is already visible."""
    # These elements only appear when a place panel is open
    indicators = [
        'button[data-value="Reviews"]',
        'button[aria-label*="Reviews"]',
        'button[aria-label*="Ulasan"]',
        '[role="tab"]',
        'div.jftiEf',
        '[data-review-id]',
        'div[jsaction*="reviewChart"]',
        'span.ceNzKf',    # star rating chip
        'div.F7nice',     # rating number
        'button.DkEaL',   # action buttons (Rute, etc.)
    ]
    for sel in indicators:
        try:
            el = page.locator(sel).first
            if await el.is_visible(timeout=1500):
                return True
        except Exception:
            pass
    return False


async def search_and_open_place(page, query):
    """Search Google Maps and open the first result's place panel."""
    search_url = f"https://www.google.com/maps/search/{query.replace(' ', '+')}"
    log(f"    Search: {query}")

    await page.goto(search_url, wait_until="domcontentloaded", timeout=35000)
    await asyncio.sleep(3)

    # Dismiss consent popup
    for sel in [
        'button[aria-label*="Accept"]',
        'button[aria-label*="Setuju"]',
        'form[action*="consent"] button:last-child',
        'button.tHlp8d',
    ]:
        try:
            btn = page.locator(sel).first
            if await btn.is_visible(timeout=1500):
                await btn.click()
                await asyncio.sleep(1.5)
                log("    Dismissed consent dialog")
                break
        except Exception:
            pass

    # Check if place panel already loaded (happens when search has single result)
    if await is_place_panel_open(page):
        log("    Place panel already open")
        return True

    # URL redirect to /place/ path
    if "/place/" in page.url:
        log("    Redirected to place page")
        return True

    # Try clicking the first result card in the search results list
    result_selectors = [
        'a[class*="hfpxzc"]',
        'div.Nv2PK a',
        'a[data-cid]',
        'div[aria-label] a[href*="/place/"]',
        'a[href*="/maps/place/"]',
    ]

    for sel in result_selectors:
        try:
            first = page.locator(sel).first
            if await first.is_visible(timeout=4000):
                await first.click()
                await asyncio.sleep(5)
                log(f"    Clicked first result via: {sel}")
                if await is_place_panel_open(page):
                    return True
                break
        except Exception:
            continue

    # Last check: maybe panel opened after click
    if await is_place_panel_open(page):
        return True

    log("    Could not detect place panel")
    return False


async def _try_click_reviews_tab_once(page):
    """Try once to click the Ulasan/Reviews tab. Returns True if clicked."""
    for label in ["Ulasan", "Reviews"]:
        try:
            tabs = page.get_by_role("tab")
            n = await tabs.count()
            for i in range(n):
                tab = tabs.nth(i)
                txt = await tab.inner_text()
                if label.lower() in txt.lower():
                    await tab.click()
                    log(f"    Clicked tab '{txt.strip()}'")
                    return True
        except Exception:
            pass
    for label in ["Ulasan", "Reviews"]:
        try:
            btn = page.locator(f"button:has-text('{label}')").first
            if await btn.is_visible(timeout=2000):
                await btn.click()
                log(f"    Clicked button '{label}'")
                return True
        except Exception:
            pass
    return False


async def click_reviews_tab(page):
    """Click the Reviews tab and wait until actual review cards ([data-review-id]) load."""
    await asyncio.sleep(3.5)

    # Wait for the tab bar
    for wait_sel in ['[role="tab"]', 'button[aria-label*="Ulasan"]', '[role="tab"]']:
        try:
            await page.wait_for_selector(wait_sel, timeout=6000)
            break
        except Exception:
            pass

    # Try up to 3 times: click tab → scroll panel → wait for review cards
    for attempt in range(3):
        clicked = await _try_click_reviews_tab_once(page)
        if not clicked and attempt == 0:
            log("    No tab found, checking existing cards...")

        # Wait for real review cards to appear
        await asyncio.sleep(3)
        try:
            n = await page.locator('[data-review-id]').count()
            if n >= 3:
                log(f"    Review cards loaded: {n} ([data-review-id])")
                return True
        except Exception:
            pass

        if attempt < 2:
            # Scroll up in the side panel so the tab is visible, then retry
            try:
                panel = page.locator('div.m6QErb').first
                if await panel.is_visible(timeout=1000):
                    await panel.evaluate("el => el.scrollTop = 0")
            except Exception:
                pass
            await asyncio.sleep(2)

    log("    Could not load review cards after 3 attempts")
    return False


async def scroll_reviews(page, target=200):
    """Scroll the review feed to load more [data-review-id] cards."""
    loaded    = 0
    stale     = 0
    n_scrolls = 0

    # Find the scroll container: prefer feed > m6QErb
    feed = None
    for sel in ['div[role="feed"]', 'div.m6QErb[aria-label]', 'div.m6QErb']:
        try:
            el = page.locator(sel).first
            if await el.is_visible(timeout=2000):
                feed = el
                break
        except Exception:
            pass

    while loaded < target and n_scrolls < 120:
        prev = loaded
        # [data-review-id] is the authoritative count — only real review cards
        try:
            c = await page.locator('[data-review-id]').count()
            loaded = max(loaded, c)
        except Exception:
            pass

        stale = 0 if loaded > prev else stale + 1
        if stale >= 10:
            break

        try:
            if feed:
                await feed.evaluate("el => el.scrollBy(0, 3000)")
            else:
                await page.evaluate("window.scrollBy(0, 3000)")
        except Exception:
            pass

        n_scrolls += 1
        await asyncio.sleep(random.uniform(0.8, 1.4))

    log(f"    Loaded ~{loaded} review cards ({n_scrolls} scrolls)")
    return loaded


async def extract_all_reviews(page, dest_name):
    """Extract reviews using JS."""
    # Expand truncated reviews
    await page.evaluate("""() => {
        document.querySelectorAll(
            'button.w8nwRe, button[jsaction*="expandReview"], .w8nwRe'
        ).forEach(btn => { try { btn.click(); } catch(e) {} });
    }""")
    await asyncio.sleep(1.5)

    scraped_at = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    data = await page.evaluate("""() => {
        const reviews = [];

        // Use [data-review-id] as authoritative review card selector
        let cards = Array.from(document.querySelectorAll('[data-review-id]'));
        // Fallback: jftiEf scoped inside the feed/review container
        if (cards.length === 0) {
            const container = document.querySelector('div[role="feed"]')
                           || document.querySelector('div.m6QErb[aria-label]')
                           || document.querySelector('div.m6QErb');
            if (container)
                cards = Array.from(container.querySelectorAll('div.jftiEf'));
        }

        cards.forEach(card => {
            try {
                // Name: first button-like element with short text
                const nameEl = card.querySelector(
                    '.d4r55, [class*="d4r55"], .DkEaL, button.al6Kxe, button.WEBjve');
                const name = nameEl ? nameEl.innerText.trim() : '';

                // Stars
                const starEl = card.querySelector(
                    'span[role="img"][aria-label], [aria-label*="bintang"], [aria-label*="star"]');
                let rating = 0;
                if (starEl) {
                    const m = (starEl.getAttribute('aria-label') || '').match(/(\\d)/);
                    if (m) rating = parseInt(m[1]);
                }

                // Text: class-based selectors first, then leaf-span fallback
                let text = '';
                for (const sel of ['span.wiI7pd','[class*="wiI7pd"]',
                                    'div.MyEned span','div.MyEned',
                                    'span.GHT2ce','.Jtu6Td']) {
                    const el = card.querySelector(sel);
                    if (el && el.innerText.trim().length > 5) {
                        text = el.innerText.trim();
                        break;
                    }
                }
                // Leaf-span fallback: find the longest leaf <span> that isn't UI text
                if (!text) {
                    let best = '';
                    card.querySelectorAll('span').forEach(span => {
                        if (span.children.length > 0) return;
                        if (span.closest('button')) return;
                        if (span.getAttribute('aria-hidden') === 'true') return;
                        const t = span.innerText.trim();
                        if (t.length > best.length && t.length > 15 && t.length < 5000)
                            best = t;
                    });
                    if (best.length > 15) text = best;
                }

                // Date
                const dateEl = card.querySelector('.rsqaWe, [class*="rsqaWe"], .dehysf');
                const date = dateEl ? dateEl.innerText.trim() : '';

                if (text) reviews.push({ name, rating, text, date });
            } catch(e) {}
        });

        return reviews;
    }""")

    out = []
    for item in data:
        txt = (item.get("text") or "").replace("\n", " ").strip()
        if not txt:
            continue
        is_id = sum(1 for w in [" yang "," dan "," di "," ke "," dari ",
                                  " dengan ","saya ","tidak ","sudah "]
                    if w in f" {txt.lower()} ") >= 2
        out.append({
            "destination_name": dest_name,
            "reviewer_name":    (item.get("name") or "").strip(),
            "rating":           item.get("rating", 0),
            "review_text":      txt,
            "review_date":      (item.get("date") or "").strip(),
            "review_language":  "id" if is_id else "en",
            "scraped_at":       scraped_at,
        })
    return out


async def scrape_destination(browser, dest_name, queries, target):
    """Scrape reviews from multiple attraction queries for one destination."""
    all_reviews = []
    seen_texts  = set()

    ctx = await browser.new_context(
        viewport   = {"width": 1280, "height": 800},
        locale     = "id-ID",
        user_agent = (
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
            "AppleWebKit/537.36 (KHTML, like Gecko) "
            "Chrome/131.0.0.0 Safari/537.36"
        ),
    )

    try:
        page = await ctx.new_page()
        # Block media files
        await page.route(
            "**/*.{png,jpg,jpeg,gif,svg,woff,woff2,ttf,mp4,webp}",
            lambda r: r.abort()
        )

        for query in queries:
            remaining = target - len(all_reviews)
            if remaining <= 0:
                break

            log(f"\n  --- Query: {query} ---")
            try:
                found = await search_and_open_place(page, query)
                if not found:
                    log(f"  Could not open place for: {query}")
                    await page.screenshot(
                        path=f"debug_{dest_name.replace(' ','_')}_{queries.index(query)}.png")
                    continue

                await click_reviews_tab(page)
                await scroll_reviews(page, target=remaining)

                reviews = await extract_all_reviews(page, dest_name)
                # Deduplicate
                new = [r for r in reviews
                       if r["review_text"] not in seen_texts]
                for r in new:
                    seen_texts.add(r["review_text"])
                all_reviews.extend(new)
                log(f"  +{len(new)} new reviews (total: {len(all_reviews)})")

            except PWTimeout:
                log(f"  TIMEOUT on query: {query}")
            except Exception as e:
                log(f"  ERROR on query '{query}': {e}")

            if len(all_reviews) < target:
                await asyncio.sleep(random.uniform(5, 9))

    finally:
        await ctx.close()

    return all_reviews[:target]


async def main():
    OUTPUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    existing = load_existing(OUTPUT_FILE)

    new_file = not (OUTPUT_FILE.exists() and OUTPUT_FILE.stat().st_size > 100)
    fout     = open(OUTPUT_FILE, "a", newline="", encoding="utf-8")
    writer   = csv.DictWriter(fout, fieldnames=FIELDNAMES)
    if new_file:
        writer.writeheader()

    log("=" * 58)
    log("Google Maps Scraper v4 (Playwright)")
    log(f"Target: {TARGET_PER_DEST} per destination")
    log("Browser will open — DO NOT close it")
    log("=" * 58)

    async with async_playwright() as p:
        browser = await p.chromium.launch(
            headless = False,
            slow_mo  = 60,
            args     = [
                "--disable-blink-features=AutomationControlled",
                "--no-sandbox",
                "--disable-dev-shm-usage",
                "--lang=id-ID",
                "--window-size=1280,800",
            ]
        )

        for dest_name, queries in DESTINATIONS.items():
            already = existing.get(dest_name, 0)
            need    = TARGET_PER_DEST - already

            if need <= 0:
                log(f"\n[SKIP] {dest_name} — already {already}")
                continue

            log(f"\n{'='*40}")
            log(f"[START] {dest_name} — need {need} more")
            log(f"{'='*40}")

            reviews = await scrape_destination(browser, dest_name, queries, target=need)

            if reviews:
                for r in reviews:
                    writer.writerow(r)
                fout.flush()
                existing[dest_name] = already + len(reviews)
                status = "OK" if existing[dest_name] >= TARGET_PER_DEST else "PARTIAL"
                log(f"[{status}] {dest_name}: +{len(reviews)} saved")
            else:
                log(f"[FAIL] {dest_name}: 0 reviews — check debug_*.png screenshots")

            await asyncio.sleep(random.uniform(5, 10))

        await browser.close()

    fout.close()

    log("\n" + "=" * 58)
    log("SELESAI — RINGKASAN")
    for d, n in existing.items():
        status = "DONE" if n >= TARGET_PER_DEST else f"PARTIAL ({n})"
        log(f"  {d}: {status}")
    log(f"Output: {OUTPUT_FILE}")
    log("=" * 58)
    log("Jalankan: Rscript R/preprocessing_ml.R  (update dashboard)")


if __name__ == "__main__":
    asyncio.run(main())
