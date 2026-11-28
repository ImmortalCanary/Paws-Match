"""Merkliste: eigener, direkt erreichbarer Bereich (AP14) statt Abschnitt auf einer anderen Seite.

Reine Verschiebung/Umplatzierung der zuvor in meine_bewerbungen.py enthaltenen Merkliste -
Anzeige- und Datenlogik (queries.merkliste/merken_entfernen, bausteine.zu_tier) unveraendert
uebernommen, keine neue Fachlogik.
"""

from __future__ import annotations

import streamlit as st

import auth
import bausteine
import db
import labels
import queries


def zeige() -> None:
    profil_id = auth.interessent_id()
    st.title("Merkliste")

    if profil_id is None:
        st.info("Bitte zuerst das Profil ausfüllen, um Tiere merken zu können.")
        if st.button("Profil ausfüllen", type="primary"):
            bausteine.zur_seite("profil")
        return

    st.caption("Alle Tiere, die Sie sich gemerkt haben – jederzeit wieder zu finden.")

    try:
        eintraege = queries.merkliste(profil_id)
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return

    if not eintraege:
        st.info("Noch nichts gemerkt. Merken Sie Tiere über „Tiere entdecken“ oder „Meine Matches“.")
        return

    for eintrag in eintraege:
        with st.container(border=True):
            spalte_name, spalte_oeffnen, spalte_entfernen = st.columns([4, 1, 1])
            with spalte_name:
                st.markdown(
                    f"**{eintrag['tiername']}** ({eintrag['tierart']}) · {eintrag['standort']} · "
                    f"{labels.anzeige(eintrag['tierstatus'], labels.TIERSTATUS)}"
                )
            with spalte_oeffnen:
                if st.button("Ansehen", key=f"merk_auf_{eintrag['tier_id']}",
                             icon=":material/visibility:", use_container_width=True):
                    bausteine.zu_tier(eintrag["tier_id"])
            with spalte_entfernen:
                if st.button("Entfernen", key=f"merk_weg_{eintrag['tier_id']}",
                             icon=":material/delete:", use_container_width=True):
                    try:
                        queries.merken_entfernen(profil_id, eintrag["tier_id"])
                    except db.DatenbankFehler as fehler:
                        bausteine.fehler_anzeigen(fehler)
                    else:
                        st.rerun()
