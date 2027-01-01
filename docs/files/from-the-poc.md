# From the POC

The first version (`POC_Coffre_Photos_Videos`) had one password for everyone. This one has accounts. **The
vault itself does not change**: same file, same password, same albums, same trash. This page replaces one by
the other, on the computer where the photos are.

Allow an hour, of which most is the copy. You can come back to the old version at each step until the
last one.

## 1. Copy the vault

The only step that protects you from everything else.

1. In the old gallery, close the vault.
2. Copy the `.hc` file of `C:\VeracryptVault` on another disk, a USB disk for example.
3. Open the copy with VeraCrypt, look at a few photos, then close it.

!!! danger "Do not go further without a copy that you have opened"

## 2. Stop the old version

In PowerShell **as an administrator**, from the folder of the POC:

```powershell
docker compose down
cd host-service
node scripts/uninstall-service.js
```

Check that the service is no longer there. This must answer nothing:

```powershell
Get-Service vaulthostservice.exe -ErrorAction SilentlyContinue
```

Keep the folder of the POC for now.

## 3. Install the new one

Follow [Installation](installation.md). The defaults are the ones of the POC: folder `C:\VeracryptVault`,
letter `V`. If you had changed them in the `.env` of the POC (`VOLUMES_DIR`, `DEFAULT_DRIVE_LETTER`), write
them in `C:\ProgramData\coffre-photos-videos\service.env` (`VOLUMES_DIR`, `DRIVE_LETTERS`), then:

```powershell
Restart-Service coffre-photos-videos
```

## 4. Declare the vault

1. Sign in to the portal as `admin`, and choose your password.
2. **Coffres**, then **Enregistrer un coffre**. Name: the one you want. File: the name of the `.hc`, with its
   extension. Owner: you.
3. **Mes coffres**, then **Ouvrir**. Give the password of the vault, the same as before.

The albums and the photos are there. The small pictures appear progressively.

## 5. Check, then clean

- [ ] The number of photos of a few albums is right.
- [ ] A photo and a video open.
- [ ] A photo added from a phone appears.
- [ ] After closing the vault, the password is asked again.

Then delete the folder of the POC. Its `.env` contains its old password.

## Coming back to the POC

As long as you have its folder: uninstall « Coffre photos-videos » in the settings of Windows, run
`docker compose down` in the new project, then `start.bat` in the POC. What you added in the meantime is in
the vault, and appears there too.

## What is different

| Before | Now |
|---|---|
| `https://<address>:5173` and `:3001`, two certificates to accept | `https://<address>`, only one |
| One account | One account for each person, and the password of the vault as before |
| One vault | Several, open at the same time |
| The photos were sorted by the day they were added | By the date of the photo. Those already in the vault keep the date they had |
| « Éteindre le PC », for everyone | For the administrators, on the page of the vaults |
