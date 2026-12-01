# Container-Image fuer die Streamlit-Oberflaeche (ui/). Enthaelt bewusst keine Fachlogik -
# die bleibt vollstaendig in der MySQL-Datenbank (siehe README.md Abschnitt 13.6/13.7).
# Siehe docs/deployment.md fuer den Gesamtkontext (Azure Container Apps + MySQL Flexible Server).

FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    STREAMLIT_SERVER_PORT=8501 \
    STREAMLIT_SERVER_ADDRESS=0.0.0.0 \
    STREAMLIT_SERVER_HEADLESS=true \
    STREAMLIT_BROWSER_GATHER_USAGE_STATS=false

WORKDIR /app

# Nur requirements zuerst kopieren, damit Docker den pip-install-Layer cacht, solange sich
# requirements.txt nicht aendert.
COPY ui/requirements.txt ui/requirements.txt
RUN pip install --no-cache-dir -r ui/requirements.txt

COPY ui/ ui/
COPY .streamlit/ .streamlit/
COPY scripts/bilder_seed.py scripts/bilder_seed.py
COPY assets/images/animals/ assets/images/animals/

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod +x /usr/local/bin/docker-entrypoint.sh \
    && useradd --create-home --uid 1000 paws \
    && chown -R paws:paws /app

USER paws

EXPOSE 8501

ENTRYPOINT ["docker-entrypoint.sh"]
