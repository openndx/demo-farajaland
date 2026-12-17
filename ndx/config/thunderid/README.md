# ThunderID

ThunderID is the stack's identity provider: it issues every token that the gateway and OpenNDX check. Citizens sign in to it from the Consent Portal, and consumer apps get their client credentials tokens from its token endpoint, through the [API gateway](../gateway/README.md). This folder holds its configuration, the resources it creates when it starts, and the ones `init.sh` adds once the stack is up.

## How It Runs

Three Compose services in [`ndx/compose.yml`](../../compose.yml) run ThunderID's image, at the `THUNDERID_IMAGE_TAG` set in [`ndx/.env`](../../.env):

- `thunderid-db-init` copies the image's initial databases into the `thunderid-db` volume, once per volume, and exits.
- `thunderid-setup` runs ThunderID's setup, which loads the bootstrap files below, and exits.
- `thunderid` serves ThunderID on `127.0.0.1:8090`, on this machine only. Its console, at <http://localhost:8090/console>, signs in with `ADMIN_USERNAME` and `ADMIN_PASSWORD` from `ndx/.env`.

[`deployment.yaml`](deployment.yaml) is ThunderID's configuration. ThunderID serves plain HTTP (`server.http_only: true`), and its public URL, `http://localhost:8090`, is the issuer of its tokens.

- **No hosts-file entry.** The browser reaches that URL on this machine. The containers compare it as a string, and fetch the signing keys from `http://thunderid:8090/oauth2/jwks` over the Docker network. So no `/etc/hosts` entry is needed.
- **The port and URL are fixed.** `IDP_PORT` and `IDP_BASE_URL` in `ndx/.env` don't move ThunderID:
  - `deployment.yaml` sets its port and URL as literals, because `thunderid-setup` reads them before it substitutes settings;
  - other services use `localhost:8090` too.

## What the Bootstrap Creates

`thunderid-setup` imports the image's own `01-default-resources.yaml`: the default organization unit, the `Person` user type, the `Administrator` role and the Console app. It then imports these files:

| File                                                               | What it creates                                                                                                                                                                                                        |
| ------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`02-admin-cli.yaml`](bootstrap/02-admin-cli.yaml)                 | `ADMIN_CLI`, a client credentials client with ThunderID's `system` permission. `init.sh` uses it for management tokens. Its secret is `ADMIN_CLI_SECRET`.                                                              |
| [`04-consent-portal.yaml`](bootstrap/04-consent-portal.yaml)       | `CONSENT_PORTAL_APP`, the Consent Portal's public client: the authorization code grant with PKCE, redirecting to `CONSENT_PORTAL_URL`, for `Citizen` users only. Its access tokens carry the `email` and `nic` claims. |
| [`05-cors.yaml`](bootstrap/05-cors.yaml)                           | CORS for `CONSENT_PORTAL_URL`, so the Consent Portal can call ThunderID from the browser                                                                                                                               |
| [`06-oe-resource.yaml`](bootstrap/06-oe-resource.yaml)             | The Orchestration Engine's resource server, `OE_AUDIENCE`, with the `getdata` permission that a data consumer's token needs                                                                                            |
| [`07-citizen-user-type.yaml`](bootstrap/07-citizen-user-type.yaml) | The `Citizen` user type, with no self-registration: a required, unique `username` and `nic` (`FL-` and 10 digits), a required `email`, and an optional `given_name` and `family_name`                                  |

## What `init.sh` Imports

Registering a data consumer or a citizen happens once the exchange is running, not when ThunderID starts. So `init.sh` mints a management token with `ADMIN_CLI`, then imports these two files through ThunderID's `/import` API:

- [`data-consumers/passport-application.yaml`](data-consumers/passport-application.yaml) registers the passport app's client, `passport-app`. It uses the client credentials grant, with the secret `PASSPORT_CLIENT_SECRET` and the `getdata` permission on the Orchestration Engine's resource server.
- [`demo-citizens/mock-user.yaml`](demo-citizens/mock-user.yaml) registers the demo citizen: username `suresh`, NIC `FL-4829105736`, and the password `MOCK_USER_PASSWORD`.

To mint a management token yourself, run this in Bash from the repository root. `scripts/settings.sh` reads each setting as `init.sh` does: from your shell if it's set there, otherwise from `ndx/.env`.

```bash
. scripts/settings.sh
setting ADMIN_CLI_SECRET 1234
curl -sS -u "ADMIN_CLI:${ADMIN_CLI_SECRET}" \
  -d grant_type=client_credentials -d scope=system \
  --data-urlencode resource=https://localhost:8090/mcp \
  http://localhost:8090/oauth2/token | jq -r .access_token
```

`https://localhost:8090/mcp` identifies ThunderID's System resource server. It is an audience string, not an address, so the request itself goes over HTTP.

## Passwords ThunderID 1.1.1 Can't Sign In With

ThunderID 1.1.1 HTML-escapes the password typed at sign-in, so `&` becomes `&amp;`. But it stores a password set through its API or `/import` as given. So a user whose password was set that way can't sign in if the password contains `&`, `<`, `>`, `'` or `"`. That includes the demo citizen, whom `init.sh` imports with `MOCK_USER_PASSWORD`, so `init.sh` warns when that password contains one of them. Client secrets aren't affected.
