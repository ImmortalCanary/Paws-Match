"""Meine Bewerbungen und Termine.

Die Merkliste ist ein eigener Bereich (siehe seiten/merkliste.py, AP14) - nicht mehr hier.
"""

from __future__ import annotations

import streamlit as st

import auth
import bausteine
import db
import labels
import queries


def _termin_reagieren(termin_id: int, neuer_status: str, profil_id: int) -> None:
    try:
        queries.termin_status_setzen(termin_id, neuer_status, interessent_id=profil_id)
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return
    bausteine.flash_setzen(
        "Termin bestätigt." if neuer_status == "bestaetigt" else "Termin abgelehnt."
    )
    st.rerun()


def zeige() -> None:
    profil_id = auth.interessent_id()
    if profil_id is None:
        st.title("Meine Bewerbungen")
        st.info("Bitte zuerst das Profil ausfüllen.")
        if st.button("Profil ausfüllen", type="primary"):
            bausteine.zur_seite("profil")
        return

    st.title("Meine Bewerbungen")

    try:
        bewerbungen = queries.bewerbungen(interessent_id=profil_id)
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return

    if not bewerbungen:
        st.info("Noch keine Bewerbung abgeschickt.")
    for bewerbung in bewerbungen:
        with st.container(border=True):
            kopf, status = st.columns([4, 1])
            with kopf:
                st.markdown(f"#### {bewerbung['tiername']} ({bewerbung['tierart']})")
                st.caption(
                    f"{bewerbung['standort']} · eingegangen am "
                    f"{bewerbung['erstellt_am']:%d.%m.%Y}"
                )
            with status:
                st.markdown(
                    f"**{labels.anzeige(bewerbung['status'], labels.BEWERBUNGSSTATUS)}**"
                )
            bausteine.notiz_anzeigen(bewerbung.get("notiz"), eigene_vorsilbe="Ihre Notiz")

            # AP16: eine beendete Vermittlung (z. B. weil das Tier verstorben ist) muss auch
            # hier in der Interessentenansicht korrekt sichtbar sein, nicht nur beim Tierheim.
            if bewerbung.get("vermittlung_id") and bewerbung.get("beendet_am"):
                grund = labels.anzeige(bewerbung.get("beendigungsgrund"), labels.BEENDIGUNGSGRUND)
                if bewerbung.get("beendigungsgrund") == "verstorben":
                    st.warning(
                        f"Diese Vermittlung wurde am {bewerbung['beendet_am']:%d.%m.%Y} beendet: "
                        f"{grund}. Es tut uns leid."
                    )
                else:
                    st.info(
                        f"Diese Vermittlung wurde am {bewerbung['beendet_am']:%d.%m.%Y} beendet: "
                        f"{grund}."
                    )

            try:
                termine = queries.termine(bewerbung_id=bewerbung["id"])
            except db.DatenbankFehler as fehler:
                bausteine.fehler_anzeigen(fehler)
                termine = []
            if termine:
                st.markdown("**Termine**")
                for termin in termine:
                    zeile, reagieren = st.columns([4, 2])
                    with zeile:
                        st.markdown(
                            f"- {termin['zeitpunkt']:%d.%m.%Y %H:%M} · "
                            f"{labels.anzeige(termin['art'], labels.TERMINART)} mit "
                            f"{termin['mitarbeiter']} · "
                            f"**{labels.anzeige(termin['status'], labels.TERMINSTATUS)}**"
                        )
                    with reagieren:
                        # P6-5a (Backend Engineer): sp_termin_status_setzen erzwingt die
                        # erlaubten Uebergaenge/Berechtigung selbst - hier nur der Aufruf,
                        # angeboten genau dann, wenn eine Reaktion fachlich sinnvoll ist
                        # (ein bereits bestaetigter/abgesagter/stornierter Termin ist ein
                        # Endzustand bzw. schon beantwortet).
                        if termin["status"] == "vorgeschlagen":
                            bestaetigen, ablehnen = st.columns(2)
                            with bestaetigen:
                                if st.button("Bestätigen", key=f"tb_{termin['id']}",
                                             use_container_width=True):
                                    _termin_reagieren(termin["id"], "bestaetigt", profil_id)
                            with ablehnen:
                                if st.button("Ablehnen", key=f"tab_{termin['id']}",
                                             use_container_width=True):
                                    _termin_reagieren(termin["id"], "abgesagt", profil_id)

            if bewerbung["status"] in ("offen", "in_pruefung"):
                if st.button("Bewerbung zurückziehen", key=f"zurueck_{bewerbung['id']}"):
                    try:
                        queries.bewerbung_status_setzen(bewerbung["id"], "zurueckgezogen")
                    except db.DatenbankFehler as fehler:
                        bausteine.fehler_anzeigen(fehler)
                        return
                    bausteine.flash_setzen("Bewerbung zurückgezogen.")
                    st.rerun()
