"""
data_merger.py — Unified dataset builder
Smart Tourism Dashboard (Indonesia)

Merges all scraped and manual sources into data/processed/combined_reviews.csv
Missing optional files (BPS, Kemenpar) are skipped with a warning.
"""

import re
import logging
import warnings
from pathlib import Path

import pandas as pd

warnings.filterwarnings("ignore", category=UserWarning, module="openpyxl")

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE_DIR = Path(__file__).resolve().parent.parent
RAW_DIR  = BASE_DIR / "data" / "raw"
PROC_DIR = BASE_DIR / "data" / "processed"
LOG_FILE = BASE_DIR / "scraping.log"
OUT_CSV  = PROC_DIR / "combined_reviews.csv"
KEMENPAR_COMBINED = RAW_DIR / "kemenpar_wisman_combined.csv"

PROC_DIR.mkdir(parents=True, exist_ok=True)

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
# Destination mapping
# ---------------------------------------------------------------------------
DEST_CANONICAL = {
    "canggu":           ("Canggu Bali",      "Bali"),
    "canggu bali":      ("Canggu Bali",      "Bali"),
    "ubud":             ("Ubud Bali",        "Bali"),
    "ubud bali":        ("Ubud Bali",        "Bali"),
    "bali":             ("Bali (General)",   "Bali"),
    "labuan bajo":      ("Labuan Bajo",      "Super Priority"),
    "labuanbajo":       ("Labuan Bajo",      "Super Priority"),
    "mandalika":        ("Mandalika Lombok", "Super Priority"),
    "mandalika lombok": ("Mandalika Lombok", "Super Priority"),
    "lombok":           ("Mandalika Lombok", "Super Priority"),
    "danau toba":       ("Danau Toba",       "Super Priority"),
    "toba":             ("Danau Toba",       "Super Priority"),
    "lake toba":        ("Danau Toba",       "Super Priority"),
    "likupang":         ("Likupang",         "Super Priority"),
    "likupang barat":   ("Likupang",         "Super Priority"),
}


def resolve_destination(name: str) -> tuple[str, str]:
    if not isinstance(name, str):
        return ("Unknown", "Unknown")
    lower = name.strip().lower()
    if lower in DEST_CANONICAL:
        return DEST_CANONICAL[lower]
    for key, val in DEST_CANONICAL.items():
        if key in lower:
            return val
    return (name.strip().title(), "Other")


def infer_destination_from_text(text: str) -> tuple[str, str]:
    if not isinstance(text, str):
        return ("Unknown", "Unknown")
    lower = text.lower()
    for key, val in DEST_CANONICAL.items():
        if key in lower:
            return val
    return ("Unknown", "Unknown")


# ---------------------------------------------------------------------------
# Unified schema
# ---------------------------------------------------------------------------
UNIFIED_COLS = [
    "data_source",
    "destination_name",
    "destination_category",
    "rating",
    "review_text",
    "review_date",
    "reviewer_info",
    "extra",
]


# ---------------------------------------------------------------------------
# Review source loaders
# ---------------------------------------------------------------------------
def load_gmaps(path: Path) -> pd.DataFrame:
    df = pd.read_csv(path, encoding="utf-8-sig", low_memory=False)
    log.info("  gmaps raw rows: %d", len(df))
    df = df.rename(columns={"reviewer_name": "reviewer_info",
                             "review_language": "extra"})
    df["data_source"] = "gmaps"
    resolved = df["destination_name"].apply(resolve_destination)
    df["destination_name"]     = resolved.apply(lambda x: x[0])
    df["destination_category"] = resolved.apply(lambda x: x[1])
    return df[UNIFIED_COLS]


def load_tripadvisor(path: Path) -> pd.DataFrame:
    df = pd.read_csv(path, encoding="utf-8-sig", low_memory=False)
    log.info("  tripadvisor raw rows: %d", len(df))
    if "review_title" in df.columns:
        df["review_text"] = df.apply(
            lambda r: f"{r['review_title']} — {r['review_text']}"
            if pd.notna(r.get("review_title")) and str(r.get("review_title")).strip()
            else r.get("review_text", ""),
            axis=1,
        )
    df = df.rename(columns={"reviewer_country": "reviewer_info",
                             "trip_type": "extra"})
    df["data_source"] = "tripadvisor"
    df["rating"] = pd.to_numeric(df.get("rating", pd.Series(dtype=float)),
                                 errors="coerce")
    resolved = df["destination_name"].apply(resolve_destination)
    df["destination_name"]     = resolved.apply(lambda x: x[0])
    df["destination_category"] = resolved.apply(lambda x: x[1])
    return df[UNIFIED_COLS]


def load_googleplay(path: Path) -> pd.DataFrame:
    df = pd.read_csv(path, encoding="utf-8-sig", low_memory=False)
    log.info("  googleplay raw rows: %d", len(df))
    df = df.rename(columns={"app_name": "reviewer_info", "thumbs_up": "extra",
                             "score": "rating", "date": "review_date"})
    df["data_source"] = "googleplay"
    resolved = df["review_text"].apply(infer_destination_from_text)
    df["destination_name"]     = resolved.apply(lambda x: x[0])
    df["destination_category"] = resolved.apply(lambda x: x[1])
    return df[UNIFIED_COLS]


# ---------------------------------------------------------------------------
# BPS multi-file loader
# ---------------------------------------------------------------------------
_BPS_COL_ALIASES: dict[str, str] = {
    "provinsi": "provinsi", "province": "provinsi",
    "wilayah": "provinsi",  "nama_provinsi": "provinsi",
    "jumlah_wisman": "jumlah_wisman", "wisman": "jumlah_wisman",
    "foreign_visitor": "jumlah_wisman", "visitor": "jumlah_wisman",
    "kunjungan": "jumlah_wisman", "jumlah": "jumlah_wisman", "total": "jumlah_wisman",
    "bulan": "bulan", "month": "bulan", "bln": "bulan",
}
_BPS_REQUIRED = {"provinsi", "jumlah_wisman"}


def _standardize_bps_columns(df: pd.DataFrame) -> pd.DataFrame:
    rename_map = {}
    for col in df.columns:
        norm = col.strip().lower().replace(" ", "_")
        if norm in _BPS_COL_ALIASES:
            rename_map[col] = _BPS_COL_ALIASES[norm]
    return df.rename(columns=rename_map)


_BPS_MONTH_COLS = {
    "januari": "01", "februari": "02", "maret": "03", "april": "04",
    "mei": "05",     "juni": "06",     "juli": "07",  "agustus": "08",
    "september": "09", "oktober": "10", "november": "11", "desember": "12",
}


def _load_bps_wide(fpath: Path, tahun: int | None) -> pd.DataFrame | None:
    """
    Parse BPS CSV in nationality-wide format:
      col0 = Kebangsaan (nationality)
      col1..12 = monthly counts (Januari..Desember)
      col13 = Tahunan (annual total, skipped)
    Rows with no valid numeric data are skipped.
    Returns long-format DataFrame with columns:
      kebangsaan, bulan_num, bulan_name, jumlah_wisman, tahun
    """
    # Read raw; skip metadata rows (any row where first cell is not a nationality name)
    raw = pd.read_csv(fpath, encoding="utf-8-sig", header=None, dtype=str)
    raw = raw.dropna(how="all")

    # Find the row containing month names (Januari..Desember)
    month_row_idx = None
    entity_col_name = "kebangsaan"
    for i, row in raw.iterrows():
        row_text = " ".join(str(v).lower() for v in row.values)
        if "januari" in row_text or "january" in row_text:
            month_row_idx = i
            # The entity column name may come from a previous row's first cell
            for j in range(i):
                candidate = str(raw.iloc[j, 0]).strip().lower()
                if candidate in ("kebangsaan", "nationality", "negara"):
                    entity_col_name = candidate
                    break
            break

    if month_row_idx is None:
        log.warning("  %s: cannot find month header row — skipping.", fpath.name)
        return None

    header = [str(v).strip().lower() for v in raw.iloc[month_row_idx].values]
    # col0 in month row is often empty; replace with entity column name
    if not header[0] or header[0] == "nan":
        header[0] = entity_col_name
    data   = raw.iloc[month_row_idx + 1:].reset_index(drop=True)
    data.columns = header

    name_col = header[0]

    # Build long-format rows
    records = []
    for _, row in data.iterrows():
        kebangsaan = str(row[name_col]).strip()
        # Skip totals / empty rows
        if not kebangsaan or kebangsaan.lower() in ("nan", "total", "jumlah", ""):
            continue
        if kebangsaan.lower().startswith("sumber") or kebangsaan.lower().startswith("catatan"):
            continue

        for col_name, bulan_num in _BPS_MONTH_COLS.items():
            if col_name not in row.index:
                continue
            val_str = str(row[col_name]).replace(".", "").replace(",", "").strip()
            try:
                val = int(val_str)
            except (ValueError, TypeError):
                continue
            if val <= 0:
                continue
            records.append({
                "kebangsaan":   kebangsaan,
                "bulan_num":    bulan_num,
                "bulan_name":   col_name.title(),
                "jumlah_wisman": val,
                "tahun":        tahun,
            })

    return pd.DataFrame(records) if records else None


def load_bps_all(raw_dir: Path) -> pd.DataFrame:
    files = sorted(raw_dir.glob("bps_wisman_*.csv"))
    if not files:
        log.warning("No bps_wisman_*.csv files found — skipping BPS.")
        return pd.DataFrame(columns=UNIFIED_COLS)

    log.info("Found %d BPS file(s): %s", len(files), [f.name for f in files])
    yearly_frames: list[pd.DataFrame] = []

    for fpath in files:
        m     = re.search(r"bps_wisman_(\d{4})", fpath.stem)
        tahun = int(m.group(1)) if m else None
        try:
            df = _load_bps_wide(fpath, tahun)
            if df is None or df.empty:
                log.warning("  %s: no usable rows.", fpath.name)
                continue
            yearly_frames.append(df)
            log.info("  %s: %d rows (tahun=%s)", fpath.name, len(df), tahun)
        except Exception as exc:
            log.warning("  %s: failed — %s", fpath.name, exc)

    if not yearly_frames:
        log.warning("BPS: all files failed to parse.")
        return pd.DataFrame(columns=UNIFIED_COLS)

    combined = pd.concat(yearly_frames, ignore_index=True)
    combined["data_source"] = "bps"
    combined["review_text"] = combined.apply(
        lambda r: (f"BPS: {int(r['jumlah_wisman']):,} kunjungan wisman "
                   f"({r['kebangsaan']}) — {r['tahun']}-{r['bulan_num']}"),
        axis=1,
    )
    combined["review_date"]   = combined["tahun"].astype(str) + "-" + combined["bulan_num"]
    combined["rating"]        = combined["jumlah_wisman"]
    combined["reviewer_info"] = combined["kebangsaan"]
    combined["extra"]         = combined["tahun"].astype(str)
    # BPS nationality data: destination is "Indonesia (General)" — not per-destination
    combined["destination_name"]     = "Indonesia (General)"
    combined["destination_category"] = "National"
    log.info("BPS total rows: %d", len(combined))
    return combined[UNIFIED_COLS]


# ---------------------------------------------------------------------------
# Kemenpar Tabel 1 extractor — PDF + XLSX, year subfolders
#
# Folder layout : data/raw/kemenpar/YYYY/filename.{pdf,xlsx}
# tahun         : from parent folder name  (e.g. "2023" → 2023)
# bulan         : from row label in Tabel 1 (JANUARI … DESEMBER)
#                 or from filename via MONTH_MAP as fallback
# ---------------------------------------------------------------------------

# ── Month mappings ────────────────────────────────────────────────────────

MONTH_MAP: dict[str, str] = {
    "jan": "01",  "januari":  "01",
    "feb": "02",  "februari": "02",
    "mar": "03",  "maret":    "03",
    "apr": "04",  "april":    "04",
    "mei": "05",  "may":      "05",
    "jun": "06",  "juni":     "06",
    "jul": "07",  "juli":     "07",
    "agu": "08",  "agustus":  "08",
    "sep": "09",  "september":"09",
    "okt": "10",  "oktober":  "10",
    "nov": "11",  "november": "11",
    "des": "12",  "desember": "12",
}

# Full names only — used to match row labels inside Tabel 1
_ROW_BULAN_MAP: dict[str, str] = {
    "januari": "01",  "februari":  "02",  "maret":    "03",
    "april":   "04",  "mei":       "05",  "juni":     "06",
    "juli":    "07",  "agustus":   "08",  "september":"09",
    "oktober": "10",  "november":  "11",  "desember": "12",
}

# Longest-first for filename parsing (prevents "mar" shadowing "maret")
_MONTH_KEYS_SORTED = sorted(MONTH_MAP.keys(), key=len, reverse=True)

# ── Tabel 1 column positions ──────────────────────────────────────────────
# Column 0 is always the bulan row label.
# Columns below are 1-based positional indices that match the actual
# Kemenparekraf annual report layout.

_TABEL1_COLS: dict[int, str] = {
    1:  "ngurah_rai_bali",          # I Gusti Ngurah Rai — Bali (Udara)
    2:  "soetta_banten",            # Soekarno-Hatta — Banten (Udara)
    7:  "bil_ntb",                  # Bandara Internasional Lombok — NTB
    8:  "sam_ratulangi_sulut",      # Sam Ratulangi — Sulawesi Utara (Likupang)
    12: "sultan_hasanuddin_sulsel", # Sultan Hasanuddin — Sulawesi Selatan
}

_KP_NUMERIC_COLS = [
    "ngurah_rai_bali", "soetta_banten", "bil_ntb",
    "sam_ratulangi_sulut", "sultan_hasanuddin_sulsel",
    "total_25_pintu", "total_seluruh_pintu",
]


# ── Low-level helpers ─────────────────────────────────────────────────────

def _parse_bulan_from_filename(stem: str) -> str | None:
    """Parse bulan (zero-padded "01"–"12") from a filename stem."""
    s = stem.lower()
    # Separator-bounded number: _01 / -03
    for tok in re.findall(r"[_\-](\d{1,2})(?=[_\-]|$)", s):
        val = int(tok)
        if 1 <= val <= 12:
            return str(val).zfill(2)
    # Bare 2-digit code 01–12
    for tok in re.findall(r"\b(0[1-9]|1[0-2])\b", s):
        return tok
    # Month name (longest match first)
    for key in _MONTH_KEYS_SORTED:
        if re.search(r"\b" + re.escape(key) + r"\b", s):
            return MONTH_MAP[key]
    return None


def _parse_id_number(val: str) -> float | None:
    """
    Parse an Indonesian-formatted number into float.
    Indonesian format uses dot as thousands separator and comma as decimal:
      "1.234.567"   → 1234567.0
      "1.234,56"    → 1234.56
      "1234"        → 1234.0
    """
    v = str(val).strip()
    if not v or v.lower() in {"-", "n/a", "na", "nan", "none", ""}:
        return None
    # Remove thousand-separator dots (only dots followed by exactly 3 digits
    # and another dot/comma/end are thousand separators)
    v = re.sub(r"\.(?=\d{3}(?:[.,]|$))", "", v)
    # Replace decimal comma with dot
    v = v.replace(",", ".")
    # Strip any remaining non-numeric characters (spaces, currency symbols…)
    v = re.sub(r"[^\d.\-]", "", v)
    try:
        return float(v) if v else None
    except ValueError:
        return None


def _is_pertumbuhan_row(row: pd.Series) -> bool:
    """Return True if this row is a growth/pertumbuhan row (contains '%')."""
    return "%" in " ".join(str(v) for v in row.values)


def _match_bulan_from_label(label: str) -> str | None:
    """
    Match a cell value against full Indonesian month names.
    Returns zero-padded bulan string or None.
    """
    lower = str(label).strip().lower()
    # Longest match first to prevent "jul" inside "juli"
    for month_name in sorted(_ROW_BULAN_MAP, key=len, reverse=True):
        if month_name in lower:
            return _ROW_BULAN_MAP[month_name]
    return None


# ── Tabel 1 identification and parsing ───────────────────────────────────

def _score_as_tabel1(df: pd.DataFrame) -> int:
    """
    Return number of month-name hits in col 0 or col 1 (XLSX often has
    empty col 0 with month labels in col 1 due to merged cells).
    A score >= 3 strongly indicates this is Tabel 1.
    """
    if df.empty or df.shape[1] < 5:
        return 0
    col0_hits = sum(1 for v in df.iloc[:, 0].astype(str)
                    if _match_bulan_from_label(v) is not None)
    col1_hits = sum(1 for v in df.iloc[:, 1].astype(str)
                    if _match_bulan_from_label(v) is not None) if df.shape[1] > 1 else 0
    return max(col0_hits, col1_hits)


def _find_tabel1(tables: list[pd.DataFrame]) -> pd.DataFrame | None:
    """Return the DataFrame most likely to be Tabel 1, or None."""
    best, best_score = None, 0
    for tbl in tables:
        score = _score_as_tabel1(tbl)
        if score > best_score:
            best_score, best = score, tbl
    return best if best_score >= 3 else None


def _find_total_col_indices(tbl: pd.DataFrame) -> tuple[int | None, int | None]:
    """
    Locate column indices for total_25_pintu and total_seluruh_pintu.
    Searches header area (first 5 rows) for keywords, then falls back to
    last-2 / last-1 column positions.
    """
    search_rows = min(5, len(tbl))
    # Build per-column concatenated text from header area
    col_texts = [
        " ".join(str(tbl.iloc[r, c]).lower()
                 for r in range(search_rows))
        for c in range(tbl.shape[1])
    ]

    idx_25      = next((i for i, t in enumerate(col_texts)
                        if "25" in t and "pintu" in t), None)
    idx_seluruh = next((i for i, t in enumerate(col_texts)
                        if "seluruh" in t), None)

    # Position-based fallbacks
    ncols = tbl.shape[1]
    if idx_seluruh is None and ncols >= 2:
        idx_seluruh = ncols - 1
    if idx_25 is None and ncols >= 3:
        idx_25 = ncols - 2

    return idx_25, idx_seluruh


def _parse_tabel1_xlsx_layout(
    tbl: pd.DataFrame, tahun: int, file_format: str, fname: str,
    bulan_hint: str | None = None,
) -> pd.DataFrame:
    """
    Parse the XLSX variant of Tabel 1 where:
      col 0: always NaN (merged-cell artifact)
      col 1: month group header (JANUARI…) then year rows (2024, 2023)
      col 3+: pintu masuk values on the year row
    Only extracts rows matching `tahun`.
    """
    # Find total-column indices from header area
    idx_25, idx_seluruh = _find_total_col_indices(tbl)

    # Columns 3..14 map to pintu masuk (0-based); adjust _TABEL1_COLS by +2
    # because original _TABEL1_COLS was 1-indexed for col1=data, but here
    # the data columns start at index 3 (col0=NaN, col1=label, col2=NaN).
    xlsx_col_map = {k + 2: v for k, v in _TABEL1_COLS.items()}

    records: list[dict] = []
    current_bulan_num: str | None = None
    current_bulan_label: str = ""

    rows_list = list(tbl.itertuples(index=False, name=None))
    for row in rows_list:
        label_val = str(row[1]).strip() if len(row) > 1 else ""

        # Month group header row
        month_match = _match_bulan_from_label(label_val)
        if month_match:
            current_bulan_num   = month_match
            current_bulan_label = label_val.upper()[:12]
            continue

        # Year row — must match our tahun
        if current_bulan_num is None:
            continue
        if _is_pertumbuhan_row(pd.Series(row)):
            continue
        try:
            row_year = int(str(label_val).strip())
        except (ValueError, TypeError):
            continue
        if row_year != tahun:
            continue

        rec: dict = {
            "bulan":       current_bulan_label,
            "bulan_num":   current_bulan_num,
            "tahun":       tahun,
            "periode":     f"{tahun}-{current_bulan_num}",
            "file_format": file_format,
            "sumber":      "kemenpar",
            "_file":       fname,
        }
        for col_idx, col_name in xlsx_col_map.items():
            rec[col_name] = _parse_id_number(str(row[col_idx])) if col_idx < len(row) else None

        rec["total_25_pintu"] = (
            _parse_id_number(str(row[idx_25])) if idx_25 is not None and idx_25 < len(row) else None
        )
        rec["total_seluruh_pintu"] = (
            _parse_id_number(str(row[idx_seluruh])) if idx_seluruh is not None and idx_seluruh < len(row) else None
        )
        records.append(rec)

    if not records:
        return pd.DataFrame()

    df = pd.DataFrame(records)
    if "total_seluruh_pintu" in df.columns:
        df = df[df["total_seluruh_pintu"].notna() & (df["total_seluruh_pintu"] != 0)].copy()
    # If bulan_hint provided (monthly file), keep only that month
    if bulan_hint and not df.empty:
        df = df[df["bulan_num"] == bulan_hint].copy()
    return df


def _parse_tabel1_rows(
    tbl:         pd.DataFrame,
    tahun:       int,
    bulan_hint:  str | None,
    file_format: str,
    fname:       str,
) -> pd.DataFrame:
    """
    Extract monthly rows from Tabel 1.

    Handles two layouts:
    - PDF layout: col 0 = month name, cols 1+ = data on the same row
    - XLSX layout: col 0 = NaN, col 1 = month name (header row),
      col 1 = year on the NEXT row, cols 3+ = data
    """
    # Detect layout: if col 0 is mostly empty and col 1 has month labels → XLSX layout
    col0_hits = sum(1 for v in tbl.iloc[:, 0].astype(str)
                    if _match_bulan_from_label(v) is not None)
    col1_hits = (sum(1 for v in tbl.iloc[:, 1].astype(str)
                     if _match_bulan_from_label(v) is not None)
                 if tbl.shape[1] > 1 else 0)
    xlsx_layout = col1_hits > col0_hits

    if xlsx_layout:
        return _parse_tabel1_xlsx_layout(tbl, tahun, file_format, fname, bulan_hint)

    # ── PDF layout ────────────────────────────────────────────────────────
    idx_25, idx_seluruh = _find_total_col_indices(tbl)
    records: list[dict] = []

    for _, row in tbl.iterrows():
        if _is_pertumbuhan_row(row):
            continue

        first_val = str(row.iloc[0]).strip()
        bulan_num = _match_bulan_from_label(first_val)
        if bulan_num is None:
            continue

        rec: dict = {
            "bulan":       first_val.upper()[:12],
            "bulan_num":   bulan_num,
            "tahun":       tahun,
            "periode":     f"{tahun}-{bulan_num}",
            "file_format": file_format,
            "sumber":      "kemenpar",
            "_file":       fname,
        }

        for col_idx, col_name in _TABEL1_COLS.items():
            if col_idx < len(row):
                rec[col_name] = _parse_id_number(str(row.iloc[col_idx]))
            else:
                rec[col_name] = None

        rec["total_25_pintu"] = (
            _parse_id_number(str(row.iloc[idx_25]))
            if idx_25 is not None and idx_25 < len(row) else None
        )
        rec["total_seluruh_pintu"] = (
            _parse_id_number(str(row.iloc[idx_seluruh]))
            if idx_seluruh is not None and idx_seluruh < len(row) else None
        )
        records.append(rec)

    if not records:
        # No month rows found — if bulan_hint exists, treat entire table as
        # a single month summary and sum the last column as total
        if bulan_hint:
            log.warning(
                "  %s: no month rows in table; using bulan_hint=%s for full table.",
                fname, bulan_hint,
            )
        return pd.DataFrame()

    df = pd.DataFrame(records)

    # Drop rows where total_seluruh_pintu is NaN or 0
    if "total_seluruh_pintu" in df.columns:
        df = df[
            df["total_seluruh_pintu"].notna()
            & (df["total_seluruh_pintu"] != 0)
        ].copy()

    return df


# ── File discovery ────────────────────────────────────────────────────────

def _discover_kemenpar_files(
    raw_dir: Path,
) -> list[tuple[Path, int | None, str | None]]:
    """
    Scan data/raw/kemenpar/YYYY/*.{pdf,xlsx,xls}.
    Returns list of (path, tahun, bulan_hint) where:
      tahun      = int from folder name
      bulan_hint = zero-padded month from filename (may be None for annual files)
    """
    found: list[tuple[Path, int | None, str | None]] = []
    kemenpar_dir = raw_dir / "kemenpar"

    if not kemenpar_dir.is_dir():
        log.warning(
            "Kemenpar folder not found: %s\n"
            "  Expected: data/raw/kemenpar/YYYY/filename.{pdf,xlsx}",
            kemenpar_dir,
        )
        return found

    for year_dir in sorted(kemenpar_dir.iterdir()):
        if not year_dir.is_dir():
            continue
        m     = re.match(r"^(\d{4})$", year_dir.name)
        tahun = int(m.group(1)) if m else None

        for ext in ("pdf", "xlsx", "xls"):
            for fpath in sorted(year_dir.glob(f"*.{ext}")):
                bulan_hint = _parse_bulan_from_filename(fpath.stem)
                found.append((fpath, tahun, bulan_hint))

    return found


# ── PDF raw-table extractor (pdfplumber + tabula-py fallback) ────────────

def _extract_all_pdf_tables(pdf_path: Path) -> list[pd.DataFrame]:
    """Return all tables from all pages; pdfplumber first, tabula-py fallback."""
    tables: list[pd.DataFrame] = []

    try:
        import pdfplumber
        with pdfplumber.open(str(pdf_path)) as pdf:
            for page_num, page in enumerate(pdf.pages, start=1):
                try:
                    for tbl in (page.extract_tables() or []):
                        if not tbl or len(tbl) < 2:
                            continue
                        header = [
                            str(c).strip() if c else f"col_{i}"
                            for i, c in enumerate(tbl[0])
                        ]
                        df = pd.DataFrame(tbl[1:], columns=header).dropna(how="all")
                        if not df.empty:
                            df["_page"] = page_num
                            tables.append(df)
                except Exception as exc:
                    log.warning("  pdfplumber p%d/%s: %s", page_num, pdf_path.name, exc)
    except ImportError:
        log.warning("pdfplumber not installed — trying tabula-py.")
    except Exception as exc:
        log.warning("  pdfplumber failed %s: %s", pdf_path.name, exc)

    if tables:
        return tables

    try:
        import tabula  # type: ignore
        raw = tabula.read_pdf(
            str(pdf_path), pages="all", multiple_tables=True,
            silent=True, pandas_options={"dtype": str},
        )
        for df in (raw or []):
            df = df.dropna(how="all")
            if not df.empty:
                tables.append(df)
        if tables:
            log.info("  tabula-py: %d table(s) from %s", len(tables), pdf_path.name)
    except ImportError:
        log.warning("tabula-py not installed. pip install tabula-py")
    except Exception as exc:
        log.warning("  tabula-py failed %s: %s", pdf_path.name, exc)

    return tables


# ── XLSX raw-table extractor ──────────────────────────────────────────────

def _find_tabel1_header_row(raw_df: pd.DataFrame) -> int:
    """
    Find the row index where Tabel 1 header lives.
    Looks for a row containing "JANUARI" or "BULAN" (case-insensitive).
    Falls back to the row with the most hits from the header keyword set.
    """
    header_kws = {"wisman", "kunjungan", "negara", "jumlah"}

    for i in range(min(20, len(raw_df))):
        row_text = " ".join(str(v).lower() for v in raw_df.iloc[i].values)
        if "januari" in row_text or "bulan" in row_text:
            return i

    # Fallback: best-scoring row on header keywords
    best_row, best_hits = 0, 0
    for i in range(min(20, len(raw_df))):
        row_text = " ".join(str(v).lower() for v in raw_df.iloc[i].values)
        hits = sum(1 for kw in header_kws if kw in row_text)
        if hits > best_hits:
            best_hits, best_row = hits, i
    return best_row


def _extract_xlsx_tables(xlsx_path: Path) -> list[pd.DataFrame]:
    """
    Load all sheets from an XLSX/XLS file.
    Prioritises sheets whose name contains Tabel-1-related keywords.
    For each sheet: auto-detects header row, forward-fills merged cells.
    """
    tables: list[pd.DataFrame] = []
    sheet_kws = {"tabel 1", "tabel1", "rekap", "wisman", "kunjungan"}

    try:
        xl = pd.ExcelFile(xlsx_path, engine="openpyxl")
    except Exception:
        try:
            xl = pd.ExcelFile(xlsx_path, engine="xlrd")
        except Exception as exc:
            log.warning("  Cannot open %s: %s", xlsx_path.name, exc)
            return tables

    # Prioritise relevant sheets; keep order
    priority  = [s for s in xl.sheet_names
                 if any(kw in s.lower() for kw in sheet_kws)]
    remaining = [s for s in xl.sheet_names if s not in priority]
    sheet_order = priority + remaining

    for sheet in sheet_order:
        try:
            raw = pd.read_excel(xl, sheet_name=sheet, header=None, dtype=str)
            raw = raw.dropna(how="all")
            if raw.empty:
                continue

            hdr_row = _find_tabel1_header_row(raw)
            df = pd.read_excel(xl, sheet_name=sheet, header=hdr_row, dtype=str)
            df = df.dropna(how="all")
            if df.empty:
                continue

            # Forward-fill merged cells in first 4 columns
            df.iloc[:, : min(4, df.shape[1])] = (
                df.iloc[:, : min(4, df.shape[1])].ffill()
            )

            # Only keep sheet if it scores as a potential Tabel 1
            if _score_as_tabel1(df) >= 1:
                df["_sheet"] = sheet
                tables.append(df)
        except Exception as exc:
            log.warning("  Sheet '%s' in %s: %s", sheet, xlsx_path.name, exc)

    return tables


# ── Main Kemenpar loader ──────────────────────────────────────────────────

def load_kemenpar_dynamic(raw_dir: Path) -> pd.DataFrame:
    """
    Discover → extract raw tables → find Tabel 1 → parse rows →
    save kemenpar_wisman_combined.csv → return UNIFIED_COLS frame.
    """
    file_list = _discover_kemenpar_files(raw_dir)
    if not file_list:
        return pd.DataFrame(columns=UNIFIED_COLS)

    pdf_count  = sum(1 for f, _, _ in file_list if f.suffix.lower() == ".pdf")
    xlsx_count = len(file_list) - pdf_count
    log.info("Kemenpar files — PDF: %d  XLSX: %d", pdf_count, xlsx_count)

    all_rows:     list[pd.DataFrame] = []
    failed_files: list[str]          = []

    for fpath, tahun_hint, bulan_hint in file_list:
        ext = fpath.suffix.lower()
        log.info("  %s  (tahun=%s  bulan_hint=%s)", fpath.name, tahun_hint, bulan_hint)

        if tahun_hint is None:
            log.warning("  %s: cannot determine tahun from folder — skipping.", fpath.name)
            failed_files.append(fpath.name)
            continue

        try:
            raw_tables  = (_extract_all_pdf_tables(fpath) if ext == ".pdf"
                           else _extract_xlsx_tables(fpath))
            file_format = "pdf" if ext == ".pdf" else "xlsx"
        except Exception as exc:
            log.warning("  %s: read error — %s", fpath.name, exc)
            failed_files.append(fpath.name)
            continue

        if not raw_tables:
            log.warning("  %s: no tables found.", fpath.name)
            failed_files.append(fpath.name)
            continue

        tabel1 = _find_tabel1(raw_tables)
        if tabel1 is None:
            log.warning(
                "  %s: Tabel 1 not identified (tried %d table(s)).",
                fpath.name, len(raw_tables),
            )
            failed_files.append(fpath.name)
            continue

        log.info("  %s: Tabel 1 found (%d rows × %d cols).",
                 fpath.name, *tabel1.shape)

        parsed = _parse_tabel1_rows(
            tabel1, tahun_hint, bulan_hint, file_format, fpath.name
        )
        if parsed.empty:
            log.warning("  %s: Tabel 1 parsed but 0 usable rows.", fpath.name)
            failed_files.append(fpath.name)
        else:
            all_rows.append(parsed)
            log.info("  %s: %d rows extracted.", fpath.name, len(parsed))

    # ------------------------------------------------------------------
    # Assemble, sort, deduplicate, save
    # ------------------------------------------------------------------
    if not all_rows:
        log.warning("Kemenpar: no usable data from any file.")
        _print_kemenpar_summary(file_list, pdf_count, xlsx_count,
                                pd.DataFrame(), failed_files)
        return pd.DataFrame(columns=UNIFIED_COLS)

    kp = (pd.concat(all_rows, ignore_index=True)
            .sort_values(["tahun", "bulan_num"], na_position="last")
            .drop_duplicates(subset=["tahun", "bulan_num", "_file"])
            .reset_index(drop=True))

    # Ensure all numeric columns are float
    for col in _KP_NUMERIC_COLS:
        if col in kp.columns:
            kp[col] = pd.to_numeric(kp[col], errors="coerce")

    kp.to_csv(KEMENPAR_COMBINED, index=False, encoding="utf-8-sig")
    log.info("Saved -> %s  (%d rows)", KEMENPAR_COMBINED.name, len(kp))

    _print_kemenpar_summary(file_list, pdf_count, xlsx_count, kp, failed_files)

    # ------------------------------------------------------------------
    # Map to UNIFIED_COLS
    # Each row becomes one record representing a month's aggregate data.
    # review_text encodes all pintu masuk values for downstream use.
    # ------------------------------------------------------------------
    def _row_to_text(r: pd.Series) -> str:
        parts = [f"periode: {r.get('periode', '')}"]
        for col in _KP_NUMERIC_COLS:
            val = r.get(col)
            if pd.notna(val) and val != 0:
                try:
                    parts.append(f"{col}: {int(val):,}")
                except (ValueError, TypeError):
                    parts.append(f"{col}: {val}")
        parts.append(f"({r.get('file_format', '')})")
        return "; ".join(parts)

    # For destination mapping, each pintu masuk row maps to its primary dest
    _PINTU_DEST = {
        "ngurah_rai_bali":          ("Bali (General)",   "Bali"),
        "soetta_banten":            ("Unknown",          "Other"),
        "bil_ntb":                  ("Mandalika Lombok", "Super Priority"),
        "sam_ratulangi_sulut":      ("Likupang",         "Super Priority"),
        "sultan_hasanuddin_sulsel": ("Unknown",          "Other"),
        "total_seluruh_pintu":      ("Unknown",          "Other"),
    }

    # Melt into long format so each pintu masuk becomes its own row
    id_cols  = ["tahun", "bulan_num", "periode", "bulan",
                "file_format", "sumber", "_file"]
    val_cols = [c for c in _KP_NUMERIC_COLS if c in kp.columns]

    melted = kp.melt(
        id_vars=[c for c in id_cols if c in kp.columns],
        value_vars=val_cols,
        var_name="pintu_masuk",
        value_name="jumlah_wisman",
    ).dropna(subset=["jumlah_wisman"])
    melted = melted[melted["jumlah_wisman"] > 0]

    dest_lookup = melted["pintu_masuk"].map(
        lambda p: _PINTU_DEST.get(p, ("Unknown", "Other"))
    )

    unified = pd.DataFrame({
        "data_source":          "kemenpar",
        "destination_name":     dest_lookup.apply(lambda x: x[0]),
        "destination_category": dest_lookup.apply(lambda x: x[1]),
        "rating":               melted["jumlah_wisman"],
        "review_text":          melted.apply(
            lambda r: (f"Kemenpar: {int(r['jumlah_wisman']):,} wisman "
                       f"via {r['pintu_masuk']} — {r.get('periode','')} "
                       f"({r.get('file_format','')})"),
            axis=1,
        ),
        "review_date":          melted.get("periode", ""),
        "reviewer_info":        melted["pintu_masuk"],
        "extra":                melted.get("file_format", ""),
    })

    return unified[UNIFIED_COLS]


# ── Summary printer ───────────────────────────────────────────────────────

def _print_kemenpar_summary(
    file_list:    list[tuple[Path, int | None, str | None]],
    pdf_count:    int,
    xlsx_count:   int,
    kp:           pd.DataFrame,
    failed_files: list[str],
) -> None:
    SEP = "-" * 64
    print(f"\n{SEP}")
    print("  KEMENPAR TABEL 1 — EXTRACTION SUMMARY")
    print(SEP)

    # Files per year
    year_groups: dict[str, list[str]] = {}
    for fpath, tahun, bulan in file_list:
        yr = str(tahun) if tahun else "unknown"
        year_groups.setdefault(yr, []).append(
            f"{fpath.name}  [bulan_hint={bulan or '?'}]"
        )
    print(f"\n  Files found : {len(file_list)}  (PDF: {pdf_count}  XLSX: {xlsx_count})")
    for yr in sorted(year_groups):
        print(f"  {yr} ({len(year_groups[yr])} file(s)):")
        for fn in year_groups[yr]:
            print(f"    * {fn}")

    if not kp.empty:
        periode_col   = kp["periode"] if "periode" in kp.columns else pd.Series(dtype=str)
        periode_valid = periode_col.replace("", pd.NA).dropna()
        dr = (periode_valid.min(), periode_valid.max()) if not periode_valid.empty else ("—", "—")
        print(f"\n  Total rows  : {len(kp)}")
        print(f"  Periode     : {dr[0]}  ->  {dr[1]}")

        # Sample first 5 rows
        sample_cols = ["periode", "bulan",
                       "ngurah_rai_bali", "bil_ntb",
                       "sam_ratulangi_sulut", "total_seluruh_pintu"]
        show = [c for c in sample_cols if c in kp.columns]
        if show:
            print("\n  Sample (first 5 rows):")
            print(kp[show].head().to_string(index=False))
    else:
        print("\n  Total rows  : 0")

    if failed_files:
        print(f"\n  Failed / skipped ({len(failed_files)}):")
        for f in failed_files:
            print(f"    FAIL: {f}")
    else:
        print("\n  Failed / skipped : none")
    print(SEP)


# ---------------------------------------------------------------------------
# Google Trends loader
# ---------------------------------------------------------------------------
def load_trends(path: Path) -> pd.DataFrame:
    df = pd.read_csv(path, encoding="utf-8-sig", low_memory=False)
    log.info("  google_trends raw rows: %d", len(df))
    date_col = "date" if "date" in df.columns else df.columns[0]
    kw_cols  = [c for c in df.columns if c != date_col]
    rows = []
    for _, row in df.iterrows():
        for kw in kw_cols:
            dest_name, dest_cat = resolve_destination(kw)
            rows.append({
                "data_source":          "google_trends",
                "destination_name":     dest_name,
                "destination_category": dest_cat,
                "rating":               row.get(kw, pd.NA),
                "review_text":          f"Google Trends interest index for '{kw}'",
                "review_date":          row.get(date_col, ""),
                "reviewer_info":        kw,
                "extra":                "",
            })
    return pd.DataFrame(rows, columns=UNIFIED_COLS)


# ---------------------------------------------------------------------------
# Source registry (fixed-path review sources)
# ---------------------------------------------------------------------------
REVIEW_SOURCES = [
    {"key": "gmaps",         "path": RAW_DIR / "gmaps_reviews.csv",
     "loader": load_gmaps,        "required": True},
    {"key": "tripadvisor",   "path": RAW_DIR / "tripadvisor_reviews.csv",
     "loader": load_tripadvisor,  "required": True},
    {"key": "googleplay",    "path": RAW_DIR / "googleplay_reviews.csv",
     "loader": load_googleplay,   "required": True},
    {"key": "google_trends", "path": RAW_DIR / "google_trends_destinations.csv",
     "loader": load_trends,       "required": False},
]


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
def main():
    log.info("Data merger started.")

    frames:      list[pd.DataFrame] = []
    load_report: dict[str, dict]    = {}

    # --- Fixed-path review sources ---
    for src in REVIEW_SOURCES:
        key  = src["key"]
        path = src["path"]
        if not path.exists():
            if src["required"]:
                raise FileNotFoundError(f"Required source not found: {path}")
            log.warning("Optional file not found (skipping): %s", path.name)
            load_report[key] = {"status": "skipped", "raw": 0}
            continue
        log.info("Loading %s …", path.name)
        try:
            df = src["loader"](path)
            frames.append(df)
            load_report[key] = {"status": "ok", "raw": len(df)}
            log.info("  -> %d rows from %s", len(df), key)
        except Exception as exc:
            log.exception("Failed to load %s: %s", key, exc)
            load_report[key] = {"status": "error", "raw": 0}

    # --- BPS: glob bps_wisman_*.csv ---
    log.info("Loading BPS (glob: bps_wisman_*.csv) …")
    try:
        bps_df = load_bps_all(RAW_DIR)
        if not bps_df.empty:
            frames.append(bps_df)
            load_report["bps"] = {"status": "ok", "raw": len(bps_df)}
        else:
            load_report["bps"] = {"status": "skipped", "raw": 0}
    except Exception as exc:
        log.exception("Failed to load BPS: %s", exc)
        load_report["bps"] = {"status": "error", "raw": 0}

    # --- Kemenpar: Tabel 1 extractor ---
    log.info("Loading Kemenpar Tabel 1 (data/raw/kemenpar/YYYY/) …")
    try:
        kemenpar_df = load_kemenpar_dynamic(RAW_DIR)
        if not kemenpar_df.empty:
            frames.append(kemenpar_df)
            load_report["kemenpar"] = {"status": "ok", "raw": len(kemenpar_df)}
        else:
            load_report["kemenpar"] = {"status": "skipped", "raw": 0}
    except Exception as exc:
        log.exception("Failed to load Kemenpar: %s", exc)
        load_report["kemenpar"] = {"status": "error", "raw": 0}

    if not frames:
        log.error("No data loaded. Exiting.")
        return

    # ------------------------------------------------------------------
    # Merge & clean
    # ------------------------------------------------------------------
    log.info("Merging %d source frames …", len(frames))
    combined = pd.concat(frames, ignore_index=True)
    log.info("Combined rows before cleaning: %d", len(combined))

    combined["rating"]      = pd.to_numeric(combined["rating"], errors="coerce")
    combined["review_text"] = combined["review_text"].astype(str).str.strip()
    combined["review_date"] = combined["review_date"].astype(str).str.strip()

    before = len(combined)
    combined = combined[
        combined["review_text"].notna()
        & (combined["review_text"] != "")
        & (combined["review_text"].str.lower() != "nan")
    ]
    log.info("Dropped %d empty review_text rows.", before - len(combined))

    before = len(combined)
    combined = combined.drop_duplicates(
        subset=["data_source", "destination_name", "review_text"]
    )
    log.info("Dropped %d duplicate rows.", before - len(combined))

    combined = combined.reset_index(drop=True)
    log.info("Final combined rows: %d", len(combined))

    combined.to_csv(OUT_CSV, index=False, encoding="utf-8-sig")
    log.info("Saved -> %s", OUT_CSV)

    # ------------------------------------------------------------------
    # Final summary
    # ------------------------------------------------------------------
    SEP = "=" * 65
    print(f"\n{SEP}")
    print("  DATA MERGER — FINAL SUMMARY")
    print(SEP)

    print(f"\n  {'Source':<18} {'Raw rows':>10}  {'Status'}")
    print("  " + "-" * 40)
    for key, info in load_report.items():
        print(f"  {key:<18} {info['raw']:>10}  {info['status']}")

    print(f"\n  {'data_source':<18} {'After clean':>12}")
    print("  " + "-" * 33)
    for src_name, grp in combined.groupby("data_source"):
        print(f"  {src_name:<18} {len(grp):>12}")
    print(f"  {'TOTAL':<18} {len(combined):>12}")

    review_sources = ["gmaps", "tripadvisor", "googleplay"]
    rev_df = combined[combined["data_source"].isin(review_sources)]
    if not rev_df.empty:
        print(f"\n  {'Destination':<28} {'Category':<18} {'Reviews':>8}")
        print("  " + "-" * 58)
        dest_counts = (
            rev_df.groupby(["destination_name", "destination_category"])
            .size()
            .reset_index(name="count")
            .sort_values("count", ascending=False)
        )
        for _, row in dest_counts.iterrows():
            print(f"  {row['destination_name']:<28} "
                  f"{row['destination_category']:<18} "
                  f"{row['count']:>8}")

    print(f"\n  Output -> {OUT_CSV}")
    print(f"  Size   -> {OUT_CSV.stat().st_size / 1024:.1f} KB")
    print(SEP)

    log.info("Data merger finished. Total rows: %d", len(combined))


if __name__ == "__main__":
    main()
