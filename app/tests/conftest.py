import os
from collections.abc import AsyncIterator

import psycopg
import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from logisud.config import Settings
from logisud.main import create_app

TEST_DATABASE_URL = os.getenv("TEST_DATABASE_URL", "postgresql://logisud:logisud@localhost:5432/logisud_test")


def _database_available() -> bool:
    try:
        with psycopg.connect(TEST_DATABASE_URL, connect_timeout=2):
            return True
    except psycopg.OperationalError:
        return False


@pytest.fixture(scope="session")
def settings(tmp_path_factory: pytest.TempPathFactory) -> Settings:
    if not _database_available():
        pytest.skip(f"PostgreSQL is not reachable at {TEST_DATABASE_URL}")

    return Settings(
        database_url=TEST_DATABASE_URL,
        database_connect_timeout=5,
        load_endpoint_enabled=True,
        storage_dir=tmp_path_factory.mktemp("storage"),
        s3_bucket=None,
        metrics_refresh_interval=0.1,
    )


@pytest.fixture(scope="session")
async def app(settings: Settings) -> AsyncIterator[FastAPI]:
    application = create_app(settings)

    async with application.router.lifespan_context(application):
        yield application


@pytest.fixture
async def client(app: FastAPI) -> AsyncIterator[AsyncClient]:
    async with app.state.database.connection() as conn:
        await conn.execute("TRUNCATE deliveries RESTART IDENTITY")

    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as http:
        yield http


@pytest.fixture
def delivery_payload() -> dict[str, object]:
    return {"customer": "Agrimat", "origin_city": "Lyon", "destination_city": "Lille", "weight_kg": 42.5}
