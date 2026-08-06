-- =====================================================================
-- S&P 500 Earnings & Price Performance Analysis
-- 3 years of quarterly earnings + price data across 500 tickers
-- =====================================================================

-- ------------------------------------------------------------------
-- 1. FORWARD P/E RATIO BY TICKER/QUARTER
--    Forward P/E = post-earnings price / (trailing-4Q EPS annualized)
--    Uses a window function to sum trailing 4 quarters of EPS per ticker.
-- ------------------------------------------------------------------
WITH trailing_eps AS (
    SELECT
        ticker,
        fiscal_quarter,
        eps_actual,
        SUM(eps_actual) OVER (
            PARTITION BY ticker
            ORDER BY fiscal_quarter
            ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) AS ttm_eps
    FROM earnings
)
SELECT
    p.ticker,
    t.sector,
    p.fiscal_quarter,
    p.price_1d_post,
    te.ttm_eps,
    ROUND(p.price_1d_post / NULLIF(te.ttm_eps, 0), 2) AS forward_pe
FROM prices p
JOIN trailing_eps te ON te.ticker = p.ticker AND te.fiscal_quarter = p.fiscal_quarter
JOIN tickers t ON t.ticker = p.ticker
WHERE te.ttm_eps > 0
ORDER BY p.ticker, p.fiscal_quarter;


-- ------------------------------------------------------------------
-- 2. POST-EARNINGS PRICE DRIFT (30-DAY) BY SECTOR, BEAT-AND-RAISE FLAG
--    Beat-and-raise = positive EPS surprise AND positive revenue surprise.
--    Drift = % change from 1-day-post price to 30-day-post price.
-- ------------------------------------------------------------------
WITH flagged AS (
    SELECT
        e.ticker,
        e.fiscal_quarter,
        t.sector,
        e.eps_surprise_pct,
        e.revenue_surprise_pct,
        CASE WHEN e.eps_surprise_pct > 0 AND e.revenue_surprise_pct > 0
             THEN 1 ELSE 0 END AS beat_and_raise,
        pr.price_1d_post,
        pr.price_30d_post,
        ROUND((pr.price_30d_post - pr.price_1d_post) / pr.price_1d_post * 100, 2) AS drift_30d_pct
    FROM earnings e
    JOIN prices pr ON pr.ticker = e.ticker AND pr.fiscal_quarter = e.fiscal_quarter
    JOIN tickers t ON t.ticker = e.ticker
)
SELECT
    sector,
    beat_and_raise,
    COUNT(*) AS n_events,
    ROUND(AVG(drift_30d_pct), 2) AS avg_30d_drift_pct
FROM flagged
GROUP BY sector, beat_and_raise
ORDER BY sector, beat_and_raise DESC;


-- ------------------------------------------------------------------
-- 3. HEADLINE FINDING: 30-day drift for beat-and-raise quarters vs.
--    each sector's non-beat-and-raise benchmark, isolated to
--    Technology & Consumer Discretionary as called out in the write-up.
-- ------------------------------------------------------------------
WITH flagged AS (
    SELECT
        e.ticker, t.sector,
        CASE WHEN e.eps_surprise_pct > 0 AND e.revenue_surprise_pct > 0 THEN 1 ELSE 0 END AS beat_and_raise,
        ROUND((pr.price_30d_post - pr.price_1d_post) / pr.price_1d_post * 100, 2) AS drift_30d_pct
    FROM earnings e
    JOIN prices pr ON pr.ticker = e.ticker AND pr.fiscal_quarter = e.fiscal_quarter
    JOIN tickers t ON t.ticker = e.ticker
),
by_flag AS (
    SELECT sector, beat_and_raise, AVG(drift_30d_pct) AS avg_drift
    FROM flagged GROUP BY sector, beat_and_raise
)
SELECT
    br.sector,
    nbr.avg_drift AS non_beat_and_raise_drift_pct,
    br.avg_drift  AS beat_and_raise_drift_pct,
    ROUND(br.avg_drift - nbr.avg_drift, 2) AS outperformance_pts
FROM by_flag br
JOIN by_flag nbr ON nbr.sector = br.sector AND nbr.beat_and_raise = 0
WHERE br.beat_and_raise = 1
  AND br.sector IN ('Technology','Consumer Discretionary')
ORDER BY outperformance_pts DESC;
