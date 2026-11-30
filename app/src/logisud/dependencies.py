from typing import Annotated

from fastapi import Depends, Request

from logisud.config import Settings
from logisud.database import Database
from logisud.repository import DeliveryRepository
from logisud.storage import PhotoStorage


def _settings(request: Request) -> Settings:
    settings: Settings = request.app.state.settings

    return settings


def _database(request: Request) -> Database:
    database: Database = request.app.state.database

    return database


def _repository(request: Request) -> DeliveryRepository:
    repository: DeliveryRepository = request.app.state.repository

    return repository


def _storage(request: Request) -> PhotoStorage:
    storage: PhotoStorage = request.app.state.storage

    return storage


SettingsDep = Annotated[Settings, Depends(_settings)]
DatabaseDep = Annotated[Database, Depends(_database)]
RepositoryDep = Annotated[DeliveryRepository, Depends(_repository)]
StorageDep = Annotated[PhotoStorage, Depends(_storage)]
