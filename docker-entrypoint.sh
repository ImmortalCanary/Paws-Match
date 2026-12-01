#!/usr/bin/env bash
# Startskript des Container-Images (siehe Dockerfile, docs/deployment.md).
set -euo pipefail

# Nur bei lokalem Bildspeicher noetig (ui/bildspeicher.py): kopiert die versionierten
# Demo-Tierfotos aus assets/images/animals/ nach ui/static/tierfotos/. Bei Azure Blob
# Storage (BILDSPEICHER_BACKEND=azure) liegen die Fotos im Storage Account, dieser Schritt
# entfaellt dann (siehe docs/image-management-plan.md).
if [ "${BILDSPEICHER_BACKEND:-lokal}" != "azure" ]; then
  python scripts/bilder_seed.py
fi

exec streamlit run ui/app.py
