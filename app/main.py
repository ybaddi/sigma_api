"""SIGMA - application fictive de gestion des missions de contrôle (formation DevSecOps).

Ne pas utiliser en production : certaines routes sont volontairement vulnérables
pour les démonstrations (SonarQube D4, OWASP ZAP D7).
"""
import os

from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import HTMLResponse

from app import db
from app.securite import ajouter_entetes, peut_lire

app = FastAPI(title="SIGMA", version="1.0")

# D7 : la première analyse ZAP se fait sans ces en-têtes (alertes),
# la seconde avec SIGMA_SECURE_HEADERS=1 (alertes corrigées).
if os.getenv("SIGMA_SECURE_HEADERS", "0") == "1":
    app.middleware("http")(ajouter_entetes)


@app.get("/", response_class=HTMLResponse)
def accueil():
    return """<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><title>SIGMA</title></head>
<body>
  <h1>SIGMA - Missions de contrôle</h1>
  <ul>
    <li><a href="/health">État du service</a></li>
    <li><a href="/api/missions?organisme=ONDA">Missions ONDA</a></li>
    <li><a href="/api/legacy/missions?organisme=ONDA">Recherche (ancienne version)</a></li>
  </ul>
</body></html>"""


@app.get("/health")
def health():
    return {"statut": "ok"}


@app.get("/api/missions")
def rechercher_missions(organisme: str):
    """Version correcte : requête paramétrée."""
    return db.missions_par_organisme(organisme)


@app.get("/api/legacy/missions")
def rechercher_missions_legacy(organisme: str):
    """VOLONTAIREMENT VULNÉRABLE (injection SQL) - support des démonstrations D4 et D7."""
    return db.missions_par_organisme_vulnerable(organisme)


@app.get("/api/rapports/{rapport_id}")
def lire_rapport(rapport_id: int, x_utilisateur: str = Header(...)):
    """L'en-tête X-Utilisateur remplace ici l'identité fournie par le SSO (simplification de démonstration)."""
    rapport = db.rapport(rapport_id, x_utilisateur)
    if rapport is None:
        raise HTTPException(status_code=404, detail="Rapport introuvable")
    if not peut_lire(db.missions_de(x_utilisateur), rapport["mission_id"]):
        raise HTTPException(status_code=403, detail="Accès refusé")
    return rapport
