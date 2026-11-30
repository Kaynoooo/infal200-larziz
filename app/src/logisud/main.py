import asyncio
import contextlib
from collections.abc import AsyncGenerator
from contextlib import asynccontextmanager
from importlib.resources import files

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from logisud.config import Settings, get_settings
from logisud.database import Database
from logisud.logging_config import configure_logging
from logisud.metrics import metrics_endpoint, observe_requests, refresh_business_metrics
from logisud.repository import DeliveryRepository
from logisud.routes import deliveries, health, load, system
from logisud.storage import build_storage


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()

    configure_logging(settings.log_level)

    @asynccontextmanager
    async def lifespan(app: FastAPI) -> AsyncGenerator[None]:
        database = Database(
            settings.database_url,
            min_size=settings.database_pool_min_size,
            max_size=settings.database_pool_max_size,
            connect_timeout=settings.database_connect_timeout,
        )

        await database.open()

        repository = DeliveryRepository(database)

        app.state.settings = settings
        app.state.database = database
        app.state.repository = repository
        app.state.storage = build_storage(settings)

        refresher = asyncio.create_task(
            refresh_business_metrics(database, repository, settings.metrics_refresh_interval)
        )

        try:
            yield
        finally:
            refresher.cancel()

            with contextlib.suppress(asyncio.CancelledError):
                await refresher

            await database.close()

    app = FastAPI(title=settings.app_title, version=settings.app_version, lifespan=lifespan)

    app.middleware("http")(observe_requests)
    app.include_router(health.router)
    app.include_router(system.router)
    app.include_router(deliveries.router)

    if settings.load_endpoint_enabled:
        app.include_router(load.router)

    app.add_api_route("/metrics", metrics_endpoint, include_in_schema=False)
    app.mount("/", StaticFiles(directory=str(files("logisud").joinpath("static")), html=True), name="static")

    return app
