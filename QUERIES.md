# Query Examples

Full context is in [README](./README.md#example-queries). These are copy/paste snippets.

## Resolve current release base (Python)

```python
import httpx

host = "https://data.texas-wells.com"
meta = httpx.get(f"{host}/latest.json", timeout=30).json()
base = meta.get("base_url") or f"{host}/releases/{meta['release_path']}"
print(base)
```

## DuckDB setup (direct Parquet)

```python
import duckdb

con = duckdb.connect(database=":memory:")
con.execute("INSTALL httpfs; LOAD httpfs;")
```


## DuckDB setup (pointer database)

```sql
INSTALL httpfs;
LOAD httpfs;
ATTACH 'https://data.texas-wells.com/releases/latest/texas_rrc.duckdb' AS txrrc;
SELECT COUNT(*) FROM txrrc.public.wells_profile;
```
## Top wells by EUR

```sql
SELECT api10, oil_gas_code, eur_30yr, county_name
FROM txrrc.public.wells_profile
WHERE eur_30yr IS NOT NULL
ORDER BY eur_30yr DESC
LIMIT 25;
```

## Production trend for one API10

```sql
SELECT
  cycle_year,
  cycle_month,
  MAX(oil_vol) AS oil_vol,
  MAX(gas_vol) AS gas_vol
FROM txrrc.public.well_production
WHERE district_no = '08'
  AND api10 = '4200134514'
GROUP BY 1,2
ORDER BY 1,2;
```

## Latest statewide oil/gas month (non-zero)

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

## Top operators by latest production

```sql
SELECT
  operator_name,
  COUNT(*) AS wells,
  SUM(COALESCE(prod_current, 0)) AS latest_total
FROM txrrc.public.wells_profile
WHERE operator_name IS NOT NULL
GROUP BY 1
ORDER BY latest_total DESC
LIMIT 20;
```

## Performance tips

- Read only needed columns (avoid `SELECT *`).
- Filter to a district file when possible (`well_production/district_XX.parquet`).
- Use aggregation tables under `aggregations/` for fast dashboards.
