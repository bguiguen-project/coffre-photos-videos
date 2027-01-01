# coffre-photos-videos

Private photo and video gallery for a house: each person has an account, and opens encrypted vaults
(VeraCrypt) from a phone or a computer of the local network. Nothing goes on the Internet.

This repository installs the whole. The programs are in five others.

## Requirements

- Windows 10 or 11, 64 bits
- [Docker Desktop](https://www.docker.com/products/docker-desktop), started
- [VeraCrypt](https://veracrypt.io), and a vault in `C:\VeracryptVault`
- Git

## Getting started

1. Get this repository:

    ```bash
    git clone https://github.com/bguiguen-project/coffre-photos-videos.git
    ```

2. Download the `.msi` of the
   [Windows service](https://github.com/bguiguen-project/coffre-photos-videos-service-windows/releases), and
   leave it in **Downloads**.

3. Double-click **`install.bat`**.

There is nothing to fill in. At the end, the script gives the address of the portal and the first password. If
something is missing, it says what.

The first version (the POC) is already on this computer? Start with
[From the POC](docs/files/from-the-poc.md): the photos do not move.

## Updating

```bash
git pull
```

Then `install.bat` again. The accounts, the settings and the vaults are kept.

## Documentation

| Page | Content |
|---|---|
| [How it works](docs/files/index.md) | The programs, and the path of a photo |
| [Installation](docs/files/installation.md) | In detail, and when something does not work |
| [From the POC](docs/files/from-the-poc.md) | Replacing the first version, step by step |
| [Using it](docs/files/using-it.md) | People, vaults, shares, phones |
| [Backup](docs/files/backup.md) | What to copy, and how to give it back |
| [Security](docs/files/security.md) | What is protected, and what is not |
| [Changing it](docs/files/changing-it.md) | Which repository, the tests, publishing a version |

[Decisions](docs/decisions) say why it is so, and [the specifications](docs/specs/README.md) what was wanted at
the start.

## Content of the repository

```
coffre-photos-videos/
├── install.bat            Installs, and updates
├── docker-compose.yml     Starts what is in Docker
├── app/
│   ├── docker/            The services and their versions, the routes, the certificate
│   ├── install/           What install.bat does
│   └── tests/             The routes, the whole, the installation
└── docs/                  Website, decisions, specifications
```

## Contributing

1. Create a branch from `develop`: `feature/`, `fix/`, `refactor/` or `doc/`.
2. Bump `VERSION` in `.env.example` in the first commit.
3. Open a Pull Request to `develop`.

The complete rules are in the
[Git conventions](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/git-conventions.md).

## Bricks

This project is assembled from reusable bricks. The `.bricks` file lists them with their version. To update
one, see
[Starting a project](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/starting-a-project.md#update-a-brick).
