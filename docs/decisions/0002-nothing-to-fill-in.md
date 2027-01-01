# 0002 - Nothing to fill in

- Status: accepted
- Date: 2027-01-01

## Context

The first version asked to write a `.env` by hand: secrets to invent, a password to encrypt with a command,
an address to copy twice. Two programs needed the same secret, in two files.

## Decision

`install.bat` finds or creates every value:

- the address is the one of the network card that leads to the Internet;
- the secrets are random, and never change afterwards;
- the secret of the Windows service is created by the service, then copied from its file;
- the certificate is created by a container at the start, which uses a program that is already there.

It can be run at any time: it only does what is missing. It is also the way to update, and to follow a new
address.

## Consequences

- One file, `.env`, for everything that is in Docker. The settings of the Windows service are beside it, in
  `C:\ProgramData`: it must be able to start without Docker.
- The script needs an administrator: the secret of the service is hidden from the others.
- The script is for the PowerShell that every Windows has (5.1). It is saved with a mark at the start
  (UTF-8 with BOM): without it, this version reads the accents wrongly.
