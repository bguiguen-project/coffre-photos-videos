# 0003 - One address for everything

- Status: accepted
- Date: 2027-01-01

## Context

In the first version, the page and its API had two ports: two certificates to accept on each phone, and rules to
allow one to call the other.

## Decision

Traefik is the only one that the network reaches, on `https://<address>`:

| Path | Who answers |
|---|---|
| `/` | The portal |
| `/coffre/` | The gallery |
| `/api/iam/`, `/api/coffre/` | The two API |
| `/internal/` | Nobody: this API is for the other services, inside Docker |

The containers share a network whose addresses are fixed: the two API only believe Traefik about the address of
a visitor.

The certificate is signed by nobody. A certificate that the browsers know needs a name on the Internet, and the
portal is not there.

## Consequences

- One warning to accept per device, or a certificate to install.
- The session is in a cookie of this address: one sign-in for both.
- `172.30.42.0/24` must not be used by the network of the house. Nobody does.
