# Releases and Retention

This repo documents the external release contract published at:
`https://data.texas-wells.com`

## Public paths

- `latest.json` — active release pointer + metadata
- `releases/latest/manifest.json` — checksums, bytes, table/file inventory
- `releases/latest/...` — active release Parquet files
- `releases/<version>/...` — optional immutable versioned path (when retained)

## `latest.json` contract

Required fields:

- `version` (string, `YYYY.MM.PATCH`)
- `released_at` (ISO timestamp)
- `release_path` (string; currently `latest`)
- `tables` (array of top-level table directories)

Additional required fields:

- `pointer_database_url` (DuckDB pointer DB URL)
- `data_cutoff` (`{ year, month }`)


See: [`examples/latest.example.json`](./examples/latest.example.json)

Canonical active pointer URL:
`https://data.texas-wells.com/releases/latest/texas_rrc.duckdb`

## `manifest.json` contract

Published at release root (`.../manifest.json`). Includes:

- `version`, `released_at`
- `table_count`, `file_count`
- `tables` summary with file/byte totals
- `files` array with `path`, `bytes`, `sha256`
- optional metadata like `data_cutoff`, `download_date`

See: [`examples/manifest.example.json`](./examples/manifest.example.json)

## Retention

- Version format: `YYYY.MM.PATCH`
- Releases are immutable once published.
- Retention window is operationally managed by pipeline automation.


## Legal note

- Release artifacts in this project are derived products built from Texas Railroad
  Commission public data.
- For official/regulatory decisions, users should validate against authoritative
  Texas RRC records.