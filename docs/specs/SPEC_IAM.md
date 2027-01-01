# Dépôt `iam` — spécification

Version 1 du 8 octobre 2026, amendée le 9 octobre 2026 (section 2, décision sur la création des coffres). Ce document décrit ce que le nouveau dépôt `iam` doit faire. Il se lit avec `SPEC_COFFRE.md`, qui décrit le dépôt `coffre` branché dessus. Le contrat entre les deux (section 7) est identique dans les deux fichiers : en cas d'écart, c'est celui-ci qui fait foi.

## 1. Rôle

L'IAM est le portail d'entrée de la machine. Il fait quatre choses :

1. **Identifier** : comptes utilisateurs, identifiant et mot de passe, sessions.
2. **Autoriser** : rôles, registre des coffres, propriétaire et partages de chaque coffre.
3. **Tracer** : journal d'audit unique, alimenté par l'IAM et par le coffre.
4. **Présenter** : le dashboard web où l'utilisateur se connecte, voit ses coffres, et où l'administrateur gère comptes, coffres et logs.

Il ne fait pas : stocker ou voir un mot de passe de volume VeraCrypt, monter un volume, toucher aux fichiers d'un coffre.

## 2. Décisions de cadrage

| Sujet | Décision |
| --- | --- |
| Construction | IAM écrit par nous, pas de Keycloak ni équivalent |
| Coffres | Un coffre appartient à un utilisateur et peut être partagé avec d'autres comptes |
| Mot de passe du volume | Distinct du mot de passe du compte ; jamais détenu par l'IAM |
| Exposition | Réseau local uniquement, pas d'accès depuis Internet |
| Dashboard | C'est l'interface web de l'IAM (confirmé) |
| Pile | NestJS 11, React + Vite + MUI, PostgreSQL 17, Prisma, Node 22, Docker Compose (confirmé) |
| Création des comptes et des coffres | L'administrateur crée les comptes et enregistre les coffres (association `volume_file` ↔ propriétaire dans l'IAM) ; le propriétaire d'un coffre peut ensuite le partager lui-même. **Mais** cette association ne peut avoir lieu qu'après une étape physique obligatoire, hors de l'IAM : l'utilisateur doit être présent sur la machine pour définir ou saisir lui-même le mot de passe VeraCrypt du volume concerné. Le mot de passe du volume n'est à aucun moment transmis à distance ni connu de l'administrateur — voir section 6, `POST /admin/vaults`. |

## 3. Architecture

Une seule origine web pour tout, servie par un Traefik unique hébergé dans ce dépôt :

| Chemin | Service | Dépôt |
| --- | --- | --- |
| `https://<IP>/` | Dashboard (frontend IAM) | `iam` |
| `https://<IP>/api/iam/*` | API publique IAM | `iam` |
| `https://<IP>/coffre/*` | Frontend du coffre | `coffre` |
| `https://<IP>/api/coffre/*` | API du coffre | `coffre` |

Conséquences voulues : un seul certificat à accepter par appareil, aucun CORS, cookies `SameSite=Strict`, plus d'écran « adresse du serveur ».

- Traefik (version maintenue, pas 3.1) termine le TLS sur 443, redirige 80, et retire les préfixes. Routes déclarées par fichiers dans `traefik/dynamic/` (`iam.yml`, `coffre.yml`).
- Réseau Docker externe `portail`, créé par ce dépôt ; le dépôt `coffre` s'y raccorde.
- Les routes `/internal/*` de l'IAM ne sont **pas** routées par Traefik : elles ne sont joignables que depuis le réseau `portail`.
- PostgreSQL n'est joignable que par le conteneur IAM, données dans un volume Docker nommé.
- Tous les services font confiance à l'en-tête `X-Forwarded-For` de Traefik et de lui seul (`trust proxy` limité au réseau `portail`) : c'est ce qui corrige le point 5 de l'audit.

Arborescence attendue :

```
iam/
  backend/        NestJS (API publique + API interne)
  frontend/       React/Vite (dashboard)
  traefik/        config statique, routes, certificats (ignorés par git)
  docker-compose.yml
  .env.example
  README.md
```

## 4. Modèle de données

**users** : `id` (uuid), `username` (unique, minuscules), `display_name`, `password_hash`, `role` (`admin` | `user`), `status` (`active` | `disabled`), `must_change_password`, `failed_login_count`, `locked_until`, `created_at`, `last_login_at`.

**sessions** : `id` (uuid, le `sid`), `user_id`, `refresh_token_hash`, `created_at`, `last_seen_at`, `expires_at`, `revoked_at`, `ip`, `user_agent`.

**vaults** : `id` (uuid), `name`, `volume_file` (nom du fichier `.hc`, sans chemin, unique), `owner_id`, `status` (`active` | `archived`), `created_at`.

**vault_grants** : `vault_id`, `user_id`, `permission` (`reader` | `editor`), `granted_by`, `created_at`. Clé unique (`vault_id`, `user_id`). Le propriétaire n'a pas de ligne : son droit vient de `vaults.owner_id`.

**audit_events** : `id`, `at`, `source` (`iam` | `coffre`), `type`, `outcome` (`success` | `failure`), `actor_user_id`, `actor_username` (copie figée), `vault_id`, `target`, `ip`, `user_agent`, `details` (jsonb). Table en ajout seul : aucune route ne modifie ni ne supprime une ligne, hors purge de rétention.

**signing_keys** : `kid`, clé publique, clé privée chiffrée par `IAM_KEY_ENCRYPTION_SECRET`, `created_at`, `retired_at`.

## 5. Authentification et sessions

**Mots de passe.** Argon2id (mémoire 19 Mio, 2 itérations, parallélisme 1). 12 caractères minimum, 128 maximum, pas de règle de composition, refus si égal à l'identifiant. Pas d'inscription libre ni de réinitialisation par e-mail : l'administrateur pose un mot de passe temporaire, à changer à la première connexion (`must_change_password`).

**Premier administrateur.** Créé au premier démarrage à partir de `IAM_BOOTSTRAP_ADMIN_USERNAME`, avec un mot de passe aléatoire affiché une seule fois dans les logs et à changer immédiatement. Si un administrateur existe déjà, rien n'est créé.

**Protection de la connexion.** Message d'erreur unique (« identifiants invalides »), temps de réponse constant même si le compte n'existe pas. Limite par IP réelle : 10 essais par minute. Verrouillage par compte : 5 échecs entraînent 1 minute de blocage, doublée à chaque nouvel échec, plafonnée à 15 minutes.

**Jetons.**

| Jeton | Forme | Durée | Cookie |
| --- | --- | --- | --- |
| Accès | JWT signé EdDSA (Ed25519), en-tête `kid` | 10 minutes | `iam_access`, `HttpOnly`, `Secure`, `SameSite=Strict`, `Path=/` |
| Renouvellement | Aléatoire 256 bits, opaque, stocké haché (SHA-256) | 30 jours glissants | `iam_refresh`, mêmes attributs, `Path=/api/iam/auth` |

Contenu du jeton d'accès : `iss` (`iam`), `aud` (`["iam","coffre"]`), `sub` (id utilisateur), `sid`, `username`, `role`, `iat`, `exp`, `jti`. Il ne contient **pas** la liste des coffres : les droits se demandent à l'API interne, pour qu'un partage retiré prenne effet tout de suite.

**Renouvellement.** `POST /api/iam/auth/refresh` remplace le jeton de renouvellement à chaque usage. Un jeton déjà utilisé qui revient révoque la session entière et écrit un événement `session.refresh_reuse`.

**Révocation.** Déconnexion, désactivation du compte, changement de mot de passe (révoque les autres sessions) et révocation par l'administrateur marquent `revoked_at`. L'effet est immédiat côté IAM, et sous 30 secondes côté coffre (durée du cache de l'API interne).

**Clés.** Paire générée au premier démarrage. Clés publiques exposées sur `GET /api/iam/.well-known/jwks.json`. Rotation par commande d'administration : la nouvelle clé signe, l'ancienne reste publiée 24 heures.

**Protection des requêtes.** Toute requête modifiante doit porter un en-tête `Origin` égal à l'origine du portail et un corps `application/json` ; sinon 403. En-têtes de sécurité stricts, dont une CSP sans script en ligne.

## 6. API publique (`/api/iam`)

| Méthode et route | Accès | Effet |
| --- | --- | --- |
| `POST /auth/login` | public | Vérifie identifiant et mot de passe, ouvre une session, pose les cookies |
| `POST /auth/refresh` | cookie de renouvellement | Renouvelle les deux jetons |
| `POST /auth/logout` | connecté | Révoque la session, efface les cookies, envoie `Clear-Site-Data: "cache"` |
| `GET /me` | connecté | Profil, rôle, `must_change_password` |
| `POST /me/password` | connecté | Change le mot de passe (ancien requis) |
| `GET /me/sessions`, `DELETE /me/sessions/:id` | connecté | Liste et révoque ses propres sessions |
| `GET /me/vaults` | connecté | Coffres possédés ou partagés, avec la permission |
| `GET /me/audit` | connecté | Son propre historique de connexions |
| `GET /vaults/:id/grants`, `PUT /vaults/:id/grants/:userId`, `DELETE /vaults/:id/grants/:userId` | propriétaire ou admin | Voir, donner, retirer un partage |
| `GET /users/lookup?username=` | connecté | Trouver un compte par identifiant exact pour le partage (renvoie id et nom affiché uniquement) |
| `GET/POST /admin/users`, `PATCH /admin/users/:id` | admin | Créer, modifier le rôle, désactiver, réactiver |
| `POST /admin/users/:id/reset-password` | admin | Mot de passe temporaire |
| `DELETE /admin/users/:id/sessions` | admin | Révoque toutes les sessions d'un compte |
| `GET/POST /admin/vaults`, `PATCH /admin/vaults/:id` | admin | Enregistrer un coffre (nom, `volume_file`, propriétaire), changer de propriétaire, archiver. **Prérequis hors API** : l'utilisateur désigné comme propriétaire doit déjà avoir défini/saisi en personne le mot de passe VeraCrypt du volume `volume_file` sur la machine — l'IAM ne vérifie pas ce mot de passe et ne le voit jamais ; `POST /admin/vaults` ne fait qu'enregistrer l'association nom ↔ fichier ↔ propriétaire après coup. |
| `GET /admin/audit` | admin | Journal filtrable (date, type, utilisateur, coffre, résultat), paginé, export CSV |
| `GET /.well-known/jwks.json` | public | Clés publiques |
| `GET /health` | public | État du service |

Règles : toutes les entrées passent par un `ValidationPipe` global (`whitelist`, `forbidNonWhitelisted`, `transform`) et des DTO typés. Un administrateur ne peut ni se désactiver ni retirer son propre rôle s'il est le dernier administrateur actif. Un administrateur n'a pas d'accès automatique au contenu des coffres : il lui faut un partage, comme tout le monde — y compris pour ses propres besoins de dépannage (confirmé).

## 7. Contrat avec le dépôt `coffre`

### 7.1 Ce que le coffre reçoit du navigateur

Le cookie `iam_access`, envoyé automatiquement puisque l'origine est la même. Le backend du coffre vérifie la signature avec le JWKS (mis en cache, rechargé si le `kid` est inconnu), puis `iss`, `aud` contenant `coffre`, et `exp`. Algorithme accepté : EdDSA uniquement.

### 7.2 API interne de l'IAM (`http://iam-backend:3000/internal/v1`)

Authentifiée par l'en-tête `X-Service-Token` (`COFFRE_SERVICE_TOKEN`, comparé en temps constant). Jamais exposée par Traefik.

| Route | Entrée | Sortie |
| --- | --- | --- |
| `POST /authorize` | `{ userId, sid, vaultId? }` | `{ active, role, permission?, vault? }` |
| `GET /users/:userId/vaults` | — | `[{ id, name, volumeFile, permission }]` |
| `POST /audit` | `{ events: [...] }`, 100 au plus | `{ accepted }` |

Détail de `POST /authorize` :

- `active` vaut `false` si le compte est désactivé ou si la session `sid` est révoquée ou expirée.
- `permission` vaut `owner`, `editor`, `reader`, ou `null` si l'utilisateur n'a aucun droit sur `vaultId`.
- `vault` vaut `{ id, name, volumeFile }` quand `permission` n'est pas `null`.

Le coffre peut mettre cette réponse en cache 30 secondes au plus, par triplet (`userId`, `sid`, `vaultId`).

### 7.3 Permissions

| Action dans le coffre | reader | editor | owner |
| --- | --- | --- | --- |
| Monter, déverrouiller, verrouiller | oui | oui | oui |
| Voir, lire, télécharger | oui | oui | oui |
| Envoyer, déplacer, renommer, créer un dossier, mettre à la corbeille, restaurer | non | oui | oui |
| Purger ou vider la corbeille | non | non | oui |
| Partager le coffre (dans l'IAM) | non | non | oui |

Éteindre le PC et verrouiller tous les coffres : rôle `admin` uniquement, quel que soit le partage.

### 7.4 Événements d'audit envoyés par le coffre

Format d'un événement : `{ type, outcome, at, actorUserId, vaultId?, target?, ip, userAgent, details? }`.

Types attendus : `vault.mount`, `vault.unlock`, `vault.lock`, `vault.auto_lock`, `file.upload`, `file.trash`, `file.restore`, `file.purge`, `trash.empty`, `folder.create`, `folder.rename`, `folder.move`, `folder.delete`, `file.move`, `system.shutdown`, `access.denied`.

Ne sont pas journalisés : listages, miniatures, lectures et téléchargements (trop volumineux). Aucun événement ne contient de mot de passe. Si l'IAM est injoignable, le coffre garde les événements en file (1 000 au plus, sur disque) et réessaie ; au-delà, il refuse les actions modifiantes plutôt que de perdre la trace.

### 7.5 Événements écrits par l'IAM lui-même

`auth.login`, `auth.logout`, `auth.lockout`, `session.revoke`, `session.refresh_reuse`, `user.create`, `user.update`, `user.disable`, `user.enable`, `user.password_change`, `user.password_reset`, `vault.register`, `vault.update`, `vault.archive`, `grant.create`, `grant.update`, `grant.delete`, `key.rotate`, `audit.export`.

## 8. Dashboard

| Écran | Pour qui | Contenu |
| --- | --- | --- |
| Connexion | tous | Identifiant, mot de passe ; changement forcé si mot de passe temporaire |
| Mes coffres | tous | Une carte par coffre accessible : nom, propriétaire, permission ; clic = ouverture de `/coffre/?vault=<id>` |
| Partage | propriétaire, admin | Ajouter un compte par identifiant, choisir lecteur ou éditeur, retirer |
| Mon compte | tous | Changer de mot de passe, sessions ouvertes et révocation, dernières connexions |
| Utilisateurs | admin | Créer, désactiver, changer de rôle, réinitialiser le mot de passe, fermer les sessions |
| Coffres | admin | Enregistrer un coffre (après l'étape physique côté propriétaire, voir section 2 et 6), choisir son propriétaire, archiver |
| Journal | admin | Filtres, pagination, export CSV |

Le frontend ne stocke aucun jeton : tout passe par les cookies `HttpOnly`. Sur un 401, il tente un renouvellement puis renvoie à l'écran de connexion.

## 9. Logs et rétention

- Journal d'audit en base, conservé 365 jours (`AUDIT_RETENTION_DAYS`), purgé par une tâche quotidienne qui écrit elle-même un événement `audit.purge`.
- Logs techniques en JSON sur la sortie standard, avec rotation Docker (10 Mo × 5 fichiers). Jamais de mot de passe, de jeton ni de corps de requête d'authentification dans ces logs.
- Sauvegarde : commande documentée de `pg_dump` vers un dossier hors conteneur.

## 10. Configuration

`.env` à la racine, modèle dans `.env.example`. Le service refuse de démarrer si un secret est absent, plus court que 32 caractères ou égal à la valeur d'exemple.

| Variable | Rôle |
| --- | --- |
| `PORTAL_HOST` | IP ou nom local du PC, utilisé pour le contrôle de l'en-tête `Origin` |
| `POSTGRES_PASSWORD` | Mot de passe de la base |
| `IAM_KEY_ENCRYPTION_SECRET` | Chiffre les clés privées de signature en base |
| `COFFRE_SERVICE_TOKEN` | Secret partagé avec le backend du coffre pour l'API interne |
| `IAM_BOOTSTRAP_ADMIN_USERNAME` | Identifiant du premier administrateur |
| `ACCESS_TOKEN_TTL_MINUTES`, `REFRESH_TOKEN_TTL_DAYS`, `AUDIT_RETENTION_DAYS` | Durées, valeurs par défaut 10, 30 et 365 |

## 11. Qualité

- Images Docker sur Node 22, `npm ci`, utilisateur non root, `npm audit` sans vulnérabilité haute ou critique.
- Tests automatisés obligatoires sur : connexion et verrouillage, renouvellement et réutilisation de jeton, révocation, contrôle des rôles sur chaque route d'administration, règles de partage, API interne (jeton de service, réponses de `authorize`).
- Lint et tests lancés par une CI GitHub Actions à chaque push.

## 12. Hors périmètre de la version 1

Second facteur (TOTP), accès depuis Internet, certificat public, connexion par un fournisseur externe, création du fichier `.hc` depuis le dashboard (l'utilisateur crée le volume avec VeraCrypt en personne, puis l'admin l'enregistre — voir section 2), groupes d'utilisateurs.

## 13. Ordre de livraison

1. Socle : Traefik à origine unique, base, comptes, connexion, sessions, JWKS, journal, écrans Connexion et Mon compte.
2. Administration : utilisateurs, journal filtrable.
3. Coffres : registre, partages, écran Mes coffres, API interne.
4. Raccordement du dépôt `coffre` et tests de bout en bout des deux dépôts ensemble.

## 14. Critères d'acceptation

- Un compte désactivé perd l'accès au dashboard immédiatement et au coffre en moins de 30 secondes.
- Un partage retiré ferme l'accès au coffre en moins de 30 secondes, sans déconnexion.
- Cinq mauvais mots de passe sur un compte ne bloquent ni les autres comptes ni les autres appareils.
- Aucune route `/internal` ne répond depuis le réseau local.
- Chaque action des sections 7.4 et 7.5 apparaît dans le journal avec utilisateur, IP réelle et résultat.
- Le mot de passe d'un volume n'apparaît dans aucune table, aucun log, aucun événement.
- `POST /admin/vaults` ne peut jamais réussir à faire quoi que ce soit avec le mot de passe d'un volume : l'API n'a même pas de champ pour le recevoir.
