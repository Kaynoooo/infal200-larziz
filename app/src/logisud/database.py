import logging
from collections.abc import AsyncGenerator, Mapping, Sequence
from contextlib import asynccontextmanager
from importlib.resources import files
from typing import Any
from urllib.parse import urlsplit

import psycopg
from psycopg.rows import DictRow, dict_row
from psycopg_pool import AsyncConnectionPool, PoolTimeout

logger = logging.getLogger(__name__)

Params = Sequence[Any] | Mapping[str, Any]

_MIGRATION_LOCK_ID = 7_120_301


class Database:
    def __init__(self, url: str, min_size: int, max_size: int, connect_timeout: float) -> None:
        self._url = url
        self._connect_timeout = connect_timeout
        self._pool: AsyncConnectionPool[psycopg.AsyncConnection[DictRow]] = AsyncConnectionPool(
            url,
            min_size=min_size,
            max_size=max_size,
            open=False,
            kwargs={"row_factory": dict_row},
            connection_class=psycopg.AsyncConnection[DictRow],
        )

    @property
    def host(self) -> str | None:
        return urlsplit(self._url).hostname

    async def open(self) -> None:
        logger.info("connecting to database", extra={"database_host": self.host})
        await self._pool.open(wait=True, timeout=self._connect_timeout)
        await self.migrate()

    async def close(self) -> None:
        await self._pool.close()

    async def migrate(self) -> None:
        schema = files("logisud").joinpath("schema.sql").read_text(encoding="utf-8")

        async with self._pool.connection() as conn, conn.transaction():
            await conn.execute("SELECT pg_advisory_xact_lock(%s)", (_MIGRATION_LOCK_ID,))
            await conn.execute(schema)

    @asynccontextmanager
    async def connection(self) -> AsyncGenerator[psycopg.AsyncConnection[DictRow]]:
        async with self._pool.connection() as conn:
            yield conn

    async def fetch_one(self, query: str, params: Params = ()) -> DictRow | None:
        async with self.connection() as conn:
            cursor = await conn.execute(query, params)

            return await cursor.fetchone()

    async def fetch_all(self, query: str, params: Params = ()) -> list[DictRow]:
        async with self.connection() as conn:
            cursor = await conn.execute(query, params)

            return await cursor.fetchall()

    async def is_ready(self) -> bool:
        try:
            async with self._pool.connection(timeout=2) as conn:
                await conn.execute("SELECT 1")
        except (psycopg.Error, PoolTimeout):
            return False

        return True
