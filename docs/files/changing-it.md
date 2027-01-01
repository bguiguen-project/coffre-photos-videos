# Changing it

Each repository has its own README, which says how to start it and test it. This page is about the whole.

## Where to change what

| To change | Repository |
|---|---|
| A page of the portal, its texts | `iam-front` |
| Accounts, shares, the log | `iam-back` |
| A page of the gallery, its texts | `coffre-photos-videos-front` |
| Who may do what with a photo | `coffre-photos-videos-back` |
| What is done to the files, VeraCrypt, the formats | `coffre-photos-videos-service-windows` |
| Installation, addresses, certificate, this website | `coffre-photos-videos` |

The colors and the typeface are in `app/src/theme/`, the same folder in the two `front`: change both.

## Trying everything without Windows nor VeraCrypt

The Windows service can start with ordinary folders in place of the vaults, and a few pictures:
`npm run start:folders`. With it, everything runs on any system. Its README gives the details.

To try the last versions of the branches `develop` on a real computer, write `CHANNEL=beta` in `.env`, then run
`install.bat` again. The `.msi` of the beta is among the
[pre-releases](https://github.com/bguiguen-project/coffre-photos-videos-service-windows/releases).

## The tests

| Where | What is real |
|---|---|
| Each repository | Its own code. The others are replaced by a small copy that gives the same answers |
| `coffre-photos-videos-service-windows`, workflow `Real vault` | VeraCrypt, on Windows |
| Here, step « Check where each address goes » | Traefik, the certificate, the network |
| Here, step « Use the real images together » | Everything except the Windows service |

What no test does: a real phone, and a vault with thousands of photos.

### Images in the CI

The images are private: GitHub only gives them to the CI of this repository once someone has allowed it.
Without it, the last step above is skipped with a warning. For each of the four images:

1. On GitHub, open the repository, then its package on the right.
2. **Package settings**, **Manage Actions access**, **Add repository**: `coffre-photos-videos`, role **Read**.

## Publishing a version

1. In each repository that has changed: Pull Request from `develop` to `main`. The image or the `.msi` gets its
   final number.
2. Here: write the new numbers in `app/docker/compose.yml`, and the one of the service in
   `app/install/install.ps1` (`$ServiceVersion`). Then the same Pull Request.
3. On the computer: `git pull`, then `install.bat`.

The numbers are written one by one, rather than « the latest »: what was tried together stays together.

## Changing this website

1. Change a page in `docs/files/`, and list a new one at the end of `docs/zensical.toml`.
2. Look at the result on <http://localhost:8082>:

    ```bash
    docker compose -f docs/compose.yml up -d --build
    ```

A link to a page that does not exist stops the build, here and in the CI.
