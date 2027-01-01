# Coffre photos-vidéos

Your photos and videos stay on a computer of the house, in encrypted files. From a phone or a computer of
the same network, each person opens the vaults that are theirs, or shared with them.

- Several people, each with an account, and several vaults.
- A vault is a VeraCrypt file. Without its password, nobody reads it, not even the administrator.
- Albums, trash for thirty days, sending from a phone that continues after a cut.
- Who did what is written in a log.
- Nothing leaves the house: no cloud, no address on the Internet.

## Where to start

| I want to | Page |
|---|---|
| Install it on a computer | [Installation](installation.md) |
| Replace the first version (the POC) without losing anything | [From the POC](from-the-poc.md) |
| Add someone, a vault, a phone | [Using it](using-it.md) |
| Not lose the photos if the computer breaks | [Backup](backup.md) |
| Know what is protected, and what is not | [Security](security.md) |
| Change the code | [Changing it](changing-it.md) |

## How it works

```text
phone, computer
      │  https://192.168.1.20
      ▼
   Traefik ─────────────┬──────────────────┐
      │ /               │ /coffre          │ /api/...
      ▼                 ▼                  ▼
   iam-front        gallery          iam-back ◄──── coffre-photos-videos-back
   accounts,        photos,          accounts,  who may     opens, reads
   shares, log      albums           rights     do what?    and sorts
                                        │                       │
                                        ▼                       ▼
                                   PostgreSQL             Windows service
   └──────────────── in Docker ──────────────────────┘         │
                                                                ▼
                                                    VeraCrypt, and the .hc files
```

Six repositories, and this one starts them all:

| Repository | Role |
|---|---|
| [coffre-photos-videos](https://github.com/bguiguen-project/coffre-photos-videos) | Installation of the whole, and this documentation |
| [iam-back](https://github.com/bguiguen-project/iam-back) | Accounts, sessions, vaults, shares, audit log |
| [iam-front](https://github.com/bguiguen-project/iam-front) | The portal: signing in, sharing, administration |
| [coffre-photos-videos-back](https://github.com/bguiguen-project/coffre-photos-videos-back) | Checks each request about the photos |
| [coffre-photos-videos-front](https://github.com/bguiguen-project/coffre-photos-videos-front) | The gallery |
| [coffre-photos-videos-service-windows](https://github.com/bguiguen-project/coffre-photos-videos-service-windows) | Opens the vaults with VeraCrypt, and reads the files |
