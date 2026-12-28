# Werkzeug für Belege: Screenshots, Nachweisvideo und Bericht als PDF.
# Gehört nicht zur App und wird nicht veröffentlicht. Baut sich beim ersten Aufruf selbst.
FROM python:3.13.18-slim-trixie
RUN apt-get update \
 && apt-get install -y --no-install-recommends ffmpeg libreoffice-writer-nogui poppler-utils \
      fonts-crosextra-carlito fonts-dejavu-core fonts-liberation \
 && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir playwright==1.66.0 python-docx==1.2.0 lxml pillow \
 && playwright install --with-deps chromium
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 TZ=Europe/Zurich
WORKDIR /arbeit
