"""Contrôles de sécurité de SIGMA."""


def peut_lire(missions_utilisateur, mission_id):
    """Besoin d'en connaître : un inspecteur ne lit que les rapports de ses missions."""
    return mission_id in set(missions_utilisateur)


async def ajouter_entetes(request, call_next):
    """En-têtes de sécurité HTTP (corrige les alertes de la démonstration ZAP)."""
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Content-Security-Policy"] = "default-src 'self'; frame-ancestors 'none'"
    response.headers["Referrer-Policy"] = "no-referrer"
    response.headers["Cache-Control"] = "no-store"
    return response
