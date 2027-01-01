# Using it

The pages are in French. The names of the buttons are written here as they are.

## Two passwords

| Password | What it opens | If it is lost |
|---|---|---|
| The one of **your account** | The portal: who you are, which vaults you may open | An administrator gives a new one |
| The one of **a vault** | The photos: it is the key of the encryption | Nobody can find it again. The photos are lost |

Write the password of each vault somewhere safe, on paper or in a password manager.

## Adding someone

**Utilisateurs**, then **Ajouter une personne**. The portal shows a temporary password, only once: give it
to the person, who replaces it at the first sign-in.

Disabling an account closes its sessions at once. Its vaults stay.

## Adding a vault

Creating the file is done on the computer itself, because its password must not go through anyone else:

1. In VeraCrypt: **Create Volume**, **Create an encrypted file container**, **Standard VeraCrypt volume**.
2. Save it in `C:\VeracryptVault`, or in one of its subfolders, with a name that ends with `.hc`.
3. Choose its size: it cannot grow afterwards, so think of the next years.
4. The person types their password. Twenty characters or more.
5. File system: **NTFS**. The others refuse the files of more than 4 GB.

Then in the portal, **Coffres**, **Enregistrer un coffre**: a name, the file, chosen in the list of the ones
found on the computer, and the owner.

### Sorting the files of the vaults

`C:\VeracryptVault` can have subfolders, four levels at most. To move or rename the file of a vault that is
already in the portal:

1. **Fermer** the vault in the gallery.
2. Move the file on the computer.
3. In **Coffres**, the menu of the vault, **Changer de fichier**: choose it at its new place. The shares stay.

### Putting a vault away

In **Coffres**, the menu of the vault. If it is open, it is closed first. The file and the photos always stay
on the computer.

- **Archiver**: nobody can open it any more, and it stays in the list. **Rétablir** brings it back with its
  shares.
- **Supprimer de la liste**: the portal forgets it, with its shares. It can be registered again.

### Using another folder

On the computer, open Notepad **as an administrator**, then the file
`C:\ProgramData\coffre-photos-videos\service.env`. Change `VOLUMES_DIR`, then in PowerShell as an
administrator:

```powershell
Restart-Service coffre-photos-videos
```

There is one folder, not a free path for each vault: the service that opens them has every right on the
computer, and must not be able to open any other file.

## Sharing a vault

Its owner does it, in **Mes coffres**, **Partager**:

- **Peut regarder**: sees and downloads.
- **Peut modifier**: also adds, sorts, and puts in the trash.

Only the owner deletes for good. The other person also needs the password of the vault: give it to them
yourself, and not by a message that stays.

Removing a share stops it in less than a minute. To be sure for the future, change the password of the vault
with VeraCrypt: **Volumes**, **Change Volume Password**.

## From a phone

Open the address of the portal, on the Wi-Fi of the house. In the menu of the browser, **Add to Home screen**
makes it look like an application.

**Ajouter** sends photos and videos. Keep the page open: a phone stops what is behind. After a cut, the
sending continues from where it was.

- Keeping a finger on a photo starts a selection.
- In a photo, slide to the side for the next one, down to close.
- The photos of an iPhone (HEIC) have no small picture outside Safari. Open one, and the gallery offers to
  convert it, to look at it. The file does not change.

## Closing

**Fermer** closes the vault for everyone, and asks for its password again. A vault that nobody uses closes by
itself after thirty minutes.

Before turning the computer off, an administrator can use **Éteindre l'ordinateur**, on the page of the
vaults: it closes them all first. Windows also closes them when it turns off, but in a hurry.

## Password forgotten

- **Someone's account**: **Utilisateurs**, then **Nouveau mot de passe provisoire** in the menu of the person.
- **The only administrator**: on the computer, from the folder of the project:

    ```bash
    docker compose exec iam-backend node dist/cli/reset-password.js admin
    ```

- **A vault**: there is no way.

## The log

**Journal** says who did what, for a year. It gives the action, the vault and the number of files, never the
name of a photo: this log is not encrypted, and an administrator can read it without having access to the
vault.
