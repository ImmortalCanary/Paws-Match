"""Meine Benachrichtigungen: eigener, direkt erreichbarer Bereich (AP15, P6-7).

Reine Anzeige der von der Datenbank gelieferten Zeilen (queries.benachrichtigungen) - der
Text in `nachricht` kommt bereits fertig formatiert aus der schreibenden Prozedur/dem Trigger
(Backend Engineer, P6-7b), hier wird nichts zusammengesetzt, bewertet oder uebersetzt.
"""

from __future__ import annotations

import streamlit as st

import auth
import bausteine
import db
import queries


def zeige() -> None:
    profil_id = auth.interessent_id()
    st.title("Meine Benachrichtigungen")

    if profil_id is None:
        st.info("Bitte zuerst das Profil ausfüllen, um Benachrichtigungen zu erhalten.")
        if st.button("Profil ausfüllen", type="primary"):
            bausteine.zur_seite("profil")
        return

    st.caption(
        "Neuigkeiten zu Ihren Bewerbungen, Terminen und Vermittlungen – neueste zuerst."
    )

    try:
        eintraege = queries.benachrichtigungen(profil_id)
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return

    if not eintraege:
        st.info("Noch keine Benachrichtigungen.")
        return

    for eintrag in eintraege:
        with st.container(border=True):
            kopf, zustand = st.columns([5, 1])
            with kopf:
                st.markdown(f"**{eintrag['erstellt_am']:%d.%m.%Y %H:%M} Uhr**")
                st.write(eintrag["nachricht"])
            with zustand:
                if eintrag["gelesen"]:
                    st.caption(":material/mark_email_read: Gelesen")
                else:
                    st.caption(":material/mark_email_unread: **Neu**")

    # Erst nach der Anzeige als gelesen markieren (AP15: "beim Oeffnen der Seite als gelesen
    # markieren") - so zeigt genau dieser Durchlauf noch die "Neu"-Markierung, ein spaeterer
    # Rerun (z. B. durch Navigation) zeigt dieselben Eintraege dann korrekt als gelesen.
    # Idempotent (siehe queries.benachrichtigungen_als_gelesen_markieren), daher unproblematisch,
    # wenn diese Zeile mehrfach pro Sitzung laeuft.
    try:
        queries.benachrichtigungen_als_gelesen_markieren(profil_id)
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
