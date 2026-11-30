# Image de Logisud Tracker, construite en deux étapes :
# l'étape « build » installe l'application dans un environnement virtuel,
# l'étape finale ne garde que cet environnement, sans pip ni fichiers de build.

ARG PYTHON_VERSION=3.12

FROM python:${PYTHON_VERSION}-slim AS build

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# Environnement virtuel sans pip : c'est le pip de l'image de base qui y installe l'application.
RUN python -m venv --without-pip /opt/venv

COPY pyproject.toml README.md ./
COPY src ./src

RUN pip --python /opt/venv/bin/python install .


FROM python:${PYTHON_VERSION}-slim

ENV PATH=/opt/venv/bin:$PATH \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    STORAGE_DIR=/srv/logisud/storage

# Utilisateur sans privilèges : l'application n'a jamais besoin de root.
RUN groupadd --system --gid 10001 logisud \
    && useradd --system --uid 10001 --gid logisud --no-create-home --shell /usr/sbin/nologin logisud \
    && mkdir -p /srv/logisud/storage \
    && chown -R logisud:logisud /srv/logisud

COPY --from=build /opt/venv /opt/venv

WORKDIR /srv/logisud
USER logisud

EXPOSE 8000

# Docker marque le conteneur « unhealthy » si le processus ne répond plus.
HEALTHCHECK --interval=15s --timeout=3s --start-period=30s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health/live', timeout=2)"]

CMD ["logisud"]
