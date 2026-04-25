# Schema Reference

This file is a quick contract summary. See the
[README table section](./README.md#core-tables-public-contract) for usage details.

## Primary published datasets

| Path | Granularity | Notes |
|---|---|---|
| `aggregations/wells_map_layer.parquet` | 1 row per mapped well (`api10`) | map rendering + status |
| `aggregations/wells_profile.parquet` | 1 row per mapped well (`api10`) | well metadata + fit stats |
| `well_production/district_<NN>.parquet` | monthly rows by well/completion | large, district-partitioned |
| `decline_fits/district_<NN>.parquet` | fit rows by completion | district-partitioned |
| `fit_status/district_<NN>.parquet` | fit diagnostics | district-partitioned |
| `anomaly_flags/district_<NN>.parquet` | anomaly diagnostics | district-partitioned |
| `field_type_curves_district/district_<NN>.parquet` | field-level summaries | district-partitioned |
| `peer_stats/peer_stats.parquet` | peer aggregates | single file |

## Join keys and conventions

- Canonical well key for public outputs: **`api10`**
- District column: **`district_no`** (`01`, `02`, ..., `14`)
- Monthly production columns use **`cycle_year` + `cycle_month`**
- File format: Parquet (UTF-8)

## Important columns

### `wells_map_layer`
`api10, district_no, lon, lat, oil_gas_code, last_prod_year, last_prod_month, tier, is_producing, color_r, color_g, color_b, color_a, size_px`

### `wells_profile`
`api10, district_no, lease_no, well_no, county_name, operator_name, lease_name, field_no, field_name, oil_gas_code, tier, eur_30yr, qi, di, b, t0, r_squared, flag_type, severity, confidence, mixed_type, last_prod_year, last_prod_month, prod_current, is_producing, lon, lat`

### `well_production/district_<NN>`
`api10, oil_gas_code, district_no, lease_no, well_no, field_no, tier, cycle_year, cycle_month, oil_vol, gas_vol`
