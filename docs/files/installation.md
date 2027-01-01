# Installation

On one computer, which stays on when someone wants to see the photos. The other devices only need a
browser.

!!! warning "The first version of the vault is on this computer?"

    Start with [From the POC](from-the-poc.md): both cannot run together.

## Before starting

- Windows 10 or 11, 64 bits
- [Docker Desktop](https://www.docker.com/products/docker-desktop), started
- [VeraCrypt](https://veracrypt.io)
- [Git](https://git-scm.com/downloads/win)
- At least one vault in `C:\VeracryptVault`: see [Creating a vault](using-it.md#adding-a-vault)

In the settings of Docker Desktop, tick **Start Docker Desktop when you sign in**.

## Installing

1. Get the project:

    ```bash
    git clone https://github.com/bguiguen-project/coffre-photos-videos.git
    ```

2. Download the `.msi` of the
   [Windows service](https://github.com/bguiguen-project/coffre-photos-videos-service-windows/releases),
   and leave it in **Downloads**.

3. In the folder `coffre-photos-videos`, double-click **`install.bat`**. Windows asks for an
   administrator: accept.

The script says what it does, in four steps. Without the `.msi`, it opens the page and continues once the
file is downloaded. If something else is missing, it says what, and stops. Solve it, then double-click
again: it only does what remains.

At the end, it shows the address of the portal and the first password:

```text
  Le portail est ouvert : https://192.168.1.20

  Première connexion : identifiant « admin », mot de passe « 7kQ… »
```

There is nothing to fill in. The settings are in `.env`, and the script has found or created all of them.

## The first visit

The browser says that the connection is not private. It is normal: the certificate was created on your
computer, and no company has signed it. Choose **Advanced**, then **Continue**. Once per device.

The portal asks for a new password, of 15 characters at least. A sentence is perfect. Then:
[Using it](using-it.md).

??? tip "Removing the warning on a computer"

    From the folder of the project, in PowerShell as an administrator:

    ```powershell
    docker compose cp traefik:/certificate/portal.crt portal.crt
    Import-Certificate portal.crt -CertStoreLocation Cert:\LocalMachine\Root
    ```

    On another computer, copy `portal.crt` and do the same. Firefox has its own list of certificates.

## Private images

The images are in the same place as the code. While the repositories are private, GitHub must know who asks
for them. Once per computer:

1. Create a [token](https://github.com/settings/tokens/new?scopes=read:packages&description=coffre-photos-videos)
   with the only right `read:packages`.
2. In a terminal, then paste the token when it asks for a password:

    ```bash
    docker login ghcr.io --username <your GitHub name>
    ```

## Updating

```bash
git pull
```

Then double-click `install.bat`. When the Windows service also has a new version, the script says it, and
opens the page to download it. The accounts, the settings and the vaults are kept.

## When something does not work

| What happens | What to do |
|---|---|
| The address has changed: nothing answers any more | Double-click `install.bat`: it finds the new one. To keep the same, reserve the address of this computer in the settings of the router |
| The computer answers, not the other devices | In Windows, the network must be **Private**. Then allow Docker Desktop in the firewall |
| « Le programme qui ouvre les coffres ne répond pas » | `Restart-Service coffre-photos-videos`, in PowerShell as an administrator. Then the last lines of `C:\ProgramData\coffre-photos-videos\logs` |
| « l'installation est à refaire » | The secret of the Windows service has changed. Double-click `install.bat` |
| A page does not open | `docker compose ps` says which service is stopped, `docker compose logs <service>` says why |
| Nobody can sign in any more | [Password of the administrator lost](using-it.md#password-forgotten) |

## Removing it

```bash
docker compose down
```

Then uninstall « Coffre photos-videos » in the settings of Windows. The vaults, the accounts and the
settings stay. `docker compose down --volumes` also deletes the accounts and the log, for good.
