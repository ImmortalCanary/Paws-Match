"""Archiv: archivierte Tiere (Status 'geloescht') fuer Mitarbeitende sichtbar machen.

Archivieren ist ein Soft-Delete (siehe sp_tier_loeschen): Das Tier bleibt mit der
gesamten Vorgeschichte (Bewerbungen, Termine, Vermittlungen) in der Datenbank
erhalten. Diese Seite listet die archivierten Tiere am eigenen Standort auf und
zeigt die Details zum Nachlesen - ohne Matching (archivierte Tiere sind nicht
mehr verfuegbar) und ohne Bearbeitungsformular.
"""

from __future__ import annotations

import auth
import bausteine
import db
import labels
import queries


def zeige() -> None:
    auth.require(auth.MITARBEITER)
    standort_id = auth.standort_id()

    st_title = "Archiv"
    try:
        import streamlit as st

        st.title(st_title)
        st.caption(
            "Archivierte Tiere bleiben mit ihrer Vorgeschichte beim Tierheim erhalten. "
            "Sie erscheinen nicht mehr in der Galerie und im Matching."
        )

        tiere = queries.tiere(
            nur_verfuegbar=False, standort_id=standort_id, status="geloescht"
        )
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return

    if not tiere:
        import streamlit as st

        st.info("Keine archivierten Tiere gefunden.")
        return

    import streamlit as st

    auswahl = st.selectbox(
        "Archiviertes Tier auswählen",
        [t["id"] for t in tiere],
        format_func=lambda i: next(
            f"{t['tiername']} ({t['tierart']})" for t in tiere if t["id"] == i
        ),
    )
    bausteine.tabelle(
        tiere, ["id", "tiername", "tierart", "rasse", "groesse", "status", "alter_jahre"]
    )

    if auswahl is None:
        return

    st.divider()
    tier = queries.tier(auswahl)
    if tier is None:
        st.warning("Tier nicht gefunden.")
        return

    kopf, rest = st.columns([1, 3])
    with kopf:
        bausteine.tier_kopf(tier)
    with rest:
        st.markdown(f"### {tier['tiername']}")
        st.caption(bausteine.tier_merkmale(tier))
        st.markdown(
            f"**Status:** {labels.anzeige(tier['status'], labels.TIERSTATUS)} · "
            f"**Standort:** {tier['standort']} · "
            f"**Geschlecht:** {labels.anzeige(tier['geschlecht'], labels.GESCHLECHT)}"
        )
        if tier.get("beschreibung"):
            st.write(tier["beschreibung"])

    merkmale = st.columns(3)
    with merkmale[0]:
        st.markdown("**Charakter**")
        for eintrag in queries.tier_charakter(auswahl):
            st.markdown(f"- {labels.mit_umlauten(eintrag['name'])}")
    with merkmale[1]:
        st.markdown("**Bedürfnisse**")
        for eintrag in queries.tier_beduerfnisse(auswahl):
            st.markdown(f"- {labels.mit_umlauten(eintrag['name'])}")
    with merkmale[2]:
        st.markdown("**Gesundheit**")
        for eintrag in queries.tier_gesundheit(auswahl):
            zusatz = "bestätigt" if eintrag["bestaetigt"] else "nicht bestätigt"
            belastend = " · belastend" if eintrag["belastend"] else ""
            st.markdown(f"- {labels.mit_umlauten(eintrag['name'])} ({zusatz}{belastend})")
