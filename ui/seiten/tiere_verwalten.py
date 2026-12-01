"""Tiere verwalten: bestehende Seite plus Abschnitt zum endgueltigen Loeschen."""

from __future__ import annotations

import streamlit as st

import auth

from seiten import mitarbeiter_tiere, tier_endgueltig


def zeige() -> None:
    mitarbeiter_tiere.zeige()
    st.divider()
    tier_endgueltig.abschnitt(auth.standort_id())
