# For AI agents

Read first the note "Guide pour l'IA" (in English "Guide for AI"), in the Obsidian vault of the
owner, folder `Skills/Bonnes pratiques/IA`. It says where to look for an answer, and where to
write what. If the vault is not reachable, say it once, then follow this page.

## This project

- What it does and how to start it: `README.md`. Why it is so: `docs/decisions/`.
- The application is in `app/`, and its commands start from there.
- The files of the bricks (`.bricks` lists them) are replaced at each update: change them in the
  repository of the brick, not here.
- No program here: this repository puts five others together. Which one to change is in
  `docs/files/changing-it.md`.
- The owner wants nothing to fill in: a new setting is found or created by `app/install/`.
- The `.ps1` files are for PowerShell 5.1, saved in UTF-8 **with BOM**, and their texts are in French.
- Never touch the computer where the real vaults are: write the steps in the documentation, and the owner does
  them.
- Before a Pull Request: `shellcheck app/docker/*.sh app/tests/*.sh`, `app/tests/install.tests.ps1` with
  PowerShell, then `docker compose config`. The CI tries the routes, and the real images when it may read them.

## Rules

- One branch per subject, from `develop`: `feature/`, `fix/`, `refactor/` or `doc/`. Bump
  `VERSION` in `.env.example` in the first commit.
- Small commits in English, with the same prefixes, in the name of the owner and without any AI
  signature. The complete rules:
  [Git conventions](https://github.com/my-personal-technology-stack/new-project-start/blob/main/docs/git-conventions.md).
- Answer the owner in French, simply. Say what was not tested.
- A test with a fake proves the code, not the service. Before saying that something works, try once
  the real service, file or device, and read the log of the application.
- A model or a large file comes from its authors, with its checksum: never committed, nor published
  again in this project.
- Never without an agreement: merging into `main`, deleting data, committing a secret, working
  around a check.
