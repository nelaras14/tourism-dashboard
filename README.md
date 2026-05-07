# Smart Tourism Dashboard — Indonesia

ML research project analyzing **Quality Tourism vs Mass Tourism** across six priority destinations in Indonesia using sentiment analysis (SVM) and K-Means clustering.

## Target Destinations

| Destination | Province |
|---|---|
| Canggu | Bali |
| Ubud | Bali |
| Labuan Bajo | East Nusa Tenggara |
| Mandalika | Lombok, NTB |
| Danau Toba | North Sumatra |
| Likupang | North Sulawesi |

## Data Sources

- **Google Maps** — visitor reviews and ratings (BeautifulSoup / Selenium)
- **Twitter/X** — public tourism-related tweets (snscrape)
- **Google Trends** — search interest over time (pytrends)

## Methods

- **Sentiment Analysis** — Support Vector Machine (SVM) on review/tweet text
- **Clustering** — K-Means to segment tourism patterns (quality vs mass)
- **Dashboard** — Interactive R Shiny app for visualization

## Project Structure

```
tourism-dashboard/
│
├── data/
│   ├── raw/            # Raw scraped data (CSV, JSON) — not committed
│   └── processed/      # Cleaned & feature-engineered datasets
│
├── scripts/            # Python data collection & preprocessing
│   └── (scraping scripts for Google Maps, Twitter, Google Trends)
│
├── R/                  # R analysis scripts
│   └── (SVM training, K-Means clustering, EDA)
│
├── dashboard/          # R Shiny application
│   └── (app.R or ui.R + server.R)
│
├── requirements.txt    # Python dependencies
└── README.md
```

## Setup

### Python environment

```bash
pip install -r requirements.txt
```

### R packages

```r
install.packages(c(
  "shiny", "shinydashboard",
  "ggplot2", "plotly", "leaflet",
  "DT", "dplyr", "tidyr", "readr",
  "scales", "forcats", "RColorBrewer", "base64enc",
  "e1071", "randomForest", "cluster", "factoextra",
  "tidytext", "SnowballC"
))
```

## Usage

1. Run scraping scripts in `scripts/` to populate `data/raw/`
2. Run preprocessing scripts to generate `data/processed/`
3. Run R analysis scripts in `R/` for SVM and clustering models
4. Launch Shiny dashboard from `dashboard/`
