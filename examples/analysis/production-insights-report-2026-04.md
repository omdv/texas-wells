# Texas Production Insights Report (Public Data)

**Date executed:** 2026-04-25  
**Data source:** `https://data.texas-wells.com/releases/latest/texas_rrc.duckdb`  
**Reproducible SQL pack:** [`../analysis/texas_production_insights.sql`](../analysis/texas_production_insights.sql)

## Scope and caveat

This analysis was executed directly against the public pointer DuckDB and focuses on **well-level modeled output** (`well_production`) plus public aggregate views.

Important coverage caveat for 2025:
- `well_production`: **1,387.5 MMbbl oil**, **6,113.5 Bcf gas**
- `district_monthly_production`: **2,043.3 MMbbl oil**, **13,417.8 Bcf gas**
- Well-level coverage vs district aggregate: **67.9% oil**, **45.6% gas**

So insights below are robust for the public well-level universe, not full statewide official totals.

## Dataset footprint

- `well_production` rows: **105,923,992**
- Distinct producing wells: **592,058**
- Production date range: **1993-01 to 2026-01**
- `wells_profile` rows: **675,522**

## Key findings

1. **Production is highly concentrated geographically.**
   - In the well-level universe, District 10 contributes **77.4% of 2025 oil** and **33.3% of 2025 gas**.
   - District 06 is gas-heavy (**32.3% gas share**, only **0.8% oil share**).

2. **Very new wells dominate current supply.**
   - Wells first producing in **2021+** contribute **73.7% of 2025 oil** and **62.9% of 2025 gas**, despite being a minority of active wells.

3. **Oil has shifted to treadmill-like dependence on new wells.**
   - Oil share from wells age <=2 years: **24.2% (2010) -> 61.8% (2025)**.
   - Oil share from wells age 15+ years: **31.5% -> 8.2%**.

4. **Per-well concentration has risen sharply.**
   - Top 10% of oil wells: **61.4% (2010) -> 82.0% (2025)** of annual output.
   - Top 10% of gas wells: **57.7% -> 78.0%**.

5. **Decline shape matters materially beyond initial rate.**
   - Holding `qi` band fixed, low-`di` wells have far higher median EUR.
   - Low-`di` vs high-`di` median EUR ratios:
     - Oil: **1.28x to 14.47x** across qi quintiles
     - Gas: **2.13x to 6.86x**

6. **Realized year-2 retention confirms the decline-shape effect.**
   - Ratio `(months 13-24)/(months 1-12)` is consistently higher for low-`di` wells.
   - Low-`di` vs high-`di` retention ratio:
     - Oil: **1.59x to 2.16x**
     - Gas: **1.40x to 1.93x**

7. **District lifecycle archetypes differ strongly.**
   - 2021-23 oil cohorts:
     - District 10: high first-year volume (median ~96.9k bbl) but lower retention (~0.459)
     - District 11: low first-year volume (~1.2k bbl) but high retention (~0.908)
   - Similar high-IP / steeper-decline pattern appears in major gas districts.

8. **Peer-adjusted performance is clustered by operator-field, not random.**
   - Normalizing each well vs district-field median EUR:
     - Oil operator-field p90/p10 spread implies ~**4.77x** performance gap.
     - Gas spread implies ~**2.08x**.

9. **Forecastability is much stronger for gas than oil in this public fit set.**
   - Fit rate from `fit_status`:
     - Oil: **50.0% FIT**
     - Gas: **79.3% FIT**
   - Oil NOFIT is heavily driven by `fit_failed` and `insufficient_history`.

10. **Anomaly classes carry operational signal.**
    - Gas `under_only` wells show lower producing rate (**29.9%**) and low median current output (**51**) vs gas `none` (**39.6%**, **549**).
    - Oil `over_only` wells are highly active (**88.3% producing**) with elevated median current production (**76.6** vs **21.5** for `none`).

## Production-engineering implications

- Prioritize **decline-shape-aware ranking** (`di`, retention) over raw IP-only ranking.
- Track **concentration risk** (top 1% / top 10% output shares) as a core KPI.
- Use **district archetype strategies** (high-IP fast-decline vs low-IP long-tail systems).
- Gate forecasts by **fit confidence**, especially for lower-fit oil districts.
- Integrate anomaly classes into **surveillance and intervention triggers**.

---

To reproduce all figures/tables in this report, run:

- [`../analysis/texas_production_insights.sql`](../analysis/texas_production_insights.sql)
- See [`../analysis/README.md`](../analysis/README.md)
