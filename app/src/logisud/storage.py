import logging
from pathlib import Path
from typing import Any

import boto3
from starlette.concurrency import run_in_threadpool

from logisud.config import Settings

logger = logging.getLogger(__name__)

PRESIGNED_URL_TTL = 3600


class DiskPhotoStorage:
    def __init__(self, directory: Path) -> None:
        self.directory = directory.resolve()

    async def upload(self, key: str, body: bytes, content_type: str) -> None:
        await run_in_threadpool(_write_file, self.directory / key, body)

    def path(self, key: str) -> Path | None:
        path = (self.directory / key).resolve()

        if not path.is_relative_to(self.directory) or not path.is_file():
            return None

        return path


def _write_file(path: Path, body: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(body)


class S3PhotoStorage:
    def __init__(self, bucket: str, region: str) -> None:
        self._bucket = bucket
        self._client: Any = boto3.client("s3", region_name=region)

    @property
    def enabled(self) -> bool:
        return True

    async def upload(self, key: str, body: bytes, content_type: str) -> None:
        await run_in_threadpool(
            self._client.put_object, Bucket=self._bucket, Key=key, Body=body, ContentType=content_type
        )

    async def presigned_url(self, key: str) -> str:
        url: str = await run_in_threadpool(
            self._client.generate_presigned_url,
            "get_object",
            Params={"Bucket": self._bucket, "Key": key},
            ExpiresIn=PRESIGNED_URL_TTL,
        )

        return url


PhotoStorage = DiskPhotoStorage | S3PhotoStorage


def build_storage(settings: Settings) -> PhotoStorage:
    if settings.s3_bucket:
        logger.info("storing photos in bucket %s", settings.s3_bucket)

        return S3PhotoStorage(settings.s3_bucket, settings.aws_region)

    storage = DiskPhotoStorage(settings.storage_dir)

    logger.info("storing photos in %s", storage.directory)

    return storage
