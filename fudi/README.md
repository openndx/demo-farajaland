# FUDI

FUDI, the Farajaland Unique Digital Identity, is the citizens' identity provider: it holds their accounts, and they sign in to it. It stands in for a country's digital identity provider, so it isn't part of the exchange. It is a second [ThunderID](https://github.com/thunder-id/thunderid), with a Compose project, settings, network and volumes of its own.

It has two clients:

- **The exchange's ThunderID**, which signs citizens in to the Consent Portal through FUDI ([how citizens sign in](../ndx/config/thunderid/README.md#how-citizens-sign-in)).
- **The [passport app](../members/immigration/applications/online-passport-app/README.md)**, which signs them in from the browser.

## How It Runs

Two Compose services in [`compose.yml`](compose.yml) run ThunderID's image, at the `THUNDERID_IMAGE_TAG` set in [`.env`](.env):

- `fudi-setup` runs ThunderID's setup, which loads the bootstrap files below, and exits.
- `fudi` serves FUDI on port 8091. Its console, at <http://localhost:8091/console>, signs in with `ADMIN_USERNAME` and `ADMIN_PASSWORD` from `.env`.

`init.sh` starts FUDI before the exchange. To start it on its own, from the repository root:

```bash
docker compose -f fudi/compose.yml up -d --wait fudi
```

[`deployment.yaml`](deployment.yaml) is FUDI's configuration. It sets where FUDI serves, over plain HTTP, and leaves the rest to ThunderID's defaults.

**The port is open on every interface, with the console on it.** The exchange's ThunderID and the passport app's server run in containers outside FUDI's network, and call FUDI at `host.docker.internal:8091`. On Linux, that address doesn't reach a port that is open on `127.0.0.1` only.

## Settings

[`.env`](.env) holds FUDI's settings. Its comments describe each one, and say which must match a value in `ndx/`: if one doesn't, citizens can't sign in.

FUDI keeps its clients in memory for up to an hour. To apply a change to a running FUDI at once, add `--force-recreate` to the start command above.

The port and URL have no setting. [`deployment.yaml`](deployment.yaml) sets them, and says why.

## What the Bootstrap Creates

`fudi-setup` imports the image's own `01-default-resources.yaml`, as [the exchange's ThunderID](../ndx/config/thunderid/README.md#what-the-bootstrap-creates) does. It then imports these files:

| File                                                             | What it creates                                                                                                                                                                                                                                                                                                           |
| ---------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`citizen-user-type.yaml`](bootstrap/citizen-user-type.yaml)     | The `Citizen` user type, with no self-registration: a required, unique `username` and `nic` (`FL-` and 10 digits), a required `email`, and an optional `given_name` and `family_name`                                                                                                                                     |
| [`demo-citizens.yaml`](bootstrap/demo-citizens.yaml)             | The [demo citizens](#the-demo-citizens)                                                                                                                                                                                                                                                                                   |
| [`ndx-client.yaml`](bootstrap/ndx-client.yaml)                   | `NDX`, the exchange's client: the authorization code grant with the secret `NDX_CLIENT_SECRET`, redirecting to `NDX_CALLBACK_URL`, for `Citizen` users only. Its ID tokens carry the `nic`, `email` and `given_name` claims.                                                                                              |
| [`passport-app-client.yaml`](bootstrap/passport-app-client.yaml) | `PASSPORT_APP`, the passport app's client, which has no secret: the authorization code grant with PKCE and refresh tokens, redirecting to `/apply` at `PASSPORT_APP_URL`, for `Citizen` users only. Its ID tokens carry the `nic`, `email`, `given_name` and `family_name` claims, and its access tokens the `nic` claim. |
| [`cors.yaml`](bootstrap/cors.yaml)                               | Lets pages at `PASSPORT_APP_URL` call FUDI from the browser                                                                                                                                                                                                                                                               |
| [`sign-in-flow.yaml`](bootstrap/sign-in-flow.yaml)               | The [sign-in page](#the-sign-in-page), and the steps behind it                                                                                                                                                                                                                                                            |
| [`theme.yaml`](bootstrap/theme.yaml)                             | The page's look, in light and dark                                                                                                                                                                                                                                                                                        |

## The Demo Citizens

Everyone in the [Identity Registry's mock data](../members/identity-registry/data-sources/identity-registry-api/mock_data.json) has an account, with the same NIC. Their usernames are `suresh`, `gomesh`, `naresh`, `ramesh`, `dinesh` and `mahesh`, and they share the password `MOCK_USER_PASSWORD`.

## The Sign-In Page

Citizens sign in with their username and password. The page shows FUDI's name and [logo](logo.svg), and names the service that the citizen is signing in to. FUDI refuses to sign a citizen up or to reset a password, and [`ndx-client.yaml`](bootstrap/ndx-client.yaml) says why.

## Check the Sign-In

[`scripts/check-citizen-sign-in.sh`](../scripts/check-citizen-sign-in.sh) signs a demo citizen in to the Consent Portal, through both ThunderIDs, and to the passport app. It checks the token that each gets. CI runs it on every pull request. It needs curl, jq and both ThunderIDs, which `init.sh` starts. To start only those two, start FUDI [on its own](#how-it-runs), then the exchange's:

```bash
docker compose -f ndx/compose.yml up -d --wait thunderid
```

Without arguments, the script signs `suresh` in. For another citizen, give their username and NIC:

```bash
scripts/check-citizen-sign-in.sh gomesh FL-6081734925
```

```text
The NDX's ThunderID sends the citizen to FUDI
gomesh signs in at FUDI
The NDX's ThunderID accepts FUDI's sign-in
The portal gets a token with the citizen's NIC
OK: {"iss":"http://localhost:8090","aud":"CONSENT_PORTAL_APP","nic":"FL-6081734925"}
gomesh signs in at FUDI for the passport app
The passport app gets a token with the citizen's NIC
OK: {"iss":"http://localhost:8091","aud":"PASSPORT_APP","nic":"FL-6081734925"}
```

If a step fails, the script prints `FAILED:` with the step and ThunderID's answer, and exits with 1.

## Passwords ThunderID 1.1.2 Can't Sign In With

ThunderID 1.1.2 HTML-escapes the password typed at sign-in, so `&` becomes `&amp;`. But it stores a password set through its API or an import as given. So a user whose password was set that way can't sign in if the password contains `&`, `<`, `>`, `'` or `"`. That includes the demo citizens, whom `fudi-setup` imports with `MOCK_USER_PASSWORD`, so `init.sh` warns when that password contains one of them. Client secrets aren't affected.
