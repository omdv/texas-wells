# Texas RRC Public Data

#### [Texas Wells Explorer](https://texas-wells.com) | [Data Directory](https://data.texas-wells.com)

This repository documents the **public data contract** for Texas Wells.

Data is published as Parquet files on Cloudflare R2 and exposed through a
release pointer (`latest.json`) plus a release manifest (`manifest.json`).

---

## Quick start

### 1) Discover current release

```bash
curl -s https://data.texas-wells.com/latest.json | jq
```

Current shape:

```json
{
  "version": "2026.04.0",
  "released_at": "2026-04-24T23:22:28.168681+00:00",
  "release_path": "latest",
  "tables": [
    "aggregations",
    "anomaly_flags",
    "decline_fits",
    "field_type_curves_district",
    "fit_status",
    "peer_stats",
    "well_production"
  ],
  "data_cutoff": { "year": 2026, "month": 1 }
}
```

### 2) Resolve release base URL

Use this rule:

- if `latest.json.base_url` exists: use it directly
- else: `https://data.texas-wells.com/releases/${release_path}`

For the example above, release base is:

`https://data.texas-wells.com/releases/latest`

### 3) Read release manifest

```bash
curl -s https://data.texas-wells.com/releases/latest/manifest.json | jq
```

Manifest includes file checksums, bytes, `data_cutoff`, and `download_date`.

---

## Data layout

All published data lives under the release base:

- `aggregations/`
  - `wells_map_layer.parquet`
  - `wells_profile.parquet`
  - `district_overview_stats.parquet`
  - `field_type_curve_summary.parquet`
  - `district_monthly_production.parquet`
- `well_production/district_<NN>.parquet`
- `decline_fits/district_<NN>.parquet`
- `fit_status/district_<NN>.parquet`
- `anomaly_flags/district_<NN>.parquet`
- `field_type_curves_district/district_<NN>.parquet`
- `peer_stats/peer_stats.parquet`
- `manifest.json`

District files currently cover RRC districts:
`01, 02, 03, 04, 05, 06, 07, 08, 09, 10, 11, 13, 14`

---

## DuckDB usage

### Option A: Query Parquet directly

```python
import duckdb
import httpx

host = "https://data.texas-wells.com"
meta = httpx.get(f"{host}/latest.json", timeout=30).json()
base = meta.get("base_url") or f"{host}/releases/{meta['release_path']}"

con = duckdb.connect(database=":memory:")
con.execute("INSTALL httpfs; LOAD httpfs;")

sql = f"""
SELECT api10, oil_gas_code, eur_30yr, county_name
FROM read_parquet('{base}/aggregations/wells_profile.parquet')
WHERE eur_30yr IS NOT NULL
ORDER BY eur_30yr DESC
LIMIT 20
"""
for row in con.execute(sql).fetchall():
    print(row)
```

### Option B: Pointer database

Canonical pointer DB URL:
`https://data.texas-wells.com/releases/latest/texas_rrc.duckdb`

```sql
INSTALL httpfs;
LOAD httpfs;
ATTACH 'https://data.texas-wells.com/releases/latest/texas_rrc.duckdb' AS txrrc;
SELECT * FROM txrrc.public.wells_profile LIMIT 10;
```

---

## Core tables (public contract)

### `aggregations/wells_map_layer.parquet`
Map-optimized well points (rendering attributes + status).

Key columns: `api10`, `district_no`, `lon`, `lat`, `oil_gas_code`,
`last_prod_year`, `last_prod_month`, `tier`, `is_producing`, `color_*`, `size_px`.

### `aggregations/wells_profile.parquet`
Well profile and decline-fit metadata.

Key columns: `api10`, `district_no`, `lease_no`, `well_no`, `county_name`,
`operator_name`, `lease_name`, `field_no`, `field_name`, `oil_gas_code`,
`tier`, `eur_30yr`, `qi`, `di`, `b`, `t0`, `r_squared`,
`flag_type`, `severity`, `confidence`, `mixed_type`,
`last_prod_year`, `last_prod_month`, `prod_current`, `is_producing`, `lon`, `lat`.

### `well_production/district_<NN>.parquet`
Monthly per-well production by district.

Columns: `api10`, `oil_gas_code`, `district_no`, `lease_no`, `well_no`,
`field_no`, `tier`, `cycle_year`, `cycle_month`, `oil_vol`, `gas_vol`.

### `decline_fits/district_<NN>.parquet`
Decline parameters and EUR per completion.

### `fit_status/district_<NN>.parquet`
Fit quality/status diagnostics.

### `anomaly_flags/district_<NN>.parquet`
Anomaly flags and severity metrics.

### `field_type_curves_district/district_<NN>.parquet`
District-level field type curve quantiles.

### `peer_stats/peer_stats.parquet`
Peer benchmarks by district / field / lease grouping.

### Other aggregations
- `aggregations/district_overview_stats.parquet`
- `aggregations/field_type_curve_summary.parquet`
- `aggregations/district_monthly_production.parquet`

---

## Example queries

More examples are available in [`QUERIES.md`](./QUERIES.md).

These SQL examples assume you attached the pointer database first (Option B):
```sql
INSTALL httpfs;
LOAD httpfs;
ATTACH 'https://data.texas-wells.com/releases/latest/texas_rrc.duckdb' AS txrrc;
```

### Top EUR wells

```sql
SELECT api10, oil_gas_code, eur_30yr, county_name
FROM txrrc.public.wells_profile
WHERE eur_30yr IS NOT NULL
ORDER BY eur_30yr DESC
LIMIT 25;
```

### Latest **non-zero** statewide oil/gas month

```sql
WITH b AS (
  SELECT cycle_year, cycle_month, oil_bbl, gas_mcf
  FROM txrrc.public.district_monthly_production
), latest AS (
  SELECT cycle_year, cycle_month
  FROM b
  GROUP BY 1,2
  HAVING SUM(COALESCE(oil_bbl, 0) + COALESCE(gas_mcf, 0)) > 0
  ORDER BY cycle_year DESC, cycle_month DESC
  LIMIT 1
)
SELECT
  l.cycle_year,
  l.cycle_month,
  SUM(b.oil_bbl) AS oil_bbl,
  SUM(b.gas_mcf) AS gas_mcf
FROM b
JOIN latest l USING (cycle_year, cycle_month)
GROUP BY 1,2;
```

### District production series (single district)

```sql
SELECT
  cycle_year,
  cycle_month,
  SUM(oil_vol) AS oil_vol,
  SUM(gas_vol) AS gas_vol
FROM txrrc.public.well_production
WHERE district_no = '08'
GROUP BY 1,2
ORDER BY 1,2;
```

---

## Analysis

You can point an agent of your choice to pointer duckdb to run an analysis. An example of production-engineering research:
- Insights report: [`examples/production-insights-report-2026-04.md`](./examples/production-insights-report-2026-04.md)
- Reproducible SQL pack: [`analysis/texas_production_insights.sql`](./analysis/texas_production_insights.sql)

---


## Legal and attribution

- This dataset is **derived** from publicly available source data published by the
  **Texas Railroad Commission (RRC)**.
- The original source records remain attributable to / controlled by the Texas RRC.
- Texas Wells is an independent project and is **not affiliated with or endorsed by**
  the Texas RRC.
- This dataset is provided **as-is** for analysis and research. For regulatory, legal,
  or compliance use, verify values against official Texas RRC systems and records.
