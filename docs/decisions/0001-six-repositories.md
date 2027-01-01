# 0001 - Six repositories

- Status: accepted
- Date: 2027-01-01

## Context

The first version was one repository with everything in it. The accounts can serve other applications one day,
the Windows service is not built like the rest, and the pages change more often than what is behind them.

## Decision

- One repository for each program: two API, two websites, one Windows service.
- This one contains no program: it puts the others together, at versions that were tried together.
- The contracts between them are written in `docs/api.md` of the one that answers, and a test there fails when
  a route is missing.

## Consequences

- On a real computer, only this repository is cloned. The images come from GitHub.
- A change that goes through several of them needs a Pull Request in each, from the bottom to the top: the
  service, its API, then the page.
- The theme exists twice. The day a third application needs it, it becomes a brick.
