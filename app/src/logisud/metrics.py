import asyncio
import logging
import os
import time
from collections.abc import Awaitable, Callable

from fastapi import Request, Response
from prometheus_client import (
    CONTENT_TYPE_LATEST,
    CollectorRegistry,
    Counter,
    Gauge,
    Histogram,
    generate_latest,
    multiprocess,
)

from logisud.database import Database
from logisud.models import DeliveryStatus
from logisud.repository import DeliveryRepository

logger = logging.getLogger(__name__)
access_logger = logging.getLogger("logisud.access")

REGISTRY = CollectorRegistry()

HTTP_REQUESTS = Counter(
    "http_requests_total", "HTTP requests", ["method", "route", "status"], registry=REGISTRY
)
HTTP_DURATION = Histogram(
    "http_request_duration_seconds", "HTTP request duration", ["method", "route"], registry=REGISTRY
)
DELIVERIES = Gauge(
    "logisud_deliveries",
    "Deliveries by status",
    ["status"],
    multiprocess_mode="mostrecent",
    registry=REGISTRY,
)
DATABASE_READY = Gauge(
    "logisud_database_ready",
    "1 when the database answers, 0 otherwise",
    multiprocess_mode="mostrecent",
    registry=REGISTRY,
)

_UNTRACKED_ROUTES = {"/metrics", "/health/live", "/health/ready"}


def _route_template(request: Request) -> str:
    route = request.scope.get("route")
    path = getattr(route, "path", None)

    if path is None:
        return "unmatched"

    return str(path) or "/"


async def observe_requests(request: Request, call_next: Callable[[Request], Awaitable[Response]]) -> Response:
    start = time.perf_counter()
    status = 500

    try:
        response = await call_next(request)
        status = response.status_code

        return response
    finally:
        elapsed = time.perf_counter() - start
        route = _route_template(request)

        if route not in _UNTRACKED_ROUTES:
            HTTP_REQUESTS.labels(request.method, route, str(status)).inc()
            HTTP_DURATION.labels(request.method, route).observe(elapsed)
            access_logger.info(
                "request",
                extra={
                    "method": request.method,
                    "path": request.url.path,
                    "status": status,
                    "duration_ms": round(elapsed * 1000, 1),
                    "client": request.client.host if request.client else None,
                },
            )


async def refresh_business_metrics(
    database: Database, repository: DeliveryRepository, interval: float
) -> None:
    while True:
        ready = await database.is_ready()

        DATABASE_READY.set(1 if ready else 0)

        if ready:
            try:
                stats = await repository.stats()
            except Exception:
                logger.exception("metrics refresh failed")
            else:
                for status in DeliveryStatus:
                    DELIVERIES.labels(status.value).set(stats.by_status[status])

        await asyncio.sleep(interval)


def metrics_endpoint() -> Response:
    registry = REGISTRY

    if "PROMETHEUS_MULTIPROC_DIR" in os.environ:
        registry = CollectorRegistry()

        multiprocess.MultiProcessCollector(registry)

    return Response(generate_latest(registry), media_type=CONTENT_TYPE_LATEST)
