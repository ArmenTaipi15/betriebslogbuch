FROM python:3.13.18-slim-trixie

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /srv

# Versionen und Prüfsummen sind fixiert: gleicher Commit, gleiche Pakete.
COPY requirements.txt .
RUN pip install --no-cache-dir --disable-pip-version-check --require-hashes -r requirements.txt

RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app
COPY app/ app/

# Setzt die Pipeline, damit die laufende Version jederzeit erkennbar ist.
ARG APP_COMMIT=lokal
ARG APP_GEBAUT=unbekannt
ENV APP_COMMIT=$APP_COMMIT APP_GEBAUT=$APP_GEBAUT
LABEL org.opencontainers.image.title="betriebslogbuch" \
      org.opencontainers.image.revision=$APP_COMMIT

USER 10001
EXPOSE 8080

# /health liefert 503, wenn die Datenbank fehlt. urlopen bricht dann mit Exit-Code 1 ab.
HEALTHCHECK --interval=10s --timeout=5s --start-period=30s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health', timeout=4)"]

CMD ["gunicorn", "--bind", "0.0.0.0:8080", "--workers", "2", "--threads", "4", \
     "--worker-tmp-dir", "/dev/shm", "--no-control-socket", "--access-logfile", "-", "app.main:app"]
