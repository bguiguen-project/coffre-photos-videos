# Projet IAM — décisions de cadrage

Dernière mise à jour : 12 octobre 2026

## Contexte

Deux nouveaux dépôts remplacent le POC `bguiguen56/POC_Coffre_Photos_Videos` :

- `iam` : comptes, sessions, rôles, registre et partage des coffres, journal d'audit, dashboard. Spécification : `claude/SPEC_IAM.md`.
- `coffre` : reprise du POC (commit `3488113` : correctifs de l'audit et défauts relevés à la relecture corrigés, sur NestJS 11), adaptée pour fonctionner avec l'IAM. Spécification : `claude/SPEC_COFFRE.md`.

L'audit du POC et la vérification des correctifs sont dans le doc « Audit — POC Coffre Photos/Vidéos ».

## Décisions prises par Bastien

1. IAM construit nous-mêmes, pas de produit existant.
2. Un coffre par utilisateur, partageable avec d'autres comptes.
3. Mot de passe du volume VeraCrypt distinct du mot de passe du compte ; l'IAM ne le détient jamais.
4. Usage strictement local pour l'instant.
5. Le dashboard est l'interface web de l'IAM.
6. Pile : NestJS 11, React + Vite + MUI, PostgreSQL 17, Prisma, Node 22, Docker Compose.
7. Déverrouillage par session : un utilisateur autorisé doit saisir le mot de passe du volume même si le coffre est déjà monté par un autre. Sans cette règle, le mot de passe du volume distinct du compte (décision 3) ne protège plus rien une fois le coffre ouvert par quelqu'un.
8. Un administrateur n'a pas d'accès automatique au contenu des coffres : il lui faut un partage explicite, comme tout le monde — y compris pour ses propres besoins de dépannage.
9. Création des comptes et des coffres (**ajustée le 9 octobre 2026**) : l'administrateur crée les comptes utilisateurs et enregistre les coffres dans l'IAM (association `volume_file` ↔ `owner_id`), mais cette association ne peut avoir lieu qu'**après** une étape physique obligatoire : l'utilisateur doit être présent sur la machine pour définir ou saisir lui-même le mot de passe VeraCrypt du volume (création du `.hc` ou accès à un volume existant). Le mot de passe du volume n'est à aucun moment transmis à distance ni connu de l'administrateur ou de l'IAM — cohérent avec la décision 3. Le propriétaire d'un coffre peut ensuite le partager lui-même (lecteur ou éditeur), sans repasser par l'admin.

10. Service hôte du coffre maintenu en LocalSystem (12 octobre 2026) : pas de compte Windows dédié. Risque et garde-fous documentés dans `SPEC_COFFRE.md`, section 4.2.

11. Fichiers des coffres (1er janvier 2027) : ils peuvent être rangés dans des sous-dossiers de `VOLUMES_DIR`, et se choisissent dans la liste des fichiers trouvés. Pas de chemin libre : le service hôte a tous les droits sur Windows, et ne doit pouvoir ouvrir que les fichiers de ce dossier. Cette décision remplace « un nom de fichier, sans chemin » dans les deux spécifications.

## Choix faits par Claude dans les spécifications, à confirmer

- Une seule origine web (`https://<IP>/`), Traefik unique hébergé dans le dépôt `iam`, coffre servi sous `/coffre` et `/api/coffre`.
- Jeton d'accès JWT EdDSA de 10 minutes en cookie, vérifié par le coffre via JWKS ; droits sur les coffres demandés à l'API interne de l'IAM (cache 30 s).
- Noms des dépôts : `iam` et `coffre` (provisoires).

## Conséquences à garder en tête

- Un volume VeraCrypt n'a qu'un seul mot de passe : partager un coffre suppose de transmettre ce mot de passe au destinataire par un autre canal.
- Un volume monté l'est pour toute la machine : le backend du coffre vérifie le droit à chaque requête.
- Enregistrer un nouveau coffre dans l'IAM (décision 9) suppose toujours un passage physique de l'utilisateur sur la machine avant que l'admin puisse faire l'association — ce n'est jamais une opération 100 % à distance.
