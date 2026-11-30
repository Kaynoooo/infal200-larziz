import os
import shutil
import tempfile

import uvicorn

from logisud.config import get_settings
from logisud.logging_config import configure_logging


def main() -> None:
    settings = get_settings()
    metrics_dir: str | None = None

    configure_logging(settings.log_level)

    if settings.workers > 1:
        metrics_dir = tempfile.mkdtemp(prefix="logisud-metrics-")

        os.environ["PROMETHEUS_MULTIPROC_DIR"] = metrics_dir

    try:
        uvicorn.run(
            "logisud.main:create_app",
            factory=True,
            host=settings.host,
            port=settings.port,
            workers=settings.workers,
            log_config=None,
            proxy_headers=True,
            forwarded_allow_ips="*",
        )
    finally:
        if metrics_dir is not None:
            shutil.rmtree(metrics_dir, ignore_errors=True)


if __name__ == "__main__":
    main()
