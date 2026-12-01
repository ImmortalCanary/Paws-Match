"""Tier endgueltig loeschen - auch wenn schon Bewerbungen, Termine oder Vermittlungen existieren.

Der Abschnitt ergaenzt das Archivieren (sp_tier_loeschen): Mitarbeitende und Administration
entscheiden selbst, ob ein Tier mit Vorgeschichte archiviert oder ganz entfernt wird. Die
Berechtigungspruefung (eigener Standort bzw. Admin) liegt in der Prozedur
sp_tier_endgueltig_loeschen, hier steht nur die Oberflaeche.
"""

from __future__ import annotations

import streamlit as st

import auth
import bausteine
import bildspeicher
import db
import labels
import queries

_FLASH_KEY = "_flash_tiere"


def abschnitt(standort_id: int | None) -> None:
    with st.expander("Tier endgültig löschen (auch mit Bewerbungen)"):
        st.warning(
            "Das Tier wird mit allen zugehörigen Bewerbungen, Terminen, Vermittlungen und "
            "Benachrichtigungen unwiderruflich gelöscht. Wenn die Vorgeschichte erhalten "
            "bleiben soll, nutzen Sie stattdessen „Tier löschen“ im Tierprofil – dann wird "
            "das Tier archiviert und ist im Bereich „Archiv“ weiterhin sichtbar."
        )
        try:
            tiere = queries.tiere(nur_verfuegbar=False, standort_id=standort_id)
        except db.DatenbankFehler as fehler:
            bausteine.fehler_anzeigen(fehler)
            return
        if not tiere:
            st.info("Keine Tiere vorhanden.")
            return

        tier_id = st.selectbox(
            "Tier auswählen",
            [t["id"] for t in tiere],
            format_func=lambda i: next(
                f"{t['tiername']} ({t['tierart']}) – "
                f"{labels.anzeige(t['status'], labels.TIERSTATUS)}"
                for t in tiere if t["id"] == i
            ),
            key="endgueltig_tier",
        )
        name = next((t["tiername"] for t in tiere if t["id"] == tier_id), "")
        eingabe = st.text_input(
            f"Zur Bestätigung den Namen des Tieres eintippen („{name}“)",
            key=f"endgueltig_name_{tier_id}",
        )
        bestaetigt = bool(name) and eingabe.strip().casefold() == name.casefold()

        if st.button(
            "Tier endgültig löschen", type="primary", disabled=not bestaetigt,
            key=f"endgueltig_btn_{tier_id}",
        ):
            try:
                bild = queries.tier_bild_fuer(tier_id)
                with st.spinner("Wird gelöscht …"):
                    db.prozedur_mit_rueckgabe(
                        "sp_tier_endgueltig_loeschen",
                        (tier_id, auth.mitarbeiter_id(),
                         1 if auth.rolle() == auth.ADMIN else 0, ""),
                    )
            except db.DatenbankFehler as fehler:
                bausteine.fehler_anzeigen(fehler)
                return

            # Foto erst nach dem erfolgreichen Datenbank-Commit entfernen und nur, wenn kein
            # anderes Tier denselben Speicherschluessel noch nutzt (geteilte Demo-Fotos).
            schluessel = bild.get("speicher_schluessel") if bild else None
            if schluessel:
                try:
                    if not queries.tier_bild_schluessel_in_benutzung(schluessel):
                        bildspeicher.speicher().loeschen(schluessel)
                except Exception:
                    pass

            st.session_state[_FLASH_KEY] = (
                f"{name} wurde endgültig gelöscht – einschließlich aller Bewerbungen, "
                "Termine und Vermittlungen."
            )
            st.rerun()
