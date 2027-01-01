# Security

## What is protected

| Against | How |
|---|---|
| Someone who steals the computer or a disk | The vaults are encrypted by VeraCrypt. Turned off, or closed, nothing can be read |
| Someone on the Wi-Fi who listens | Everything goes through HTTPS |
| Someone who finds an account password | The password of the vault is also needed, on each device |
| Someone who has a right on one vault | The others do not exist for them. Each request is checked |
| An administrator who is too curious | They manage the accounts. Without a share and the password of the vault, they see no photo |
| A session left open | It can be closed from **Mon compte**. A vault closes by itself after thirty minutes |
| A wrong click | Trash for thirty days, and only the owner empties it |

## What is not

To know, rather than to discover:

- **While a vault is open, it is a drive of the computer.** Someone who uses this Windows session, or a virus,
  reads it like any other drive. Close the vaults when nobody looks at them.
- **The administrator of Windows can do everything on it**, like installing something that records a password.
  Trust in this person is not replaced by any software.
- **The Windows service has every right on the computer**, because VeraCrypt needs it. What limits it is in
  [its decisions](https://github.com/bguiguen-project/coffre-photos-videos-service-windows/tree/main/docs/decisions).
- **The list of the accounts, the names of the vaults and the log are not encrypted.** No name of photo is
  there.
- **The browser can keep small pictures** when a vault closes by itself. On a computer that is not yours, use a
  private window.
- **With Docker Desktop, the log shows the address of Docker** and not the one of the phone. The account, the
  browser and the time are right.
- **It is made for a house.** Do not open it on the Internet by a rule of your router. To see the photos from
  outside, a VPN to the house is the right way.

## The secrets

| Secret | Where | Role |
|---|---|---|
| `POSTGRES_PASSWORD`, `IAM_DB_PASSWORD` | `.env` | Database of the accounts |
| `IAM_KEY_ENCRYPTION_SECRET` | `.env` | Protects the keys that sign the sessions |
| `COFFRE_SERVICE_TOKEN` | `.env` | Between the two API |
| `HOST_SERVICE_TOKEN` | `.env`, and `C:\ProgramData\coffre-photos-videos\service.env` | Between Docker and the Windows service |

They are created by `install.bat`, different on each computer, and readable only by the person who installed
it, by Windows and by its administrators.

To replace `COFFRE_SERVICE_TOKEN`, empty its value in `.env`, then run `install.bat`. For
`HOST_SERVICE_TOKEN`, write a new value of 64 characters in `service.env`, restart the service, then run
`install.bat`. If a session may have been copied:

```bash
docker compose exec iam-backend node dist/cli/rotate-keys.js
```

`POSTGRES_PASSWORD` and `IAM_DB_PASSWORD` are only read when the database is created: changing them in `.env`
alone closes the door.
