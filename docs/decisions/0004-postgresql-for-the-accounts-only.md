# 0004 - PostgreSQL for the accounts, and nothing else

- Status: accepted
- Date: 2027-01-01

## Context

The accounts, the shares and the log need a database. The list of the photos could be in it too.

## Decision

- PostgreSQL 17 contains the accounts, the sessions, the names of the vaults, the shares and the log.
- Nothing about the photos is there: no name, no album, no date. They only exist inside the encrypted vault.
- The API has its own account on the database, which only owns its own tables. No other container reaches it.

## Consequences

- A copy of the database says who can open what, and never what is inside.
- A vault can move to another computer alone: everything is in its file.
