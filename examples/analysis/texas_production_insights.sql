-- Texas production insights (public dataset)
-- Executed originally on 2026-04-25 against releases/latest pointer DB.

PRAGMA threads=8;
INSTALL httpfs;
LOAD httpfs;
ATTACH 'https://data.texas-wells.com/releases/latest/texas_rrc.duckdb' AS txrrc;

-- =============================================================
-- 1) Universe and footprint
-- =============================================================
SELECT
  COUNT(*) AS well_production_rows,
  COUNT(DISTINCT api10) AS producing_wells,
  MIN(MAKE_DATE(cycle_year, cycle_month, 1)) AS min_month,
  MAX(MAKE_DATE(cycle_year, cycle_month, 1)) AS max_month
FROM txrrc.public.well_production;

SELECT COUNT(*) AS wells_profile_rows
FROM txrrc.public.wells_profile;

-- =============================================================
-- 2) Coverage check: well_production vs district_monthly_production (2025)
-- =============================================================
WITH wp AS (
  SELECT SUM(oil_vol) AS oil_wp, SUM(gas_vol) AS gas_wp
  FROM txrrc.public.well_production
  WHERE cycle_year = 2025
), dm AS (
  SELECT SUM(oil_bbl) AS oil_dm, SUM(gas_mcf) AS gas_dm
  FROM txrrc.public.district_monthly_production
  WHERE cycle_year = 2025
)
SELECT
  ROUND(wp.oil_wp / 1e6, 1) AS oil_wp_mmbbl,
  ROUND(dm.oil_dm / 1e6, 1) AS oil_dm_mmbbl,
  ROUND(100 * wp.oil_wp / dm.oil_dm, 1) AS oil_coverage_pct,
  ROUND(wp.gas_wp / 1e6, 1) AS gas_wp_bcf,
  ROUND(dm.gas_dm / 1e6, 1) AS gas_dm_bcf,
  ROUND(100 * wp.gas_wp / dm.gas_dm, 1) AS gas_coverage_pct
FROM wp, dm;

-- District-level coverage diagnostics
WITH wp AS (
  SELECT district_no, SUM(oil_vol) AS oil_wp, SUM(gas_vol) AS gas_wp
  FROM txrrc.public.well_production
  WHERE cycle_year = 2025
  GROUP BY 1
), dm AS (
  SELECT district_no, SUM(oil_bbl) AS oil_dm, SUM(gas_mcf) AS gas_dm
  FROM txrrc.public.district_monthly_production
  WHERE cycle_year = 2025
  GROUP BY 1
)
SELECT
  dm.district_no,
  ROUND(100 * wp.oil_wp / NULLIF(dm.oil_dm, 0), 1) AS oil_coverage_pct,
  ROUND(100 * wp.gas_wp / NULLIF(dm.gas_dm, 0), 1) AS gas_coverage_pct
FROM dm
JOIN wp USING (district_no)
ORDER BY oil_coverage_pct ASC;

-- =============================================================
-- 3) 2025 district production shares (well-level universe)
-- =============================================================
WITH y AS (
  SELECT
    district_no,
    SUM(CASE WHEN cycle_year = 2025 THEN oil_vol END) AS oil_2025,
    SUM(CASE WHEN cycle_year = 2025 THEN gas_vol END) AS gas_2025
  FROM txrrc.public.well_production
  GROUP BY 1
), t AS (
  SELECT SUM(oil_2025) AS t_oil, SUM(gas_2025) AS t_gas FROM y
)
SELECT
  district_no,
  ROUND(oil_2025 / 1e6, 1) AS oil_2025_mmbbl,
  ROUND(100 * oil_2025 / t_oil, 1) AS oil_share_pct,
  ROUND(gas_2025 / 1e6, 1) AS gas_2025_bcf,
  ROUND(100 * gas_2025 / t_gas, 1) AS gas_share_pct
FROM y, t
ORDER BY oil_2025 DESC;

-- =============================================================
-- 4) 2025 production contribution by first-production vintage
-- =============================================================
WITH first_prod AS (
  SELECT api10, MIN(cycle_year) AS first_year
  FROM txrrc.public.well_production
  GROUP BY 1
), y AS (
  SELECT
    api10,
    SUM(CASE WHEN cycle_year = 2025 THEN oil_vol ELSE 0 END) AS oil_2025,
    SUM(CASE WHEN cycle_year = 2025 THEN gas_vol ELSE 0 END) AS gas_2025
  FROM txrrc.public.well_production
  GROUP BY 1
), j AS (
  SELECT
    y.api10,
    first_year,
    oil_2025,
    gas_2025,
    CASE
      WHEN first_year <= 2005 THEN '<=2005'
      WHEN first_year BETWEEN 2006 AND 2015 THEN '2006-2015'
      WHEN first_year BETWEEN 2016 AND 2020 THEN '2016-2020'
      ELSE '2021+'
    END AS vintage_bucket
  FROM y
  JOIN first_prod USING (api10)
  WHERE oil_2025 > 0 OR gas_2025 > 0
)
SELECT
  vintage_bucket,
  COUNT(*) AS n_wells,
  ROUND(SUM(oil_2025) / 1e6, 1) AS oil_mmbbl,
  ROUND(100 * SUM(oil_2025) / SUM(SUM(oil_2025)) OVER (), 1) AS oil_share_pct,
  ROUND(SUM(gas_2025) / 1e6, 1) AS gas_bcf,
  ROUND(100 * SUM(gas_2025) / SUM(SUM(gas_2025)) OVER (), 1) AS gas_share_pct
FROM j
GROUP BY 1
ORDER BY CASE vintage_bucket
  WHEN '<=2005' THEN 1
  WHEN '2006-2015' THEN 2
  WHEN '2016-2020' THEN 3
  ELSE 4
END;

-- =============================================================
-- 5) Age dependence trend: 2010 vs 2025
-- =============================================================
WITH first_prod AS (
  SELECT api10, MIN(cycle_year) AS first_year
  FROM txrrc.public.well_production
  GROUP BY 1
), annual AS (
  SELECT
    cycle_year,
    oil_gas_code,
    api10,
    SUM(CASE WHEN oil_gas_code = 'O' THEN oil_vol ELSE gas_vol END) AS vol
  FROM txrrc.public.well_production
  WHERE cycle_year IN (2010, 2025)
  GROUP BY 1, 2, 3
), j AS (
  SELECT
    a.cycle_year,
    a.oil_gas_code,
    a.vol,
    a.cycle_year - f.first_year AS well_age
  FROM annual a
  JOIN first_prod f USING (api10)
)
SELECT
  cycle_year,
  oil_gas_code,
  ROUND(100 * SUM(CASE WHEN well_age <= 2 THEN vol ELSE 0 END) / SUM(vol), 1) AS share_age_0_2,
  ROUND(100 * SUM(CASE WHEN well_age <= 5 THEN vol ELSE 0 END) / SUM(vol), 1) AS share_age_0_5,
  ROUND(100 * SUM(CASE WHEN well_age >= 15 THEN vol ELSE 0 END) / SUM(vol), 1) AS share_age_15_plus
FROM j
GROUP BY 1, 2
ORDER BY oil_gas_code, cycle_year;

-- =============================================================
-- 6) Concentration trend: top 1% and top 10% wells (2010 vs 2025)
-- =============================================================
WITH annual AS (
  SELECT
    cycle_year,
    oil_gas_code,
    api10,
    SUM(CASE WHEN oil_gas_code = 'O' THEN oil_vol ELSE gas_vol END) AS vol
  FROM txrrc.public.well_production
  WHERE cycle_year IN (2010, 2025)
  GROUP BY 1, 2, 3
  HAVING vol > 0
), ranked AS (
  SELECT
    cycle_year,
    oil_gas_code,
    vol,
    ROW_NUMBER() OVER (PARTITION BY cycle_year, oil_gas_code ORDER BY vol DESC)::DOUBLE AS rn,
    COUNT(*) OVER (PARTITION BY cycle_year, oil_gas_code)::DOUBLE AS n,
    SUM(vol) OVER (PARTITION BY cycle_year, oil_gas_code) AS total,
    SUM(vol) OVER (
      PARTITION BY cycle_year, oil_gas_code
      ORDER BY vol DESC
      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cum
  FROM annual
)
SELECT
  cycle_year,
  oil_gas_code,
  ROUND(MAX(CASE WHEN rn = CEIL(0.01 * n) THEN 100 * cum / total END), 1) AS top1_share_pct,
  ROUND(MAX(CASE WHEN rn = CEIL(0.10 * n) THEN 100 * cum / total END), 1) AS top10_share_pct
FROM ranked
GROUP BY 1, 2
ORDER BY oil_gas_code, cycle_year;

-- =============================================================
-- 7) Decline-shape effect on EUR: low di vs high di within qi quintile
-- =============================================================
WITH base AS (
  SELECT oil_gas_code, qi, di, eur_30yr
  FROM txrrc.public.wells_profile
  WHERE qi > 0 AND di > 0 AND eur_30yr > 0
), q AS (
  SELECT
    *,
    NTILE(5) OVER (PARTITION BY oil_gas_code ORDER BY qi) AS qi_quint
  FROM base
), d AS (
  SELECT
    *,
    NTILE(3) OVER (PARTITION BY oil_gas_code, qi_quint ORDER BY di) AS di_terc
  FROM q
), agg AS (
  SELECT
    oil_gas_code,
    qi_quint,
    di_terc,
    MEDIAN(eur_30yr) AS med_eur
  FROM d
  GROUP BY 1, 2, 3
)
SELECT
  l.oil_gas_code,
  l.qi_quint,
  ROUND(l.med_eur, 0) AS med_eur_low_di,
  ROUND(h.med_eur, 0) AS med_eur_high_di,
  ROUND(l.med_eur / h.med_eur, 2) AS eur_ratio_low_vs_high_di
FROM agg l
JOIN agg h
  ON l.oil_gas_code = h.oil_gas_code
 AND l.qi_quint = h.qi_quint
WHERE l.di_terc = 1
  AND h.di_terc = 3
ORDER BY 1, 2;

-- =============================================================
-- 8) Realized retention effect: (13-24mo)/(1-12mo), low di vs high di
-- =============================================================
WITH first_m AS (
  SELECT api10, MIN(cycle_year * 12 + cycle_month) AS first_ym
  FROM txrrc.public.well_production
  GROUP BY 1
), monthly AS (
  SELECT
    p.api10,
    p.oil_gas_code,
    (p.cycle_year * 12 + p.cycle_month) - f.first_ym + 1 AS mob,
    CASE WHEN p.oil_gas_code = 'O' THEN p.oil_vol ELSE p.gas_vol END AS vol
  FROM txrrc.public.well_production p
  JOIN first_m f USING (api10)
), wl AS (
  SELECT
    api10,
    ANY_VALUE(oil_gas_code) AS oil_gas_code,
    MAX(mob) AS max_mob,
    SUM(CASE WHEN mob <= 12 THEN vol ELSE 0 END) AS vol_12,
    SUM(CASE WHEN mob BETWEEN 13 AND 24 THEN vol ELSE 0 END) AS vol_13_24
  FROM monthly
  GROUP BY 1
), base AS (
  SELECT
    p.api10,
    p.oil_gas_code,
    p.qi,
    p.di,
    wl.vol_13_24 / NULLIF(wl.vol_12, 0) AS retention_ratio
  FROM txrrc.public.wells_profile p
  JOIN wl USING (api10)
  WHERE p.qi > 0 AND p.di > 0 AND wl.max_mob >= 24 AND wl.vol_12 > 0
), q AS (
  SELECT
    *,
    NTILE(5) OVER (PARTITION BY oil_gas_code ORDER BY qi) AS qi_quint
  FROM base
), d AS (
  SELECT
    *,
    NTILE(3) OVER (PARTITION BY oil_gas_code, qi_quint ORDER BY di) AS di_terc
  FROM q
), agg AS (
  SELECT
    oil_gas_code,
    qi_quint,
    di_terc,
    MEDIAN(retention_ratio) AS med_retention
  FROM d
  GROUP BY 1, 2, 3
)
SELECT
  l.oil_gas_code,
  l.qi_quint,
  ROUND(l.med_retention, 3) AS med_ret_low_di,
  ROUND(h.med_retention, 3) AS med_ret_high_di,
  ROUND(l.med_retention / h.med_retention, 2) AS retention_ratio_low_vs_high
FROM agg l
JOIN agg h
  ON l.oil_gas_code = h.oil_gas_code
 AND l.qi_quint = h.qi_quint
WHERE l.di_terc = 1
  AND h.di_terc = 3
ORDER BY 1, 2;

-- =============================================================
-- 9) Lifecycle archetypes for 2021-2023 cohorts (oil)
-- =============================================================
WITH first_m AS (
  SELECT api10, MIN(cycle_year * 12 + cycle_month) AS first_ym
  FROM txrrc.public.well_production
  GROUP BY 1
), m AS (
  SELECT
    p.api10,
    p.district_no,
    (p.cycle_year * 12 + p.cycle_month) - f.first_ym + 1 AS mob,
    CAST(FLOOR((f.first_ym - 1) / 12) AS INT) AS first_year,
    p.oil_vol
  FROM txrrc.public.well_production p
  JOIN first_m f USING (api10)
  WHERE p.oil_gas_code = 'O'
), wl AS (
  SELECT
    api10,
    ANY_VALUE(district_no) AS district_no,
    ANY_VALUE(first_year) AS first_year,
    MAX(mob) AS max_mob,
    SUM(CASE WHEN mob <= 12 THEN oil_vol ELSE 0 END) AS oil_12,
    SUM(CASE WHEN mob BETWEEN 13 AND 24 THEN oil_vol ELSE 0 END) AS oil_13_24
  FROM m
  GROUP BY 1
), y AS (
  SELECT district_no, SUM(oil_vol) AS oil_2025
  FROM txrrc.public.well_production
  WHERE cycle_year = 2025 AND oil_gas_code = 'O'
  GROUP BY 1
), filt AS (
  SELECT
    wl.*,
    y.oil_2025,
    wl.oil_13_24 / NULLIF(wl.oil_12, 0) AS ret_13_24
  FROM wl
  JOIN y USING (district_no)
  WHERE wl.first_year BETWEEN 2021 AND 2023
    AND wl.max_mob >= 24
    AND wl.oil_12 > 0
)
SELECT
  district_no,
  ROUND(ANY_VALUE(oil_2025) / 1e6, 1) AS oil_2025_mmbbl,
  COUNT(*) AS n_wells_2021_23,
  ROUND(MEDIAN(oil_12), 0) AS med_oil_first12,
  ROUND(MEDIAN(ret_13_24), 3) AS med_ret_13_24
FROM filt
GROUP BY 1
HAVING COUNT(*) >= 200
ORDER BY ANY_VALUE(oil_2025) DESC;

-- =============================================================
-- 10) Lifecycle archetypes for 2021-2023 cohorts (gas)
-- =============================================================
WITH first_m AS (
  SELECT api10, MIN(cycle_year * 12 + cycle_month) AS first_ym
  FROM txrrc.public.well_production
  GROUP BY 1
), m AS (
  SELECT
    p.api10,
    p.district_no,
    (p.cycle_year * 12 + p.cycle_month) - f.first_ym + 1 AS mob,
    CAST(FLOOR((f.first_ym - 1) / 12) AS INT) AS first_year,
    p.gas_vol
  FROM txrrc.public.well_production p
  JOIN first_m f USING (api10)
  WHERE p.oil_gas_code = 'G'
), wl AS (
  SELECT
    api10,
    ANY_VALUE(district_no) AS district_no,
    ANY_VALUE(first_year) AS first_year,
    MAX(mob) AS max_mob,
    SUM(CASE WHEN mob <= 12 THEN gas_vol ELSE 0 END) AS gas_12,
    SUM(CASE WHEN mob BETWEEN 13 AND 24 THEN gas_vol ELSE 0 END) AS gas_13_24
  FROM m
  GROUP BY 1
), y AS (
  SELECT district_no, SUM(gas_vol) AS gas_2025
  FROM txrrc.public.well_production
  WHERE cycle_year = 2025 AND oil_gas_code = 'G'
  GROUP BY 1
), filt AS (
  SELECT
    wl.*,
    y.gas_2025,
    wl.gas_13_24 / NULLIF(wl.gas_12, 0) AS ret_13_24
  FROM wl
  JOIN y USING (district_no)
  WHERE wl.first_year BETWEEN 2021 AND 2023
    AND wl.max_mob >= 24
    AND wl.gas_12 > 0
)
SELECT
  district_no,
  ROUND(ANY_VALUE(gas_2025) / 1e6, 1) AS gas_2025_bcf,
  COUNT(*) AS n_wells_2021_23,
  ROUND(MEDIAN(gas_12), 0) AS med_gas_first12,
  ROUND(MEDIAN(ret_13_24), 3) AS med_ret_13_24
FROM filt
GROUP BY 1
HAVING COUNT(*) >= 150
ORDER BY ANY_VALUE(gas_2025) DESC;

-- =============================================================
-- 11) Peer-adjusted operator-field spread (EUR residual vs field median)
-- =============================================================
WITH base AS (
  SELECT api10, district_no, field_no, operator_name, oil_gas_code, eur_30yr
  FROM txrrc.public.wells_profile
  WHERE eur_30yr > 0
    AND field_no IS NOT NULL
    AND operator_name IS NOT NULL
), field_ref AS (
  SELECT
    district_no,
    field_no,
    oil_gas_code,
    MEDIAN(eur_30yr) AS field_med_eur,
    COUNT(*) AS n_field_wells
  FROM base
  GROUP BY 1, 2, 3
  HAVING COUNT(*) >= 200
), wells AS (
  SELECT
    b.api10,
    b.oil_gas_code,
    b.operator_name,
    b.field_no,
    LN(b.eur_30yr) - LN(f.field_med_eur) AS log_resid
  FROM base b
  JOIN field_ref f USING (district_no, field_no, oil_gas_code)
), grp AS (
  SELECT
    oil_gas_code,
    operator_name,
    field_no,
    COUNT(*) AS n_wells,
    AVG(log_resid) AS avg_log_resid
  FROM wells
  GROUP BY 1, 2, 3
  HAVING COUNT(*) >= 50
)
SELECT
  oil_gas_code,
  COUNT(*) AS n_groups,
  ROUND(QUANTILE_CONT(avg_log_resid, 0.9), 3) AS p90_log_resid,
  ROUND(QUANTILE_CONT(avg_log_resid, 0.1), 3) AS p10_log_resid,
  ROUND(EXP(QUANTILE_CONT(avg_log_resid, 0.9) - QUANTILE_CONT(avg_log_resid, 0.1)), 2) AS p90_p10_eur_ratio
FROM grp
GROUP BY 1;

-- Optional: well exposure to strongly positive/negative groups
WITH base AS (
  SELECT api10, district_no, field_no, operator_name, oil_gas_code, eur_30yr
  FROM txrrc.public.wells_profile
  WHERE eur_30yr > 0
    AND field_no IS NOT NULL
    AND operator_name IS NOT NULL
), field_ref AS (
  SELECT district_no, field_no, oil_gas_code, MEDIAN(eur_30yr) AS field_med_eur
  FROM base
  GROUP BY 1, 2, 3
  HAVING COUNT(*) >= 200
), wells AS (
  SELECT
    b.api10,
    b.oil_gas_code,
    b.operator_name,
    b.field_no,
    LN(b.eur_30yr) - LN(f.field_med_eur) AS log_resid
  FROM base b
  JOIN field_ref f USING (district_no, field_no, oil_gas_code)
), grp AS (
  SELECT
    oil_gas_code,
    operator_name,
    field_no,
    COUNT(*) AS n_wells,
    AVG(log_resid) AS avg_log_resid
  FROM wells
  GROUP BY 1, 2, 3
  HAVING COUNT(*) >= 50
), wells2 AS (
  SELECT w.oil_gas_code, w.api10, g.avg_log_resid
  FROM wells w
  JOIN grp g USING (oil_gas_code, operator_name, field_no)
)
SELECT
  oil_gas_code,
  COUNT(*) AS n_wells,
  ROUND(100 * AVG(CASE WHEN avg_log_resid >= 0.2 THEN 1 ELSE 0 END), 1) AS pct_in_strong_positive_groups,
  ROUND(100 * AVG(CASE WHEN avg_log_resid <= -0.2 THEN 1 ELSE 0 END), 1) AS pct_in_strong_negative_groups
FROM wells2
GROUP BY 1;

-- =============================================================
-- 12) Fit reliability diagnostics
-- =============================================================
SELECT
  oil_gas_code,
  COUNT(*) AS n_rows,
  ROUND(100 * AVG(CASE WHEN fit_status = 'FIT' THEN 1 ELSE 0 END), 1) AS fit_rate_pct,
  ROUND(100 * AVG(CASE WHEN fit_status = 'NOFIT' AND nofit_reason = 'fit_failed' THEN 1 ELSE 0 END), 1) AS nofit_fit_failed_pct,
  ROUND(100 * AVG(CASE WHEN fit_status = 'NOFIT' AND nofit_reason = 'insufficient_history' THEN 1 ELSE 0 END), 1) AS nofit_insufficient_history_pct,
  ROUND(100 * AVG(CASE WHEN fit_status = 'NOFIT' AND nofit_reason = 'non_declining' THEN 1 ELSE 0 END), 1) AS nofit_non_declining_pct
FROM txrrc.public.fit_status
GROUP BY 1;

-- District-level oil fit-rate (largest oil districts)
SELECT
  district_no,
  COUNT(*) AS n_rows,
  ROUND(100 * AVG(CASE WHEN fit_status = 'FIT' THEN 1 ELSE 0 END), 1) AS fit_rate_pct,
  ROUND(100 * AVG(CASE WHEN fit_status = 'NOFIT' AND nofit_reason = 'fit_failed' THEN 1 ELSE 0 END), 1) AS nofit_fit_failed_pct,
  ROUND(100 * AVG(CASE WHEN fit_status = 'NOFIT' AND nofit_reason = 'insufficient_history' THEN 1 ELSE 0 END), 1) AS nofit_insufficient_history_pct
FROM txrrc.public.fit_status
WHERE oil_gas_code = 'O'
GROUP BY 1
HAVING COUNT(*) >= 10000
ORDER BY fit_rate_pct ASC;

-- =============================================================
-- 13) Anomaly class signal vs current producing state
-- =============================================================
WITH af AS (
  SELECT
    district_no,
    lease_no,
    well_no,
    oil_gas_code,
    SUM(CASE WHEN flag_type = 'underperforming' THEN 1 ELSE 0 END) AS n_under,
    SUM(CASE WHEN flag_type = 'overperforming' THEN 1 ELSE 0 END) AS n_over
  FROM txrrc.public.anomaly_flags
  GROUP BY 1, 2, 3, 4
), j AS (
  SELECT
    wp.oil_gas_code,
    wp.is_producing,
    wp.prod_current,
    CASE
      WHEN af.n_under IS NULL AND af.n_over IS NULL THEN 'none'
      WHEN af.n_under > 0 AND af.n_over = 0 THEN 'under_only'
      WHEN af.n_over > 0 AND af.n_under = 0 THEN 'over_only'
      ELSE 'mixed'
    END AS anomaly_class
  FROM txrrc.public.wells_profile wp
  LEFT JOIN af USING (district_no, lease_no, well_no, oil_gas_code)
)
SELECT
  oil_gas_code,
  anomaly_class,
  COUNT(*) AS n_wells,
  ROUND(100 * AVG(CASE WHEN is_producing THEN 1 ELSE 0 END), 1) AS producing_pct,
  ROUND(MEDIAN(prod_current), 1) AS median_prod_current
FROM j
GROUP BY 1, 2
ORDER BY oil_gas_code, anomaly_class;
