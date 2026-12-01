"""Paws & Match - Oberflaeche zur Tierheim-Datenbank.

Start:  streamlit run ui/app.py   (aus dem Projektordner, mit aktivem .venv)
"""

from __future__ import annotations

import sys
from pathlib import Path

import streamlit as st

sys.path.insert(0, str(Path(__file__).resolve().parent))

import auth  # noqa: E402
import bausteine  # noqa: E402
import db  # noqa: E402

st.set_page_config(
    page_title="Paws & Match",
    page_icon=":material/pets:",
    layout="wide",
    initial_sidebar_state="expanded",
)
bausteine.stil_laden()

from seiten import (  # noqa: E402
    admin_auswertung,
    admin_konten,
    admin_matching,
    anmelden,
    archiv,
    benachrichtigungen,
    fragebogen,
    galerie,
    matches,
    meine_bewerbungen,
    merkliste,
    mitarbeiter_prozess,
    mitarbeiter_tiere,
    mitarbeiter_uebersicht,
    start,
    tierdetail,
)


def seitenleiste() -> None:
    with st.sidebar:
        bausteine.sidebar_marke()
        rolle = auth.rolle()

        if rolle == auth.INTERESSENT:
            bausteine.sidebar_status(
                "Ihr Profil", st.session_state.get("interessent_email", ""),
                ton="interessent",
            )
        elif rolle in (auth.MITARBEITER, auth.ADMIN):
            konto = auth.konto() or {}
            name = konto.get("mitarbeiter_name") or konto.get("email") or ""
            bausteine.sidebar_status(
                auth.ROLLENNAMEN[rolle], name,
                unterzeile=f"Standort: {konto['standort']}" if konto.get("standort") else None,
                ton="admin" if rolle == auth.ADMIN else "mitarbeiter",
            )
        else:
            bausteine.sidebar_status("Zugang", "Nicht angemeldet")

        if rolle != auth.BESUCHER and st.button("Abmelden", use_container_width=True):
            auth.abmelden()
            st.rerun()

        st.divider()
        erreichbar, meldung = db.ist_erreichbar()
        bausteine.sidebar_db_status(erreichbar, meldung)


def seiten() -> dict[str, list[st.Page]]:
    rolle = auth.rolle()

    oeffentlich = [
        # Die Startseite liegt auf "/", ein eigener url_path waere dort eine tote Adresse.
        st.Page(start.zeige, title="Start", icon=":material/home:", default=True),
        st.Page(galerie.zeige, title="Tiere entdecken", icon=":material/pets:", url_path="tiere"),
        st.Page(tierdetail.zeige, title="Tierprofil", icon=":material/search:",
                url_path="tierdetail"),
    ]
    bereiche: dict[str, list[st.Page]] = {"Entdecken": oeffentlich}

    if rolle == auth.INTERESSENT:
        bereiche["Mein Bereich"] = [
            st.Page(matches.zeige, title="Meine Matches", icon=":material/favorite:",
                    url_path="matches"),
            st.Page(fragebogen.zeige, title="Mein Profil", icon=":material/edit_note:",
                    url_path="profil"),
            st.Page(meine_bewerbungen.zeige, title="Meine Bewerbungen", icon=":material/mail:",
                    url_path="bewerbungen"),
            st.Page(merkliste.zeige, title="Merkliste", icon=":material/bookmark:",
                    url_path="merkliste"),
            st.Page(benachrichtigungen.zeige, title="Meine Benachrichtigungen",
                    icon=":material/notifications:", url_path="benachrichtigungen"),
        ]
    elif rolle == auth.BESUCHER:
        bereiche["Mein Bereich"] = [
            st.Page(fragebogen.zeige, title="Profil anlegen", icon=":material/edit_note:",
                    url_path="profil"),
        ]

    if auth.darf(rolle, auth.MITARBEITER):
        bereiche["Tierheim"] = [
            st.Page(mitarbeiter_uebersicht.zeige, title="Übersicht", icon=":material/bar_chart:",
                    url_path="uebersicht"),
            st.Page(mitarbeiter_tiere.zeige, title="Tiere verwalten", icon=":material/pets:",
                    url_path="tiere-verwalten"),
            st.Page(archiv.zeige, title="Archiv", icon=":material/archive:",
                    url_path="archiv"),
            st.Page(mitarbeiter_prozess.zeige, title="Bewerbungen & Vermittlung",
                    icon=":material/handshake:", url_path="vermittlung"),
        ]

    if auth.darf(rolle, auth.ADMIN):
        bereiche["Administration"] = [
            st.Page(admin_matching.zeige, title="Matching-Einstellungen", icon=":material/tune:",
                    url_path="matching"),
            st.Page(admin_auswertung.zeige, title="Auswertung", icon=":material/insights:",
                    url_path="auswertung"),
            st.Page(admin_konten.zeige, title="Konten & Stammdaten", icon=":material/key:",
                    url_path="konten"),
        ]

    if rolle in (auth.BESUCHER, auth.INTERESSENT):
        bereiche["Intern"] = [
            st.Page(anmelden.zeige, title="Für Mitarbeitende", icon=":material/lock:",
                    url_path="anmelden"),
        ]

    return bereiche


# AP10: Vor jedem Seitenaufbau pruefen, ob die Sitzung wegen 20 Minuten Inaktivitaet beendet
# werden muss - vor seitenleiste()/seiten(), damit Sidebar und Navigation bei Ablauf sofort den
# (dann wieder unangemeldeten) Zustand widerspiegeln, nicht erst beim naechsten Klick.
if auth.aktivitaet_aktualisieren():
    bausteine.flash_setzen(
        "Sie wurden nach 20 Minuten ohne Aktivität automatisch abgemeldet. "
        "Bitte melden Sie sich erneut an.",
        art="warnung",
    )
    st.rerun()

seitenleiste()

bereiche = seiten()
# Damit Buttons auf anderen Seiten gezielt umschalten koennen (bausteine.zur_seite).
st.session_state["seiten"] = {
    seite.url_path: seite for liste in bereiche.values() for seite in liste
}
navigation = st.navigation(bereiche)

# Nach einem Rollenwechsel (Anmeldung, Profil geladen) steht hier das gewuenschte Ziel.
ziel = st.session_state.pop("ziel", None)
if ziel and ziel in st.session_state["seiten"]:
    st.switch_page(st.session_state["seiten"][ziel])

# Erfolgsmeldung aus einem vorigen Durchlauf anzeigen (siehe bausteine.flash_setzen) - muss
# nach einem moeglichen switch_page oben stehen, sonst wuerde sie im "Durchgangslauf" gerendert
# und durch den Seitenwechsel sofort wieder verworfen, statt auf der Zielseite zu erscheinen.
bausteine.flash_zeigen()

navigation.run()
