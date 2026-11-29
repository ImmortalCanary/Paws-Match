"""Speicherabstraktion fuer Tierfotos: lokales Dateisystem oder Azure Blob Storage.

Diese Datei enthaelt bewusst keine Fachlogik (kein Matching, keine Statuswechsel, keine
Berechtigungspruefung) - nur Dateiablage/-abruf. Die Entscheidung, WELCHES Tier welches Foto
hat, bleibt vollstaendig in der Datenbank (Tabelle tier_bild, Prozeduren sp_tier_foto_setzen/
sp_tier_foto_loeschen) - siehe docs/image-management-plan.md fuer den Gesamtplan.

speicher_schluessel-Format (siehe Plan Abschnitt 2/7): "<tierart-ordner>/<slug>.<endung>",
z. B. "hund/beagle-3f9a2c91.webp". Ein reiner Schluessel, keine volle URL - url_fuer()
uebersetzt erst beim Rendern in eine anzeigbare Adresse (Passthrough lokal, kurzlebige
lese-only SAS-URL bei Azure). So bleibt tier_bild.speicher_schluessel speicher-agnostisch,
ein Wechsel des Backends aendert keine gespeicherten Werte.

Zwei-Phasen-Konsistenz (Plan Abschnitt 4) ist Aufgabe des AUFRUFERS (ui/seiten/
mitarbeiter_tiere.py), nicht dieser Datei: neue Datei immer vor dem DB-Commit hochladen,
alte Datei immer erst NACH dem DB-Commit loeschen.
"""

from __future__ import annotations

import os
import uuid
from pathlib import Path
from typing import Protocol, runtime_checkable

# Ordnernamen je Tierart (siehe docs/image-management-plan.md Abschnitt 7 und
# paws_and_match/01_grundlage/04_stammdaten_anlegen.sql fuer die Tierart-Namen selbst).
# "meerschwein" ist bewusst kuerzer als der Tierart-Name "Meerschweinchen" - so vom
# Product Owner vorgegebener Ordnername.
TIERART_ORDNER = {
    "hund": "hund",
    "katze": "katze",
    "kaninchen": "kaninchen",
    "meerschweinchen": "meerschwein",
    "vogel": "vogel",
    "reptil": "reptil",
    "fisch": "fisch",
}


def tierart_ordner(tierart_name: str) -> str:
    """Tierart-Anzeigename (aus der tierart-Tabelle) auf den Bildordnernamen abbilden."""
    schluessel = (tierart_name or "").strip().lower()
    ordner = TIERART_ORDNER.get(schluessel)
    if not ordner:
        raise ValueError(f"Unbekannte Tierart fuer die Bildablage: {tierart_name!r}")
    return ordner


@runtime_checkable
class Bildspeicher(Protocol):
    """Gemeinsame Schnittstelle fuer lokalen und Azure-Bildspeicher."""

    def hochladen(
        self, tierart_ordner: str, tier_id: int, inhalt: bytes, content_type: str
    ) -> str:
        """Bild ablegen, liefert den neuen (nie wiederverwendeten) speicher_schluessel."""
        ...

    def loeschen(self, speicher_schluessel: str) -> None:
        """Bild entfernen. Idempotent: schon fehlende Datei ist kein Fehler."""
        ...

    def url_fuer(self, speicher_schluessel: str | None) -> str | None:
        """Anzeigbare Adresse fuer einen Schluessel (None bei leerem Schluessel)."""
        ...


_ENDUNG_JE_CONTENT_TYPE = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/webp": "webp",
}


def _pruefe_content_type(content_type: str) -> str:
    endung = _ENDUNG_JE_CONTENT_TYPE.get(content_type)
    if not endung:
        raise ValueError(
            f"Nicht unterstuetzter content_type fuer ein Tierfoto: {content_type!r} "
            "(erlaubt: image/jpeg, image/png, image/webp)."
        )
    return endung


def _neuer_schluessel(ordner: str, tier_id: int, content_type: str) -> str:
    """Ein neuer, nie wiederverwendeter Dateiname-Stamm je Upload (Plan Abschnitt 4: beim
    Ersetzen wird immer ein neuer Key vergeben, der alte bleibt bis zum Aufraeumen unberuehrt -
    das macht "DB zeigt auf nie gespeicherte/bereits geloeschte Datei" strukturell unmoeglich).
    `tier_id` steht nur aus Lesbarkeits-/Debugginggruenden im Dateinamen, hat keine technische
    Bedeutung fuer den Speicher selbst.
    """
    endung = _pruefe_content_type(content_type)
    return f"{ordner}/tier-{tier_id}-{uuid.uuid4().hex[:10]}.{endung}"


class LokalerBildspeicher:
    """Entwicklungs-/Demo-Fallback: Dateien liegen unter ui/static/tierfotos/.

    Streamlit kann Dateien NUR aus ui/static/ ausliefern (enableStaticServing in
    .streamlit/config.toml) - ein anderer Ordner ist technisch nicht moeglich, das ist eine
    echte Einschraenkung, kein Versehen. Die dauerhaft versionierte Quelle der Demobilder ist
    assets/images/animals/ (Repo-Root) - scripts/bilder_seed.py kopiert von dort hierher.
    """

    def __init__(self, basis_ordner: Path | None = None) -> None:
        self._basis = basis_ordner or (Path(__file__).resolve().parent / "static" / "tierfotos")

    def hochladen(
        self, tierart_ordner: str, tier_id: int, inhalt: bytes, content_type: str
    ) -> str:
        schluessel = _neuer_schluessel(tierart_ordner, tier_id, content_type)
        ziel = self._basis / schluessel
        ziel.parent.mkdir(parents=True, exist_ok=True)
        ziel.write_bytes(inhalt)
        return schluessel

    def loeschen(self, speicher_schluessel: str) -> None:
        if not speicher_schluessel:
            return
        pfad = self._basis / speicher_schluessel
        try:
            pfad.unlink()
        except FileNotFoundError:
            pass  # idempotent - schon weg ist kein Fehler

    def url_fuer(self, speicher_schluessel: str | None) -> str | None:
        if not speicher_schluessel:
            return None
        return f"/app/static/tierfotos/{speicher_schluessel}"


class AzureBlobSpeicher:
    """Produktionsspeicher (docs/image-management-plan.md Abschnitt 6): privater Container,
    Auslieferung ausschliesslich ueber kurzlebige, lese-only, HTTPS-only SAS-URLs statt
    oeffentlichem Blob-Zugriff. Connection String kommt aus der Umgebungsvariable
    PAWS_AZURE_STORAGE_CONNECTION_STRING (Container-Apps-Secret in Produktion, analog zu den
    MySQL-Zugangsdaten - siehe docs/architecture-review.md).

    UNGETESTET gegen eine echte Azure-Ressource: es existiert noch kein Azure-Storage-Account
    (die generelle Hosting-Freigabe aus docs/architecture-review.md steht noch aus). Diese
    Klasse ist code-vollstaendig und code-reviewed, aber NICHT live verifiziert - bitte vor
    produktivem Einsatz durch QA gegen einen echten Account testen (Upload/Download/Loeschen,
    SAS-Ablauf, Fehlerverhalten bei falschem Connection String).
    """

    def __init__(self, connection_string: str | None = None, container: str = "tierfotos") -> None:
        self._connection_string = connection_string or os.environ.get(
            "PAWS_AZURE_STORAGE_CONNECTION_STRING", ""
        )
        if not self._connection_string:
            raise RuntimeError(
                "BILDSPEICHER_BACKEND=azure, aber PAWS_AZURE_STORAGE_CONNECTION_STRING ist "
                "nicht gesetzt (siehe ui/.env.example)."
            )
        self._container_name = container
        self._service_client = None  # lazy, siehe _service()

    def _service(self):
        if self._service_client is None:
            # Lazy importiert: azure-storage-blob soll nicht zur Voraussetzung werden, wenn
            # ausschliesslich der lokale Speicher genutzt wird (siehe requirements.txt).
            from azure.storage.blob import BlobServiceClient

            self._service_client = BlobServiceClient.from_connection_string(
                self._connection_string
            )
        return self._service_client

    def _container_client(self):
        return self._service().get_container_client(self._container_name)

    def hochladen(
        self, tierart_ordner: str, tier_id: int, inhalt: bytes, content_type: str
    ) -> str:
        from azure.storage.blob import ContentSettings

        schluessel = _neuer_schluessel(tierart_ordner, tier_id, content_type)
        blob = self._container_client().get_blob_client(schluessel)
        # overwrite=False: ein neuer, nie wiederverwendeter Schluessel darf nie bereits
        # existieren - ein Treffer waere ein Bug in _neuer_schluessel, kein normaler Fall.
        blob.upload_blob(
            inhalt, overwrite=False, content_settings=ContentSettings(content_type=content_type)
        )
        return schluessel

    def loeschen(self, speicher_schluessel: str) -> None:
        if not speicher_schluessel:
            return
        from azure.core.exceptions import ResourceNotFoundError

        blob = self._container_client().get_blob_client(speicher_schluessel)
        try:
            blob.delete_blob()
        except ResourceNotFoundError:
            pass  # idempotent - schon weg ist kein Fehler

    def url_fuer(self, speicher_schluessel: str | None) -> str | None:
        if not speicher_schluessel:
            return None
        from datetime import datetime, timedelta, timezone

        from azure.storage.blob import BlobSasPermissions, generate_blob_sas

        service = self._service()
        sas = generate_blob_sas(
            account_name=service.account_name,
            container_name=self._container_name,
            blob_name=speicher_schluessel,
            account_key=service.credential.account_key,
            permission=BlobSasPermissions(read=True),
            expiry=datetime.now(timezone.utc) + timedelta(minutes=15),
        )
        blob = self._container_client().get_blob_client(speicher_schluessel)
        return f"{blob.url}?{sas}"


_SPEICHER: Bildspeicher | None = None


def _bauen() -> Bildspeicher:
    backend = os.getenv("BILDSPEICHER_BACKEND", "lokal").strip().lower()
    if backend == "azure":
        return AzureBlobSpeicher()
    return LokalerBildspeicher()


def speicher() -> Bildspeicher:
    """Die aktiv konfigurierte Instanz (ueber BILDSPEICHER_BACKEND gewaehlt), einmal gebaut
    und wiederverwendet - analog zum Verbindungspool in db.py."""
    global _SPEICHER
    if _SPEICHER is None:
        _SPEICHER = _bauen()
    return _SPEICHER


def _fuer_tests_zuruecksetzen() -> None:
    """Nur fuer Tests: erzwingt, dass speicher() beim naechsten Aufruf neu entscheidet
    (z. B. nach Aendern von BILDSPEICHER_BACKEND in einem Testfall)."""
    global _SPEICHER
    _SPEICHER = None
