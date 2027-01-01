# Dépôt `coffre` — spécification

Version 1 du 8 octobre 2026, amendée les 9 et 12 octobre 2026 (section 4.4 : défauts corrigés dans le POC ; section 4.2 : maintien en LocalSystem). Ce document décrit le nouveau dépôt `coffre` : il reprend le POC `bguiguen56/POC_Coffre_Photos_Videos` (commit `3488113` : correctifs de l'audit du 8 octobre et tous les défauts de la section 4.4 corrigés, sur NestJS 11) et l'adapte pour fonctionner avec le dépôt `iam`. Il se lit avec `SPEC_IAM.md`. Le contrat entre les deux (section 6) est recopié de `SPEC_IAM.md`, qui fait foi en cas d'écart.

## 1. Ce qui change par rapport au POC

| Sujet | POC | Dépôt `coffre` |
| --- | --- | --- |
| Connexion | Compte unique dans le `.env`, JWT signé par le backend | Aucune : le backend vérifie le jeton émis par l'IAM |
| Droits | Toute session peut tout faire | Permission par coffre (`reader`, `editor`, `owner`) et rôle `admin`, demandés à l'IAM |
| Coffres | Un seul volume, une lettre fixe | Plusieurs volumes montés en même temps, une lettre par coffre |
| Déverrouillage | Monté par un utilisateur = ouvert à tous | Chaque session doit prouver qu'elle connaît le mot de passe du volume |
| Adresses | Deux ports, deux certificats à accepter, CORS | Une seule origine, sous `/coffre` et `/api/coffre`, derrière le Traefik de l'IAM |
| Traefik | Dans le dépôt | Supprimé ici, fourni par `iam` |
| Journal | Fichiers texte techniques | Événements d'audit envoyés à l'IAM |
| Service hôte | LocalSystem | LocalSystem conservé, risque documenté (4.2) |

Ce qui est repris tel quel : le découpage frontend / backend relais / service hôte Windows, le streaming de bout en bout, l'upload par morceaux reprenable, la corbeille à 30 jours, les miniatures, la validation des chemins et des types de fichiers, le démontage automatique par inactivité, le refus de démarrer avec un secret d'exemple, la validation des entrées par DTO.

## 2. Architecture

```
navigateur → Traefik (dépôt iam, https://<IP>/)
    /coffre/*      → frontend coffre (Docker)
    /api/coffre/*  → backend coffre (Docker) → service hôte (Windows, 127.0.0.1:4001) → VeraCrypt → lecteurs
                          ↕ API interne IAM (réseau Docker « portail »)
```

- Le `docker-compose.yml` de ce dépôt ne publie aucun port : les deux conteneurs rejoignent le réseau Docker externe `portail` créé par le dépôt `iam`.
- Le frontend est construit avec `base: '/coffre/'` ; le backend sert ses routes sans préfixe, Traefik retire `/api/coffre`.
- Le backend fait confiance à `X-Forwarded-For` venant de Traefik uniquement, pour journaliser l'IP réelle.
- Le service hôte reste sur `127.0.0.1`, protégé par `HOST_SERVICE_TOKEN`.

Arborescence attendue :

```
coffre/
  backend/        NestJS 11 (vérification du jeton, droits, relais)
  frontend/       React/Vite (galerie)
  host-service/   Node natif Windows (VeraCrypt, fichiers)
  docker-compose.yml
  start.ps1
  .env.example
  README.md
```

## 3. Backend

### 3.1 Authentification

- Supprimer `AuthService`, `AuthController`, `scripts/hash-password.js`, les variables `ADMIN_*` et `JWT_SECRET`.
- `IamAuthGuard` global : lit le cookie `iam_access`, vérifie la signature EdDSA avec le JWKS de l'IAM (`http://iam-backend:3000/api/iam/.well-known/jwks.json`, en cache, rechargé sur `kid` inconnu), puis `iss`, `aud` contenant `coffre` et `exp`. Place `{ userId, sid, username, role }` sur la requête. Aucun jeton accepté en paramètre d'URL.
- Toute requête modifiante doit porter un en-tête `Origin` égal à l'origine du portail ; sinon 403.

### 3.2 Autorisation

- `VaultAccessGuard` sur toutes les routes `/vaults/:vaultId/*` : appelle `POST /internal/v1/authorize` de l'IAM avec `{ userId, sid, vaultId }`, met la réponse en cache 30 secondes au plus. `active: false` donne 401 ; `permission: null` donne 404 (ne pas révéler qu'un coffre existe).
- Décorateur `@RequirePermission('reader' | 'editor' | 'owner')` par route, selon le tableau 6.3.
- Décorateur `@RequireUnlocked()` sur toutes les routes de contenu : voir 3.3.
- IAM injoignable et cache expiré : 503, jamais d'accès par défaut.

### 3.3 Déverrouillage par session

Monter un volume l'ouvre pour toute la machine. Pour qu'un autre utilisateur autorisé ne profite pas d'un coffre monté sans en connaître le mot de passe :

1. Coffre non monté : `POST /vaults/:id/mount { password }` le monte et marque la session courante comme déverrouillée.
2. Coffre déjà monté par quelqu'un d'autre : `POST /vaults/:id/unlock { password }` fait vérifier le mot de passe par le service hôte (4.3) et marque la session comme déverrouillée.
3. Sans déverrouillage, toute route de contenu répond 423 avec le code `VAULT_LOCKED_FOR_SESSION`.

L'état « déverrouillé » est gardé en mémoire du backend par couple (`sid`, `vaultId`). Il tombe quand le volume est démonté, quand la session IAM est révoquée, ou au redémarrage du backend. `mount` et `unlock` sont limités à 5 essais par minute par utilisateur et par coffre.

### 3.4 Routes (`/api/coffre`)

| Route | Permission | Remarque |
| --- | --- | --- |
| `GET /vaults` | connecté | Liste issue de `GET /internal/v1/users/:userId/vaults`, enrichie de `mounted` et `unlocked` |
| `GET /vaults/:id/status` | reader | `mounted`, `unlocked`, espace disque si déverrouillé |
| `POST /vaults/:id/mount`, `POST /vaults/:id/unlock` | reader | Voir 3.3 |
| `POST /vaults/:id/lock` | reader | Démonte le volume pour tous ; envoie `Clear-Site-Data: "cache"` |
| `GET /vaults/:id/files`, `/files/:name`, `/files/:name/thumbnail`, `/folders`, `/library`, `/trash`, `/trash/:name/thumbnail` | reader | Mêmes paramètres que le POC |
| `POST /vaults/:id/files/upload/*`, `POST /files/move`, `DELETE /files/:name`, `POST/PATCH/DELETE /folders`, `POST /folders/move`, `POST /trash/:name/restore` | editor | |
| `DELETE /vaults/:id/trash/:name`, `DELETE /vaults/:id/trash` | owner | Suppression définitive |
| `POST /system/shutdown`, `POST /system/shutdown/cancel`, `POST /system/lock-all` | rôle `admin` | Remplace `/vault/shutdown` |
| `GET /health` | public | |

L'ancienne route d'upload en un seul envoi (`POST /files/upload`, multipart) est supprimée : seul l'upload par morceaux reste.

### 3.5 Audit

Chaque action de la liste 6.4 produit un événement envoyé à `POST /internal/v1/audit`, par lots, avec utilisateur, coffre, IP réelle et résultat. Un refus d'accès (403, 404 de droit, 423) produit `access.denied`. File d'attente sur disque de 1 000 événements si l'IAM est injoignable ; file pleine : les actions modifiantes sont refusées (503).

## 4. Service hôte

### 4.1 Plusieurs coffres

- Toutes les routes passent sous `/vaults/:vaultId/...`. Le backend fournit `volumeFile` (reçu de l'IAM) dans le corps de `mount` ; le service hôte n'accepte qu'un nom de fichier `.hc` présent dans `VOLUMES_DIR` (`path.basename`, extension vérifiée).
- La lettre de lecteur est choisie par le service dans `DRIVE_LETTERS` (par exemple `V,W,X,Y`), jamais par l'appelant. Plus de lettre libre : 409 `NO_FREE_LETTER`.
- État en mémoire par coffre : `vaultId`, `volumeFile`, lettre, date de montage, dernière activité, vérificateur de mot de passe.
- Toutes les fonctions de `files.js`, `trash.js`, `thumbnails.js` et `uploads.js` reçoivent la lettre du coffre résolue par le service à partir de `vaultId`. Un `vaultId` non monté : 409 `NOT_MOUNTED`.
- Les sessions d'upload sont liées à `vaultId` et à l'utilisateur (`X-User-Id` transmis par le backend) : un autre utilisateur ne peut ni continuer ni annuler un upload.
- Démontage automatique par coffre après `INACTIVITY_TIMEOUT_MINUTES` sans requête sur **ce** coffre ; les routes `status` ne comptent pas comme activité. Chaque démontage automatique est signalé au backend (interrogation de `GET /events` par le backend) pour produire l'événement `vault.auto_lock`.
- Au démarrage du service : démonter toutes les lettres de `DRIVE_LETTERS` encore montées, puisque l'état en mémoire est perdu.

### 4.2 Compte de service

**Décision du 12 octobre 2026 : le service reste en LocalSystem.** Bastien ne crée pas de compte Windows dédié.

Risque accepté : LocalSystem a tous les droits sur la machine. Une faille exploitable dans le service hôte (traversée de chemin, injection dans la ligne de commande VeraCrypt, dépendance vulnérable) donnerait le contrôle complet du PC, pas seulement des coffres. Ce qui limite ce risque, et doit donc être conservé :

- le service n'écoute que sur `127.0.0.1` et exige `HOST_SERVICE_TOKEN` (comparé en temps constant) ;
- il n'accepte de l'appelant ni lettre de lecteur ni chemin de volume : seulement un nom de fichier `.hc` vérifié dans `VOLUMES_DIR` (4.1) ;
- VeraCrypt est lancé par `execFile` avec des arguments séparés, jamais par un shell ;
- chemins de fichiers et de dossiers validés (segments, traversée, noms réservés) ;
- `npm audit` sans vulnérabilité haute ou critique sur le service hôte.

Le support optionnel d'un compte dédié dans `install-service.js` (`HOST_SERVICE_ACCOUNT`) est conservé, pour pouvoir revenir sur cette décision sans réécrire l'installation.

### 4.3 Vérification du mot de passe d'un coffre déjà monté

Au montage réussi, le service calcule un vérificateur du mot de passe (scrypt, sel aléatoire) et le garde en mémoire tant que le volume est monté. `POST /vaults/:vaultId/verify-password { password }` compare en temps constant et répond `{ valid }`. Le vérificateur est effacé au démontage. Le mot de passe lui-même n'est jamais conservé ni journalisé.

### 4.4 Défauts du POC à corriger pendant la reprise

Relevés à la relecture du commit `76ea9ab`. **Tous corrigés dans le POC** (commits `6843292`, `a621fd0`, `3488113`) — il reste à vérifier pendant la reprise que chaque correctif survit au passage multi-coffres (4.1) :

1. **Annulation d'une suppression — corrigé dans `6843292`.** `DELETE /files/:name` renvoyait le nom d'origine au lieu du nom réel en corbeille ; en cas de collision, « Annuler » restaurait un autre fichier. Le service hôte renvoie maintenant le nom réel (`trash.js#moveToTrash`), et le frontend le capture pour l'utiliser dans « Annuler ». À vérifier pendant la reprise : que la même logique survit au découpage par coffre (3.1) et à la permission `editor` (6.3).
2. **Miniatures orphelines — corrigé dans `a621fd0`.** La clé de cache est devenue l'empreinte SHA-256 du chemin relatif (l'aplatissement `a/b` → `a__b` était ambigu et pouvait dépasser la longueur de chemin Windows). Les miniatures suivent le fichier (`thumbnails.js#moveThumbnails`) : déplacement, renommage ou déplacement de dossier, mise en corbeille, restauration. Un balayage (`sweepOrphans`) supprime au montage puis toutes les 24 h celles dont la source n'existe plus. En multi-coffres : un balayage par volume monté.
3. **Délai d'upload — corrigé dans `6843292`.** `req.setTimeout(0)` ne levait pas `server.requestTimeout` (vérifié sur Node 22 : réponse 408 malgré l'appel). Code et commentaires trompeurs retirés ; la limite globale de 10 minutes suffit largement aux morceaux de 4 Mo de l'upload chunké, seul chemin utilisé par le front.
4. **Dépendances — corrigé dans `3488113`.** Backend sur NestJS 11 (Express 5) : `npm audit` à 0 vulnérabilité, dépendances de dev comprises.
5. **Concurrence des morceaux — corrigé dans `a621fd0`.** `appendChunk`, `completeUpload` et `cancelUpload` sont sérialisés par session d'upload (`uploads.js#runExclusive`).
6. **Taille d'upload — corrigé dans `a621fd0`.** `size` plafonné à l'initialisation (`MAX_UPLOAD_BYTES`, 20 Go par défaut, 413) et envoi refusé (507) si l'espace libre du volume, moins ce que les autres uploads en cours vont encore écrire, est insuffisant. En multi-coffres : calcul par volume.

## 5. Frontend

- Supprimer les écrans « adresse du serveur » et « connexion », et `vault_server_url` du stockage local. Les appels deviennent relatifs (`/api/coffre/...`), sans `credentials: 'include'` particulier puisque l'origine est la même.
- Sur un 401 : tenter `POST /api/iam/auth/refresh`, rejouer la requête une fois, sinon rediriger vers `/?next=<url courante>`.
- Entrée par `/coffre/?vault=<id>` depuis le dashboard. Sans paramètre : écran de choix à partir de `GET /vaults`.
- Écran de déverrouillage : un seul champ, qui appelle `mount` ou `unlock` selon `status.mounted`.
- Masquer les actions interdites par la permission (pas d'envoi ni de suppression pour un `reader`, pas de purge pour un `editor`) ; le backend reste la seule autorité.
- Bouton d'extinction et « verrouiller tous les coffres » visibles pour le rôle `admin` seulement.
- Lien « Retour au tableau de bord » vers `/`.
- Découper `App.jsx` (plus de 4 000 lignes) en modules par écran pendant la reprise.

## 6. Contrat avec le dépôt `iam`

### 6.1 Ce que le coffre reçoit du navigateur

Le cookie `iam_access`, envoyé automatiquement puisque l'origine est la même. Le backend du coffre vérifie la signature avec le JWKS (mis en cache, rechargé si le `kid` est inconnu), puis `iss`, `aud` contenant `coffre`, et `exp`. Algorithme accepté : EdDSA uniquement. Contenu utile : `sub` (id utilisateur), `sid`, `username`, `role`.

### 6.2 API interne de l'IAM (`http://iam-backend:3000/internal/v1`)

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

### 6.3 Permissions

| Action dans le coffre | reader | editor | owner |
| --- | --- | --- | --- |
| Monter, déverrouiller, verrouiller | oui | oui | oui |
| Voir, lire, télécharger | oui | oui | oui |
| Envoyer, déplacer, renommer, créer un dossier, mettre à la corbeille, restaurer | non | oui | oui |
| Purger ou vider la corbeille | non | non | oui |
| Partager le coffre (dans l'IAM) | non | non | oui |

Éteindre le PC et verrouiller tous les coffres : rôle `admin` uniquement, quel que soit le partage.

### 6.4 Événements d'audit envoyés par le coffre

Format d'un événement : `{ type, outcome, at, actorUserId, vaultId?, target?, ip, userAgent, details? }`.

Types attendus : `vault.mount`, `vault.unlock`, `vault.lock`, `vault.auto_lock`, `file.upload`, `file.trash`, `file.restore`, `file.purge`, `trash.empty`, `folder.create`, `folder.rename`, `folder.move`, `folder.delete`, `file.move`, `system.shutdown`, `access.denied`.

Ne sont pas journalisés : listages, miniatures, lectures et téléchargements (trop volumineux). Aucun événement ne contient de mot de passe. Si l'IAM est injoignable, le coffre garde les événements en file (1 000 au plus, sur disque) et réessaie ; au-delà, il refuse les actions modifiantes plutôt que de perdre la trace.

## 7. Configuration

`.env` à la racine. Les services refusent de démarrer si un secret est absent, plus court que 32 caractères ou égal à la valeur d'exemple.

| Variable | Lu par | Rôle |
| --- | --- | --- |
| `PORTAL_ORIGIN` | backend | Origine du portail, par exemple `https://192.168.1.20`, pour le contrôle de `Origin` |
| `IAM_INTERNAL_URL` | backend | `http://iam-backend:3000` |
| `COFFRE_SERVICE_TOKEN` | backend | Secret partagé avec l'IAM (même valeur dans les deux dépôts) |
| `HOST_SERVICE_TOKEN` | backend, service hôte | Secret partagé entre les deux |
| `HOST_SERVICE_PORT` | backend, service hôte | 4001 par défaut |
| `VERACRYPT_EXE`, `VOLUMES_DIR` | service hôte | Chemins VeraCrypt |
| `DRIVE_LETTERS` | service hôte | Lettres utilisables, par exemple `V,W,X,Y` |
| `INACTIVITY_TIMEOUT_MINUTES` | service hôte | 30 par défaut |
| `MAX_UPLOAD_BYTES` | service hôte | 20 Go par défaut |
| `HOST_SERVICE_ACCOUNT`, `HOST_SERVICE_ACCOUNT_PASSWORD` | installation | Compte Windows dédié, facultatif (non utilisé, voir 4.2) |

Disparaissent : `ADMIN_USERNAME`, `ADMIN_PASSWORD_HASH`, `JWT_SECRET`, `BACKEND_PORT`, `FRONTEND_PORT`, `DEFAULT_SERVER_URL`, `DEFAULT_DRIVE_LETTER`, `DEFAULT_VOLUME_FILE`.

## 8. Qualité

- Images Docker sur Node 22, `npm ci`, utilisateur non root ; `npm audit` sans vulnérabilité haute ou critique dans les trois projets.
- Tests automatisés obligatoires sur : rejet d'un jeton invalide, expiré ou d'une autre audience ; chaque permission du tableau 6.3 ; déverrouillage par session ; validation des chemins (traversée, noms réservés) ; collisions de noms en corbeille ; upload par morceaux (décalage, dépassement, concurrence).
- Lint et tests lancés par une CI GitHub Actions à chaque push.

## 9. Migration depuis le POC

1. Créer le dépôt `coffre` à partir du POC au commit `3488113`, sans le dossier `traefik/`.
2. Dans l'IAM : créer ton compte, enregistrer le volume existant (son `volume_file`) avec toi comme propriétaire — après avoir vérifié en personne que son mot de passe VeraCrypt est bien celui que tu veux garder (voir `SPEC_IAM.md` section 2 et 6).
3. Démarrer `iam`, puis `coffre`. Le contenu du volume n'a pas à être modifié : albums, corbeille et fichiers sont repris tels quels. Les miniatures se régénèrent.
4. Arrêter et désinstaller l'ancien service Windows du POC avant d'installer le nouveau.

## 10. Ordre de livraison

1. Reprise du POC (déjà sur NestJS 11, section 4.4 entièrement corrigée), passage sous `/coffre` et `/api/coffre`.
2. `IamAuthGuard`, suppression de la connexion locale, redirection vers le dashboard.
3. Service hôte multi-coffres, routes `/vaults/:id`, permissions, déverrouillage par session.
4. Événements d'audit, routes `system` réservées à l'administrateur.
5. Tests de bout en bout avec le dépôt `iam`.

## 11. Critères d'acceptation

- Sans cookie IAM valide, toute route sauf `/health` répond 401.
- Un utilisateur sans partage reçoit 404 sur un coffre qui existe.
- Un `reader` ne peut ni envoyer ni supprimer ; un `editor` ne peut pas purger la corbeille.
- Deux coffres montés en même temps restent étanches : aucun appel sur le coffre A ne lit ou n'écrit dans le coffre B.
- Un utilisateur autorisé qui ne connaît pas le mot de passe du volume n'accède à aucun fichier d'un coffre monté par un autre.
- Un coffre inactif 30 minutes se démonte même si un onglet reste ouvert, sans affecter les autres coffres.
- Le service hôte n'accepte que des noms de volume `.hc` présents dans `VOLUMES_DIR` et ne lance jamais VeraCrypt par un shell (garde-fous du maintien en LocalSystem, voir 4.2).
- Chaque action de la liste 6.4 apparaît dans le journal de l'IAM avec le bon utilisateur et la bonne IP.
- Déplacer un fichier ou renommer un dossier ne laisse pas sa miniature orpheline sur le disque (voir 4.4, point 2).
