"""Accès à la base PostgreSQL de SIGMA.

La connexion est ouverte à la demande : l'application démarre et répond sur /health
même sans base (utile pour le scan ZAP dans le pipeline et pour la démo Kubernetes).
"""
import os

import psycopg
from psycopg.rows import dict_row


def _connexion():
    return psycopg.connect(os.environ["DATABASE_URL"], row_factory=dict_row)


def missions_par_organisme(organisme):
    with _connexion() as cx:
        return cx.execute(
            "SELECT id, organisme, intitule FROM sigma.missions WHERE organisme = %s",
            (organisme,),
        ).fetchall()


def missions_par_organisme_vulnerable(organisme):
    # A NE JAMAIS FAIRE : la saisie est concaténée dans la requête SQL.
    # Essai : /api/legacy/missions?organisme=' OR '1'='1
    with _connexion() as cx:
        sql = f"SELECT id, organisme, intitule FROM sigma.missions WHERE organisme = '{organisme}'"
        return cx.execute(sql).fetchall()


def missions_de(inspecteur):
    with _connexion() as cx:
        lignes = cx.execute(
            "SELECT mission_id FROM sigma.affectations WHERE inspecteur = %s",
            (inspecteur,),
        ).fetchall()
        return [ligne["mission_id"] for ligne in lignes]


def rapport(rapport_id, inspecteur):
    with _connexion() as cx:
        # Transmet l'identité à PostgreSQL pour la Row-Level Security (module 5).
        cx.execute("SELECT set_config('sigma.user', %s, true)", (inspecteur,))
        return cx.execute(
            "SELECT id, mission_id, titre, statut FROM sigma.rapports WHERE id = %s",
            (rapport_id,),
        ).fetchone()
