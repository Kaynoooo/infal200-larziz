# Logisud Tracker

Delivery tracking for Logisud, a regional transport and logistics company: a web page and a JSON API on top of PostgreSQL, with delivery photos stored on disk or on Amazon S3.

## Requirements

- Python >=3.12
- PostgreSQL >=16

## Run

```bash
python -m venv .venv
source .venv/bin/activate
pip install .

export DATABASE_URL=postgresql://logisud:logisud@localhost:5432/logisud

logisud
```

The application listens on port `8000`.  
It creates its schema at startup and exits if the database is still unreachable after `DATABASE_CONNECT_TIMEOUT` seconds.

## Configuration

Every setting is read from the environment, or from a `.env` file in the working directory.

| Variable | Default | Description |
| --- | --- | --- |
| `DATABASE_URL` | `postgresql://logisud:logisud@localhost:5432/logisud` | PostgreSQL connection string |
| `DATABASE_CONNECT_TIMEOUT` | `30` | Seconds to wait for the database at startup |
| `DATABASE_POOL_MIN_SIZE` | `1` | Minimum connections kept open |
| `DATABASE_POOL_MAX_SIZE` | `10` | Maximum connections per worker |
| `HOST` | `0.0.0.0` | Listening address |
| `PORT` | `8000` | Listening port |
| `WORKERS` | `2` | Worker processes |
| `LOG_LEVEL` | `INFO` | `DEBUG`, `INFO`, `WARNING` or `ERROR` |
| `STORAGE_DIR` | `storage` | Directory for delivery photos when `S3_BUCKET` is unset, relative to the working directory; it must be writable |
| `S3_BUCKET` | unset | Bucket for delivery photos; when set, photos go to S3 instead of `STORAGE_DIR` |
| `AWS_REGION` | `us-east-1` | Region of the bucket |
| `APP_TITLE` | `Logisud Tracker` | Title shown on the page |
| `APP_VERSION` | `1.0.0` | Version shown on the page |
| `LOAD_ENDPOINT_ENABLED` | `false` | Exposes `POST /api/load/cpu` for load tests |
| `METRICS_REFRESH_INTERVAL` | `15` | Seconds between refreshes of the business metrics |

Each photo is stored under a key of the form `photos/<delivery id>/<random name>`: a file below `STORAGE_DIR`, or an object in `S3_BUCKET`.

S3 credentials follow the standard AWS chain: environment variables, shared credentials file, or the instance profile.

Logs are written to standard output, one JSON object per line.

## HTTP interface

| Method | Path | Description |
| --- | --- | --- |
| GET | `/` | Web page |
| GET | `/health/live` | 200 while the process is running |
| GET | `/health/ready` | 200 when the database answers, 503 otherwise |
| GET | `/metrics` | Prometheus metrics |
| GET | `/api/info` | Title, version, hostname, database host, photo storage (`disk` or `s3`) |
| GET | `/api/stats` | Delivery counts by status |
| GET | `/api/deliveries` | List; query parameters `status`, `limit` (1–200), `offset` |
| POST | `/api/deliveries` | Create |
| GET | `/api/deliveries/{id}` | Read |
| PATCH | `/api/deliveries/{id}` | Change status |
| PUT | `/api/deliveries/{id}/photo` | Upload a photo (multipart field `file`, 5 MB max) |
| GET | `/api/deliveries/{id}/photo` | Download link for the photo; with S3, a temporary link valid for `expires_in` seconds |
| GET | `/api/deliveries/{id}/photo/file` | The photo, when stored on disk |
| POST | `/api/load/cpu?duration_ms=500` | Burns CPU, only when `LOAD_ENDPOINT_ENABLED=true` |

Interactive API documentation is served at `/docs`.

## Metrics

| Metric | Type | Labels |
| --- | --- | --- |
| `http_requests_total` | counter | `method`, `route`, `status` |
| `http_request_duration_seconds` | histogram | `method`, `route` |
| `logisud_deliveries` | gauge | `status` |
| `logisud_database_ready` | gauge | |

Only these series are exported. With several workers, `/metrics` adds up the series from every worker of the instance; the workers share them through a temporary directory, which must be writable.

## Data

`data/onprem-dump.sql` is a plain SQL dump of the production database currently hosted on premises: schema and 500 deliveries, five of them with a photo.  
`data/onprem-storage/` is a copy of the production server's `STORAGE_DIR`, with those photos.

## Development

```bash
pip install -e ".[dev]"
ruff check .
ruff format --check .
mypy
pytest
```

Tests need a PostgreSQL database; set `TEST_DATABASE_URL`, default `postgresql://logisud:logisud@localhost:5432/logisud_test`.  
They are skipped when it is unreachable.
