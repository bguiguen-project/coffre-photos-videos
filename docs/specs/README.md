# The specifications

Written in October 2026, in French, before the code. They say what was wanted, and why. They are kept as they
were: what the program does today is in [the documentation](../files/index.md) and in the README of each
repository.

| File | Content |
|---|---|
| [decisions.md](decisions.md) | What the owner decided before starting |
| [SPEC_IAM.md](SPEC_IAM.md) | Accounts, sessions, shares, audit log |
| [SPEC_COFFRE.md](SPEC_COFFRE.md) | Vaults, gallery, Windows service |

## What is different in the code

| Specification | Today | Why |
|---|---|---|
| Two repositories, `iam` and `coffre` | Six: see [0001](../decisions/0001-six-repositories.md) | Each part is tested and updated alone |
| Traefik in `iam` | Here | It belongs to neither of them |
| Two routes, `mount` and `unlock` | One, `unlock` | The state could change between the question and the answer |
| The audit log contains the name of the file (`target`) | Numbers only | The log is not encrypted: a name of album already says a lot |
| `GET /files` lists an album | `GET /library?folder=` | The same list, with the same filters |
| Node.js 22 | Node.js 24 | The version maintained for the longest |
| A service installed by a script, with Node.js | An installer `.msi`, which contains everything | Nothing to install nor to update beside it |
| The photos are sorted by the day they were added | By the date they had on the device | An old photo goes to its month |
