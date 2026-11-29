"""Startseite: das Konzept erklaeren und zum Profil fuehren."""

from __future__ import annotations

import streamlit as st

import auth
import bausteine
import db
import queries


def zeige() -> None:
    erreichbar, meldung = db.ist_erreichbar()

    st.markdown(
        """
        <div class="pm-held">
            <h1>Ein Zuhause, das wirklich passt –<br>für jedes Tier.</h1>
            <p>Paws &amp; Match bringt Tiere aus dem Tierheim mit Menschen zusammen, deren
               Alltag wirklich zu ihnen passt – nachvollziehbar, mit einer Begründung zu
               jeder Empfehlung.</p>
        </div>
        """,
        unsafe_allow_html=True,
    )

    links, rechts = st.columns([1, 1])
    with links:
        if st.button("Jetzt passendes Match finden", type="primary", use_container_width=True):
            bausteine.zur_seite("profil")
    with rechts:
        if st.button("Erst einmal Tiere ansehen", use_container_width=True):
            bausteine.zur_seite("tiere")

    st.write("")
    st.subheader("Warum wir so genau hinschauen")
    st.markdown(
        """
        <div class="pm-leitsatz">
        Zu viele Tiere kommen zurück ins Tierheim oder landen auf der Straße, weil es am
        Ende doch nicht gepasst hat: zu wenig Zeit, die falsche Wohnung, Ärger mit den
        Tieren, die schon da sind. <strong>Genau das wollen wir seltener machen</strong> –
        ein Zuhause, das bleibt, statt einer Vermittlung, die schnell ging und schnell
        wieder endet.
        </div>
        """,
        unsafe_allow_html=True,
    )

    st.write("")
    st.subheader("So funktioniert es")
    schritte = st.columns(3)
    texte = [
        ("Profil ausfüllen",
         "Erzählen Sie uns von Ihrer Wohnsituation, Ihrem Alltag und Ihren Wünschen. "
         "Was Sie nicht genau wissen, lassen Sie einfach offen – geraten wird nichts."),
        ("Passende Tiere erhalten",
         "Im Hintergrund prüfen wir zuerst harte Kriterien (z. B. „braucht einen Garten“) "
         "und bewerten danach, wie gut Sie und ein Tier zusammenpassen – als Wert von 0 "
         "bis 100 %."),
        ("Begründung lesen und bewerben",
         "Zu jedem Vorschlag sehen Sie genau, woraus sich der Wert zusammensetzt. Passt "
         "es für Sie, bewerben Sie sich direkt beim Tierheim."),
    ]
    for nummer, (spalte, (titel, text)) in enumerate(zip(schritte, texte, strict=False), start=1):
        with spalte:
            st.markdown(
                f'<div class="pm-schritt"><div class="pm-nummer">{nummer}</div>'
                f"<h4>{titel}</h4><p>{text}</p></div>",
                unsafe_allow_html=True,
            )

    st.caption(
        "Kurzer Hinweis in eigener Sache: Dieses Projekt ist ein Hochschul-Demonstrator. "
        "Die Anmeldung für Interessentinnen und Interessenten läuft bewusst einfach nur "
        "über die E-Mail-Adresse – das ordnet Ihnen Ihr Demo-Profil zu, ist aber kein "
        "echter Zugriffsschutz. Bitte tragen Sie hier keine echten persönlichen Daten ein."
    )

    st.write("")
    if not erreichbar:
        st.warning(
            "Die Zahlen unten stammen aus der Datenbank, die gerade nicht erreichbar ist: "
            + meldung
        )
        return

    st.subheader("So sieht es gerade bei uns aus")
    try:
        zahlen = queries.kennzahlen()
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return
    spalten = st.columns(5)
    bausteine.kennzahl(spalten[0], zahlen.get("tiere_verfuegbar"), "Tiere warten")
    bausteine.kennzahl(spalten[1], zahlen.get("standorte"), "Standorte")
    bausteine.kennzahl(spalten[2], zahlen.get("profile_aktiv"), "Aktive Profile")
    bausteine.kennzahl(spalten[3], zahlen.get("vorschlaege"), "Passende Paare")
    schnitt = zahlen.get("score_schnitt")
    bausteine.kennzahl(spalten[4], f"{float(schnitt):.1f} %" if schnitt else "–",
                       "Ø Übereinstimmung")

    st.write("")
    with st.expander("Wie das Matching im Detail funktioniert (für Neugierige)"):
        st.markdown(
            """
**Stufe 1 – die harten Kriterien.** Jedes Paar aus Tier und Mensch wird zuerst gegen
Kriterien wie Garten, Treppen, Verträglichkeit mit Kindern und anderen Tieren, Wohnfläche,
Zeit, Erfahrung, Budget und Entfernung geprüft. Erfüllt auch nur eines davon nicht, scheidet
das Paar aus – mit Begründung. Fehlen Angaben, heißt das Ergebnis „Prüfung offen“, nicht
„passt“.

**Stufe 2 – der Score.** Für alle geeigneten Paare zeigen gewichtete Kategorien, *wie gut*
es wirklich passt: Tierart, Aktivität, Zeit, Wohnsituation, Erfahrung, Verträglichkeit,
Gesundheit, Alltagsrhythmus, Budget, Charakter und Nähe. Wer die Mindestanforderung gerade
so erfüllt, bekommt die halbe Punktzahl, wer deutlich mehr bietet, die volle.

**Stufe 3 – der Vorschlag.** Am Ende empfehlen wir, was geeignet ist, verfügbar ist und den
vom Tierheim festgelegten Mindestscore erreicht.
            """
        )

    st.write("")
    st.markdown(
        """
        <div class="pm-cta">
            <h3>Bereit, loszulegen?</h3>
            <p>Ein paar Angaben zu Ihrem Alltag reichen – die Suche nach dem passenden
               Tier übernehmen wir.</p>
        </div>
        """,
        unsafe_allow_html=True,
    )
    cta_links, cta_rechts = st.columns([1, 1])
    with cta_links:
        if st.button("Jetzt passendes Match finden", type="primary", use_container_width=True,
                      key="cta_unten_profil"):
            bausteine.zur_seite("profil")
    with cta_rechts:
        if st.button("Erst einmal Tiere ansehen", use_container_width=True,
                      key="cta_unten_tiere"):
            bausteine.zur_seite("tiere")

    if auth.rolle() == auth.BESUCHER:
        st.info(
            "Arbeiten Sie in einem Tierheim? Über „Für Mitarbeitende“ in der Seitenleiste "
            "kommen Sie zur internen Ansicht."
        )
