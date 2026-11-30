# syntax=docker/dockerfile:1

# ---------- Étape 1 : construction ----------
# On installe l'application dans un environnement virtuel isolé.
# Rien de cette étape (pip, cache, sources) ne part dans l'image finale.
FROM python:3.12-slim AS build

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN python -m venv /opt/venv
ENV PATH=/opt/venv/bin:$PATH

WORKDIR /src
# README.md est requis par pyproject.toml (champ readme)
COPY pyproject.toml README.md ./
COPY src ./src
RUN pip install .

# ---------- Étape 2 : image finale ----------
FROM python:3.12-slim

ENV PATH=/opt/venv/bin:$PATH \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    STORAGE_DIR=/data/storage

# Utilisateur sans privilèges, et dossier des photos qui lui appartient :
# un volume vide monté ici hérite de ce propriétaire.
RUN useradd --system --uid 10001 --no-create-home --shell /usr/sbin/nologin logisud \
 && mkdir -p /data/storage \
 && chown -R logisud:logisud /data

COPY --from=build /opt/venv /opt/venv

WORKDIR /app
USER logisud

EXPOSE 8000

# Pas de curl dans l'image slim : on interroge /health/live avec Python
HEALTHCHECK --interval=15s --timeout=3s --start-period=20s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health/live', timeout=2)"]

# Forme exec : le processus reçoit directement les signaux (arrêt propre)
CMD ["logisud"]
