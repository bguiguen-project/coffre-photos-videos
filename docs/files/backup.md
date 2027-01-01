# Backup

A disk always ends up breaking. What to copy, by order of importance:

| What | Where | If it is lost |
|---|---|---|
| The vaults | The `.hc` files of `C:\VeracryptVault`, subfolders included | The photos are lost |
| Their passwords | Your head, and a paper | The photos are lost |
| The accounts and the shares | The database | To be created again, by hand |
| The settings | `.env` | The database cannot be opened any more |

## The vaults

1. **Close the vault** in the gallery: the copy of an open vault can be damaged.
2. Copy the `.hc` file on another disk, which does not stay connected.
3. Once in a while, open the copy with VeraCrypt. A backup that was never opened is not a backup.

The copy is encrypted like the original: it can stay at a friend's.

!!! tip

    Two copies on two disks, used in turn: if the computer breaks during a copy, the other one is intact.

## The accounts

From the folder of the project:

```bash
docker compose exec postgres pg_dump --username postgres --format custom --file /tmp/accounts.dump iam
docker compose cp postgres:/tmp/accounts.dump accounts.dump
```

Keep `accounts.dump` with a copy of `.env`, which contains the secrets: not in a place that others read.

To give them back to a new installation, before anyone has used it:

```bash
docker compose stop iam-backend
docker compose cp accounts.dump postgres:/tmp/accounts.dump
docker compose exec postgres pg_restore --username postgres --dbname iam --clean --if-exists /tmp/accounts.dump
docker compose start iam-backend
```

`IAM_KEY_ENCRYPTION_SECRET` must be the one of the old `.env`. Otherwise, run once:

```bash
docker compose exec iam-backend node dist/cli/rotate-keys.js
```

## A new computer

1. Put the vaults in `C:\VeracryptVault`.
2. Copy the old `.env` in the folder of the project.
3. Follow [Installation](installation.md): the script keeps the secrets, and finds the new address.
4. Give the accounts back, as above.
