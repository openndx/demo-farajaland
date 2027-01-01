# AGENTS.md

This file provides guidance to AI coding agents working with code in this repository.

## Commands

The stack runs in Docker, so it has no build step. These commands start it, check it, and test the member services.

```bash
./init.sh                                          # start FUDI, the exchange and the member services; Ctrl+C stops them all
CLEAN_START=false ./init.sh                        # the same, but keep the volumes when it stops
./members/run-member-services.sh help              # start, build, stop or check the member services on their own
docker compose -f ndx/compose.yml config --quiet   # check a Compose file, as CI does; fudi/compose.yml too
scripts/check-citizen-sign-in.sh                   # sign a demo citizen in to the portal and the passport app, as CI does; both ThunderIDs must run
make setup                                         # install the git hook, which adds license headers and lints the staged Markdown
make license                                       # add the SPDX header to files that lack it; license-check fails on them, as CI does (need Docker)
make docs-check                                    # markdownlint, lychee, Vale and the diagram check (lychee and Vale need Docker)
make mdlint-fix                                    # fix the Markdown lint findings and align the tables
make diagrams                                      # export each .drawio diagram whose .svg is out of date (needs the draw.io desktop app)
make help                                          # every make target
```

- **Settings.** Docker Compose and the scripts read the settings from `ndx/.env`, and FUDI's from `fudi/.env`. A variable set in the shell overrides both files for one run.
- **`CLEAN_START`.** It is the exception: it is read from the shell only. Only `CLEAN_START=true`, the default, makes `init.sh` remove the volumes when it stops, whatever stopped it.
- **Tests.** Each member's tests run in its folder, as `.github/workflows/ci.yml` runs them:
  - **Identity Registry Adapter:** `bal test`. CI runs it in the `ballerina/ballerina` image.
  - **Civil Registry API** and **Vehicle Registry API:** `pip install -r requirements-dev.txt && pytest`.
  - **Online passport app:** `npm ci && npm test`, in its `server/`.
- **What else CI checks:**
  - the Markdown, with markdownlint, lychee and Vale (Docs CI, advisory for Vale), when a pull request changes a doc or deletes a file;
  - the shell scripts, with ShellCheck;
  - which variables the gateway's route files read, and that the gateway loads those files;
  - that a demo citizen can sign in to the Consent Portal and the passport app through FUDI;
  - that each diagram's `.svg` is up to date;
  - that every image builds.

## Architecture

A consumer app sends a GraphQL query to the API gateway, which passes it to the OpenNDX **Orchestration Engine**. The OE asks the **Policy Decision Point** for a decision on each field, and the **Consent Engine** for the citizen's consent when a field needs it, then queries the member organizations' services and merges their answers. When consent is missing, the app opens the **Consent Portal**, where the citizen signs in and decides. The exchange's **ThunderID** signs the citizen in through **FUDI**, a second ThunderID that holds the citizens' accounts.

- **`ndx/`** is the exchange, run by Docker Compose (`ndx/compose.yml`). It holds:
  - the WSO2 API Platform gateway (`gateway-controller` and the `api-gateway` runtime), whose routes are in `ndx/config/gateway/apis/`;
  - OpenNDX's OE, PDP, CE and Consent Portal, from pinned images;
  - ThunderID, the exchange's identity provider;
  - the Argus audit service;
  - PostgreSQL;
  - the one-shot `migrate` service (`ndx/migrations/`), which creates the databases and loads the demo field policies and access grants.

  Related files:
  - **`ndx/.env`** holds the settings, including the committed demo secrets.
  - **`ndx/schema.graphql`** maps each consumer field to a provider field with `@sourceInfo`.
  - **`ndx/config/openndx/oe.yaml`** lists the providers and how the OE authenticates to each.

- **`fudi/`** is FUDI, the citizens' identity provider, with its own Compose project (`fudi/compose.yml`) and settings (`fudi/.env`). It is outside the exchange: keep citizens' accounts out of `ndx/`, and the exchange's clients and users out of `fudi/`. `ndx/config/thunderid/bootstrap/08-fudi-login.yaml` and `fudi/bootstrap/ndx-client.yaml` are the two halves of the connection between them.

- **`members/`** holds the member organizations' services. `members/run-member-services.sh` runs them with `docker run`, outside Compose:
  - the Identity Registry API, a REST API in Ballerina, and the Identity Registry Adapter, a GraphQL data integrator in front of it;
  - the Civil Registry API, GraphQL in Python;
  - the online passport app, the data consumer: React, with an Express server.

  The Vehicle Registry API (GraphQL in Python) is not connected to the exchange, and the script doesn't start it.

- **Images.** The member services run from images in `ghcr.io/openndx`. `.github/workflows/release-images.yml` publishes them when an `<image>/vX.Y.Z` tag is pushed. `ndx/.env` pins the tags, and a `*_BUILD_LOCAL` setting builds an image from this checkout instead.
- **Sample data.** The data is about Farajaland, a fictional country. Each person is identified by a NIC: `FL-` and 10 digits.

## Conventions

- **Titles.** Commit and PR titles are conventional commits, with `!` for breaking changes, e.g. `feat: add the Vehicle Registry API`. A scope, when used, names the area the change affects; a repo-wide change leaves it out. PR bodies use `.github/pull_request_template.md` with every section kept.
- **Branches.** Branches are `<type>/<issue#>-<slug>`. Maintainers push branches to this repository; others work on forks. PRs target `main`, which accepts squash merges only.
- **License headers.** Every source file starts with the SPDX header from `.github/license-header.tmpl`, in the file type's comment syntax. `make license` adds it to new files; CI fails on a file without it. `scripts/license-headers.sh` lists the exclusions.
- **Releasing a member image.** Push a tag named `<image>/vX.Y.Z`, one tag per push, then update the image in `ndx/.env` and the default in `members/run-member-services.sh` (see [Releasing a member image](members/README.md#releasing-a-member-image)).
- **Docs, specs and comments** follow these rules, which `CONTRIBUTING.md` also lists under Writing Documentation; change both together:
  - Describe the code exactly as it is now: what it does and why. Check each statement against the code; where the code is wrong, file an issue rather than documenting the intended behaviour as if it shipped.
  - Leave out history (what it used to do, what was removed or renamed, which PR changed it) and time words such as "currently", "new" and "no longer". Commit messages and PRs keep the history.
  - Cover errors, defaults, limits and empty input, not only the usual case.
  - State each fact once, where it is defined, and link to it:
    - versions in `ndx/compose.yml`, `ndx/.env`, `fudi/.env`, `Ballerina.toml`, `requirements.txt` and `package.json`;
    - settings in `ndx/.env`, and FUDI's in `fudi/.env`;
    - a member's API in its README and spec.
  - Write short sentences in plain words. Keep names, codes and values exact, and use one term per concept.
  - Mark planned features as planned, copy examples from a real run, and start each section with its point.
  - In comments, say why, not what; leave out a comment that only repeats the code.
  - Draw diagrams in Mermaid:
    - flowcharts top-down, with short labels and one scenario;
    - sequence diagrams with `autonumber`;
    - long lines broken with `<br/>`;
    - boxes coloured by where they sit, with the `accent`, `exchange`, `management` and `gateway` classes in CONTRIBUTING.md's Diagrams section;
    - dotted arrows for identity and audit traffic;
    - labels and line styles that say everything the colours do;
    - an `accDescr:` line.

    Use draw.io only where Mermaid can't lay a diagram out legibly, such as the deployment diagram. Keep the `.drawio` source in `docs/diagrams/`, show the `.svg` that `make diagrams` writes next to it, and commit both; CI fails on an out-of-date `.svg`. Show only what exists today.
- **Code, configuration and tests** follow these rules, which `CONTRIBUTING.md` also lists under Code Rules; change both together:
  - Fix the root cause, not the symptom: no special case, retry or sleep that hides a problem, and no ignored error. If the cause can't be fixed in the same PR, file an issue and link it.
  - No hacks: no commented-out or dead code, copied logic, magic values or global mutable state. A disabled check or skipped test carries a comment saying why.
  - Keep concerns separate: request handling, the rules and the data each stay in their own place, and vendor-specific code stays behind an interface.
  - Read anything that differs between deployments, such as a URL, port, timeout or credential, from configuration (`ndx/.env` for the stack, `fudi/.env` for FUDI), with its default documented; never hardcode it.
  - Stay country-agnostic: no real country's names, ID formats, currencies, laws or other terms. Examples and sample data use Farajaland, a fictional country. The copyright holder's name in a license header is fine.
  - Fail closed: an authentication, authorization or consent failure or error denies the request.
  - Validate input at the edge, before anything is written, and take the caller's identity from the verified token.
  - Keep personal data, tokens, secrets and provider data out of logs and errors. Ask for and store only the fields needed.
  - Handle every error: return or raise it with context, and map it to the right status. No crash in a request path, and no dropped errors.
  - Add or update tests for every behaviour change; a bug fix adds a test that fails without it. Tests don't sleep, depend on ordering they don't control, or read the clock directly.
  - Outbound calls have a timeout.
  - Grant the least privilege, and add a dependency only when it's needed, with an Apache-2.0-compatible license.
- **The provider contract.** A change to a provider's fields or arguments also updates, in the same PR:
  - its `@sourceInfo` mappings in `ndx/schema.graphql`;
  - its `argMappings` in `ndx/config/openndx/oe.yaml`;
  - its field policies and grants in `ndx/migrations/pdp/seed/demo.sql`;
  - the member's README and spec.
