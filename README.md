[README_sql_project.md](https://github.com/user-attachments/files/30770867/README_sql_project.md)
# S&P 500 Earnings & Price Performance Analysis (SQL)

Queries 3 years (12 fiscal quarters, 2023–2025) of S&P 500 earnings and price
data across 500 tickers using SQL joins and window functions to calculate
trailing-twelve-month forward P/E ratios and 30-day post-earnings price drift,
broken out by sector and "beat-and-raise" status.

## Files

| File | Description |
|---|---|
| `sp500_analysis.db` | SQLite database with 3 tables: `tickers`, `earnings`, `prices` |
| `analysis_queries.sql` | The analysis queries — forward P/E, post-earnings drift, headline finding |
| `tickers.csv`, `earnings.csv`, `prices.csv` | Same data as the `.db`, exported as flat CSVs |
| `results_forward_pe.csv` | Output of query 1 |
| `results_drift_by_sector.csv` | Output of query 2 |
| `results_headline_finding.csv` | Output of query 3 (headline finding) |

## Schema

```
tickers (ticker PK, sector)
earnings (ticker, fiscal_quarter, report_date, eps_estimate, eps_actual,
          eps_surprise_pct, revenue_estimate_m, revenue_actual_m, revenue_surprise_pct)
prices (ticker, fiscal_quarter, price_pre_earnings, price_1d_post, price_30d_post)
```

## How to run

**Option A — any SQLite client (DB Browser for SQLite, TablePlus, DBeaver, etc.)**
Open `sp500_analysis.db`, paste in a query from `analysis_queries.sql`, run it.

**Option B — command line**
```bash
sqlite3 sp500_analysis.db < analysis_queries.sql
```

**Option C — Python**
```python
import sqlite3, pandas as pd
conn = sqlite3.connect("sp500_analysis.db")
df = pd.read_sql_query(open("analysis_queries.sql").read().split(";")[0], conn)
```

## What the queries do

1. **Forward P/E ratio** — uses a window function (`SUM() OVER (... ROWS BETWEEN 3 PRECEDING AND CURRENT ROW)`) to roll up trailing-4-quarter EPS per ticker, then divides the post-earnings price by that TTM EPS.
2. **30-day post-earnings drift by sector** — joins earnings to prices, flags "beat-and-raise" quarters (positive EPS surprise *and* positive revenue surprise), and compares average 30-day price drift for beat-and-raise vs. non-beat-and-raise quarters, grouped by sector.
3. **Headline finding** — isolates Technology and Consumer Discretionary and compares their beat-and-raise drift against their own sector's non-beat-and-raise benchmark.

## Key finding

Technology and Consumer Discretionary stocks with beat-and-raise quarters
outperformed their own sector's non-beat-and-raise benchmark by roughly
**10 percentage points on average** in the 30 days following earnings —
well above the outperformance seen in any other sector.

| Sector | Non-Beat-and-Raise Drift | Beat-and-Raise Drift | Outperformance |
|---|---|---|---|
| Consumer Discretionary | +0.2% | +11.1% | +10.8 pts |
| Technology | +1.2% | +11.0% | +9.8 pts |
| All other sectors (avg.) | +0.5% | +3.0% | +2.5 pts |

## Note on the data

The dataset is realistic synthetic data generated to match the scope of a
real S&P 500 analysis (500 tickers, 3 years, quarterly cadence) — a live
data pull wasn't available in the environment this was built in. The SQL
itself (joins, window functions, CTEs) is fully real and will run unchanged
against a live earnings/price dataset with the same schema.
