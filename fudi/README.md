# FUDI

FUDI, the Farajaland Unique Digital Identity, is the citizens' identity provider: it holds their accounts, and they sign in to it. It stands in for a country's digital identity provider, so it isn't part of the exchange. It is a second [ThunderID](https://github.com/thunder-id/thunderid), with a Compose project, settings, network and volumes of its own. The exchange's ThunderID signs citizens in to the Consent Portal through it ([how citizens sign in](../ndx/config/thunderid/README.md#how-citizens-sign-in)).

## How It Runs

Three Compose services in [`compose.yml`](compose.yml) run ThunderID's image, at the `THUNDERID_IMAGE_TAG` set in [`.env`](.env):

- `fudi-db-init` copies the image's initial databases into the `fudi-db` volume, once per volume, and exits.
- `fudi-setup` runs ThunderID's setup, which loads the bootstrap files below, and exits.
- `fudi` serves FUDI on port 8091. Its console, at <http://localhost:8091/console>, signs in with `ADMIN_USERNAME` and `ADMIN_PASSWORD` from `.env`.

`init.sh` starts FUDI before the exchange. To start it on its own, from the repository root:

```bash
docker compose -f fudi/compose.yml up -d --wait fudi
```

[`deployment.yaml`](deployment.yaml) is FUDI's configuration. FUDI serves plain HTTP, and has no mail server.

**The port is open on every interface, with the console on it.** The exchange's ThunderID runs in a container outside FUDI's network, and calls FUDI at `host.docker.internal:8091`. On Linux, that address doesn't reach a port that is open on `127.0.0.1` only.

## Settings

[`.env`](.env) holds FUDI's settings, and its comments describe each one. Two of them must match the exchange's side, or citizens can't sign in:

- `NDX_CLIENT_SECRET` must match `FUDI_CLIENT_SECRET` in [`ndx/.env`](../ndx/.env).
- `NDX_CALLBACK_URL` must match `redirectUri` in [`08-fudi-login.yaml`](../ndx/config/thunderid/bootstrap/08-fudi-login.yaml).

The port and URL have no setting. `deployment.yaml` sets them as literals, because `fudi-setup` reads them before it substitutes settings. `FUDI_URL` and `FUDI_INTERNAL_URL` in `ndx/.env` must match them.

## What the Bootstrap Creates

`fudi-setup` imports the image's own `01-default-resources.yaml`, as [the exchange's ThunderID](../ndx/config/thunderid/README.md#what-the-bootstrap-creates) does. It then imports these files:

| File                                                         | What it creates                                                                                                                                                                                                                             |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`citizen-user-type.yaml`](bootstrap/citizen-user-type.yaml) | The `Citizen` user type, with no self-registration: a required, unique `username` and `nic` (`FL-` and 10 digits), a required `email`, and an optional `given_name` and `family_name`                                                       |
| [`demo-citizens.yaml`](bootstrap/demo-citizens.yaml)         | The [demo citizens](#the-demo-citizens)                                                                                                                                                                                                     |
| [`ndx-client.yaml`](bootstrap/ndx-client.yaml)               | `NDX`, the exchange's client: the authorization code grant with the secret `NDX_CLIENT_SECRET`, redirecting to `NDX_CALLBACK_URL`, for `Citizen` users only. Its ID tokens carry the `nic`, `email`, `given_name` and `family_name` claims. |
| [`sign-in-flow.yaml`](bootstrap/sign-in-flow.yaml)           | The [sign-in page](#the-sign-in-page), and the steps behind it                                                                                                                                                                              |
| [`theme.yaml`](bootstrap/theme.yaml)                         | The page's look, in light and dark                                                                                                                                                                                                          |

## The Demo Citizens

Everyone in the [Identity Registry's mock data](../members/identity-registry/data-sources/identity-registry-api/mock_data.json) has an account, with the same NIC. Their usernames are `suresh`, `gomesh`, `naresh`, `ramesh`, `dinesh` and `mahesh`, and they share the password `MOCK_USER_PASSWORD`.

## The Sign-In Page

Citizens sign in with their username and password. The page shows FUDI's name and [logo](logo.svg), and names the service that the citizen is signing in to. It has no links to sign up or to reset a password, and FUDI refuses both: a real citizen gets an account through enrollment, and there is no mail server to send a reset link.

## Check the Sign-In

[`scripts/check-citizen-sign-in.sh`](../scripts/check-citizen-sign-in.sh) signs a demo citizen in through both ThunderIDs, and checks the token that the Consent Portal gets. CI runs it on every pull request. It needs curl, jq and both ThunderIDs, which `init.sh` starts. To start only those two:

```bash
docker compose -f fudi/compose.yml up -d --wait fudi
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
OK: {"iss":"http://localhost:8090","nic":"FL-6081734925"}
```

If a step fails, the script prints `FAILED:` with the step and ThunderID's answer, and exits with 1.

## Passwords ThunderID 1.1.2 Can't Sign In With

ThunderID 1.1.2 HTML-escapes the password typed at sign-in, so `&` becomes `&amp;`. But it stores a password set through its API or an import as given. So a user whose password was set that way can't sign in if the password contains `&`, `<`, `>`, `'` or `"`. That includes the demo citizens, whom `fudi-setup` imports with `MOCK_USER_PASSWORD`, so `init.sh` warns when that password contains one of them. Client secrets aren't affected.
