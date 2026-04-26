# Research Plan (Production Engineering)

**Context:** Public Texas Wells dataset (`data.texas-wells.com`)  
**Created from prompt:** production-engineering research request (April 2026)

## 1) Objective and scope

Identify **non-trivial structural drivers** of Texas production performance (not just top producers), with outputs that are useful for production engineering decisions.

Primary outcomes:
- Early-life signals that predict long-run output (`eur_30yr`, decline shape)
- Peer-adjusted outperformance/underperformance
- Regime shifts and stress indicators
- Inventory quality concentration

## 2) Data model to use

Core datasets:
- `well_production/district_<NN>.parquet`
- `aggregations/wells_profile.parquet`
- `decline_fits/district_<NN>.parquet`
- `fit_status/district_<NN>.parquet`
- `anomaly_flags/district_<NN>.parquet`
- `field_type_curves_district/district_<NN>.parquet`
- `peer_stats/peer_stats.parquet`
- `aggregations/district_monthly_production.parquet`

Conventions:
- Join key: `api10`
- Geography: `district_no`, `field_no`
- Time: `cycle_year`, `cycle_month`

## 3) Hypotheses

1. Decline-shape segmentation (`di`, `b`) explains performance beyond initial rate (`qi`).
2. Peer-adjusted outperformance clusters by operator/field and is not random.
3. Anomaly flags contain leading stress/momentum signal.
4. District growth can mask quality dispersion in well cohorts.
5. Vintage effects are nonlinear (step-changes, not smooth trend).

## 4) Analytical workstreams

### A) Canonical analysis mart
Build reproducible views/tables for:
- monthly production lifecycle
- well metadata + decline parameters
- fit diagnostics + anomaly features
- peer reference statistics

### B) Lifecycle analysis
For each well:
- months-on-production
- first-12 and second-12 month output
- retention profile and tail behavior

Deliverables:
- half-life/retention distributions
- district archetypes (high-IP fast-decline vs low-IP stable)

### C) Peer-adjusted scoring
Compute residual performance against controlled peer baselines:
- district/field/oil-gas context
- operator-field group effects

Deliverables:
- positive/negative execution clusters
- spread metrics and concentration by group

### D) Decline-fit reliability
Use `fit_status`, `r_squared`, and NOFIT reasons to classify forecast reliability.

Deliverables:
- confidence tiers by commodity and district
- risk-aware forecast guidance

### E) Regime/concentration risk
Quantify production concentration dynamics:
- top 1% / top 10% contribution
- age dependence of output (new vs legacy wells)

Deliverables:
- treadmill dependence indicators
- fragility/concentration monitoring KPIs

## 5) Quality controls

- Distinguish well-level modeled universe from district-level aggregate totals.
- Treat oil/gas separately (`oil_gas_code`).
- Exclude immature wells where relevant (e.g., <24 months for retention metrics).
- Use robust summaries (median/quantiles) for skewed production data.
- Report caveats with each major insight.

## 6) Deliverables

- Final insights report (quantified findings + caveats)
- Reproducible SQL pack
- Analysis index documentation and links
