# Contributing to Farajaland

Thank you for your interest in contributing to Farajaland, the demo deployment of OpenNDX. We welcome contributions from everyone, whether you are fixing a bug, improving the documentation, or proposing a new feature.

This guide explains how to run the stack and the tests, the rules that code and docs follow, and how to submit your changes for review.

## Code of Conduct

This project follows the [Contributor Covenant Code of Conduct](CODE_OF_CONDUCT.md). By participating, you are expected to uphold it. Please report unacceptable behavior to [contact@opensource.lk](mailto:contact@opensource.lk).

## Contributor License Agreement

Before your first pull request to this repository can be merged, you need to sign the [Lanka Software Foundation Contributor License Agreement](https://cla-assistant.io/openndx/demo-farajaland). It grants Lanka Software Foundation a license to your contributions, and you keep the copyright. Read it before you sign. If your employer may own what you write, read section 4 of the agreement first.

If you haven't signed yet, the CLA Assistant bot comments on your pull request with a link to sign, and the `license/cla` check blocks the merge until every author of the pull request's commits has signed. Signatures are kept per repository, so each OpenNDX repository you contribute to asks you to sign.

The bot matches each commit to a GitHub account by its author email. If the bot can't match a commit, add that email to your account under **Settings → Emails** and use the recheck link in the bot comment, or amend the commits to use an email that is on your account and push them again.

## Before You Start

- Search the [existing issues](https://github.com/openndx/demo-farajaland/issues?q=is%3Aissue) and [pull requests](https://github.com/openndx/demo-farajaland/pulls) to make sure that nobody is already working on the same change.
- For a significant change, open an issue first, so that the approach can be agreed on before you invest time in it.
- If you are new to the project, issues labeled [`good first issue`](https://github.com/openndx/demo-farajaland/labels/good%20first%20issue) are a good place to begin.
- The [README](README.md) introduces the member organizations. A member service's README sits beside its code, as [the README of the Vehicle Registry API](members/vehicle-registry/data-sources/vehicle-registry-api/README.md) does.

## Prerequisites

| Tool                                                                 | Version                                                                                                            | Used for                                                            |
| -------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------- |
| [Docker](https://docs.docker.com/get-docker/) with Compose v2        | Any recent version                                                                                                 | The stack, the member services, and building their images           |
| Bash, curl and jq                                                    | Any recent version                                                                                                 | `init.sh` and `members/run-member-services.sh`                      |
| [Python](https://www.python.org/downloads/)                          | 3.11, the version in the Civil and Vehicle Registry APIs' Dockerfiles                                              | The Civil Registry API and the Vehicle Registry API, outside Docker |
| [Ballerina](https://ballerina.io/downloads/)                         | The distribution set in each `Ballerina.toml`                                                                      | The Identity Registry API and its adapter, outside Docker           |
| [Node.js](https://nodejs.org/en) and npm                             | 20.19 or later, or 22.12 or later, as [Vite](https://vite.dev/guide/#scaffolding-your-first-vite-project) requires | The online passport app, outside Docker                             |
| GNU Make                                                             | Any recent version                                                                                                 | The `make` commands below                                           |
| [draw.io desktop](https://github.com/jgraph/drawio-desktop/releases) | Any recent version                                                                                                 | `make diagrams`, which exports the diagrams                         |

Running the stack needs only Docker, Bash, curl and jq; the images contain everything else. The docs checks also need Node.js, for markdownlint and Prettier through `npx`, and Docker, for lychee and Vale.

## Setting Up

Run `make setup` once. It sets `core.hooksPath` to `.githooks`, so the pre-commit hook adds the [license header](#license-headers) to the files you stage that lack it, and runs markdownlint on the Markdown files you stage, with the rules in `.markdownlint-cli2.jsonc`. Skip it for one commit with `SKIP_MDLINT=1`, or skip every hook with `git commit --no-verify`. `make help` lists every `make` command.

## Running the Stack

[Setting up Farajaland](docs/SETUP.md) explains how to start the stack with `./init.sh`, what it starts, and how to stop it.

To try a change to a member service, set its `*_BUILD_LOCAL` setting to `true` in `ndx/.env`. `./init.sh` then builds that service's image from your checkout instead of pulling the published one (see [the member services' settings](members/README.md#settings)).

## Running Tests and Checks

Each member's tests run in its folder, as [CI](.github/workflows/ci.yml) runs them:

| Member service            | Folder                                                             | Command                                                    |
| ------------------------- | ------------------------------------------------------------------ | ---------------------------------------------------------- |
| Identity Registry Adapter | `members/identity-registry/data-sources/identity-registry-adapter` | `bal test`. CI runs it in the `ballerina/ballerina` image. |
| Vehicle Registry API      | `members/vehicle-registry/data-sources/vehicle-registry-api`       | `pip install -r requirements-dev.txt`, then `pytest`       |
| Civil Registry API        | `members/civil-registry/data-sources/civil-registry-api`           | `pip install -r requirements-dev.txt`, then `pytest`       |
| Online passport app       | `members/immigration/applications/online-passport-app/server`      | `npm ci`, then `npm test`                                  |

Before you push, also run the checks that match your change:

- `docker compose -f ndx/compose.yml config --quiet` when you change `ndx/compose.yml` or `ndx/.env`, and the same for `fudi/`.
- `scripts/check-citizen-sign-in.sh` when you change FUDI's or ThunderID's configuration ([how to run it](fudi/README.md#check-the-sign-in)).
- `make docs-check` when you change a Markdown file or a diagram. It runs markdownlint, the lychee link check, Vale and the diagram check, as CI does. `make mdlint-fix` fixes most markdownlint findings, and aligns the tables with Prettier.

## Making Changes

- Keep each pull request focused on a single issue. If a change is large, consider splitting it into a series of smaller pull requests.
- Write code, configuration and tests as [Code Rules](#code-rules) describes.
- Update the documentation that your change affects, as [Writing Documentation](#writing-documentation) describes.
- A change to a provider's fields or arguments also updates, in the same pull request:
  - its `@sourceInfo` mappings in `ndx/schema.graphql`;
  - its `argMappings` in `ndx/config/openndx/oe.yaml`;
  - its field policies and access grants in `ndx/migrations/pdp/seed/demo.sql`;
  - the member service's README and API specification, such as `main_openapi.yaml` for the Identity Registry API.

### Writing Documentation

These rules cover the Markdown docs, the API specifications and code comments.

- **Describe the code as it is now:** exactly what it does, and why. Leave out its history, such as what it used to do, what was removed or renamed, or which pull request changed it, and time words such as "currently", "now", "new" and "no longer". Commit messages and pull requests record the history.
- **Check each statement against the code.** If the code is wrong, file an issue rather than documenting the intended behavior as if it had shipped.
- **Cover errors, defaults, limits and empty input**, not only the usual case.
- **State each fact once**, where it is defined, and link to it from elsewhere. A copy goes out of date when the source changes; a one-line summary with a link is fine.
  - Versions are defined in `ndx/compose.yml`, `ndx/.env`, `fudi/.env`, `Ballerina.toml`, `requirements.txt` and `package.json`.
  - Settings are defined in `ndx/.env`, and FUDI's in `fudi/.env`, whose comments describe them.
  - A member service's API is defined in its README and specification.
- **Write simply:** short sentences, plain words, and exact names, codes and values.
- **Use one term for each concept**, such as data integrator, access grant or consent, and define it where it first appears.
- **Mark planned features as planned**, or leave them out.
- **Copy examples from a real run**, so that commands, requests and queries work as written.
- **Start each section with its point**, for the reader the document is for: someone who runs the demo, builds a service like these, or contributes to this repository.
- **In code comments, say why, not what.** Leave out a comment that only repeats the code.

#### Diagrams

Draw a diagram in Mermaid, in a ` ```mermaid ` block. GitHub renders it, and it stays text that's easy to review and change.

- Draw a flowchart top-down (`flowchart TD`), with short labels and one scenario. GitHub scales a wide diagram down to fit the page, which makes its text small.
- Number the messages of a sequence diagram with `autonumber`, and put a step inside one component in a `Note over` it.
- Break a long label, message or note over lines with `<br/>`. GitHub doesn't wrap them, and one long line widens the whole diagram.
- Colour a box by where it sits, not by which component it is. Add the `classDef` lines for the classes the diagram uses:

  ```text
  classDef accent fill:#0f172a,color:#ffffff,stroke:#64748b,stroke-width:2px
  classDef exchange stroke:#2563eb,stroke-width:2px
  classDef management stroke:#0d9488,stroke-width:2px
  classDef gateway stroke:#d97706,stroke-width:2px
  ```

  The classes:
  - `accent` is for the diagram's subject.
  - `exchange` is for the rest of OpenNDX's data-exchange path: the Orchestration Engine, the PDP, the Consent Engine and the Consent Portal.
  - `management` is for OpenNDX's Portal Backend and `ondx`, which this stack doesn't run.
  - `gateway` is for the API gateway in front of OpenNDX.

  Any other box, such as a citizen, a consumer app, a data provider, PostgreSQL, ThunderID or FUDI, gets no class. Only the borders take the colour, besides the subject's fill, so the boxes read in light and dark mode.

- Draw a request as a solid arrow (`-->`), and identity or audit traffic, such as tokens, keys and audit records, as a dotted one (`-.->`). The labels and line styles must say everything the colours do, so a reader who can't see colour misses nothing.
- Describe the diagram in an `accDescr:` line, right after the line that names the diagram type, for screen readers.

Draw a diagram in draw.io only when Mermaid can't lay it out legibly, such as the [deployment diagram](docs/diagrams/deployment.drawio):

- **Files.** Keep its source, a `.drawio` file, in `docs/diagrams/`, and show the `.svg` that `make diagrams` writes next to it.
  - Edit the `.drawio` file in draw.io or its VS Code extension, then run `make diagrams` and commit both files.
  - The export needs the draw.io desktop app; if `drawio` isn't on your `PATH`, set `DRAWIO` to its command.
  - The Diagram Check in CI fails when an `.svg` is out of date.
- **Style.**
  - Give it a white background, so it looks the same in dark mode, and plain-text labels (Formatted Text off), so the SVG holds real text.
  - Use the colours above, a dashed line for identity or audit traffic, and a legend for both.
  - Draw a boundary as a tinted area without an outline, so a dashed line always means identity or audit traffic.
  - Give each connection a route of its own, so no two lines run on top of each other.
- **Alt text.** Write alt text that says what the diagram shows. Keep its facts in the prose too, since search doesn't read images.

A diagram shows only what exists today.

### Code Rules

These rules cover code, configuration and tests. Reviewers, including CodeRabbit, check pull requests against them.

- **Fix the root cause.** Change what causes a problem, not its symptom: no special case for one input, no retry or sleep that hides a race, and no ignored error. If the cause can't be fixed in the same pull request, file an issue and link it.
- **No hacks.** No commented-out or dead code, copied logic, magic values or global mutable state. A disabled check or a skipped test needs a comment that says why.
- **Keep concerns separate.** Request handling, the rules and the data each stay in their own place. Code for a specific vendor stays behind an interface.
- **Configure, don't hardcode.** Read anything that can differ between deployments, such as a URL, port, timeout, credential or identifier, from configuration, with its default documented. For the stack, that is `ndx/.env`, and for FUDI, `fudi/.env`.
- **Stay country-agnostic.** Code, configuration, tests and docs use no real country's names, ID formats, currencies, laws or other terms. Examples and sample data use Farajaland, a fictional country, whose NICs are `FL-` and 10 digits. The copyright holder's name in a license header is fine.
- **Fail closed.** When authentication, authorization or a consent check fails or errors, deny the request.
- **Validate input at the edge.** Reject a malformed or incomplete request before anything is written. Take the caller's identity from the verified token, not from the request.
- **Protect personal data.** Keep personal data, tokens, secrets and provider data out of logs and error messages. Ask for and store only the fields a feature needs.
- **Handle every error.** Return or raise it with context, and map it to the right HTTP status. Don't crash in a request path or drop an error.
- **Test the change.** Add or update tests for any behavior that you add or change, and give a bug fix a test that fails without the fix. Tests don't sleep, depend on ordering they don't control, or read the clock directly.
- **Bound calls to other services.** Give every outbound call a timeout.
- **Grant the least privilege.** A new scope, role, port or workflow permission grants only what the change needs. A port that only this machine needs binds to `127.0.0.1`.
- **Add a dependency only when it's needed**, with a license compatible with Apache-2.0.

### License Headers

Every source file starts with an SPDX license header, taken from `.github/license-header.tmpl`:

```text
SPDX-License-Identifier: Apache-2.0
Copyright (c) <year> Lanka Software Foundation
```

The header is written in the comment syntax of the file's type, for example `#` in shell scripts, Python, YAML and Dockerfiles, `//` in Ballerina, `--` in SQL and `/** */` in TypeScript. `scripts/license-headers.sh` decides which files need a header:

- **Covered:** every file that Git tracks and whose type has a comment syntax. addlicense, which the script runs in Docker, knows each type's syntax except Ballerina's, which the script handles itself.
- **Left out:** JSON and Markdown files, which have no header; Ballerina's generated `Dependencies.toml`; the passport app's shadcn/ui components, which keep shadcn/ui's MIT license; `node_modules`; and `dist`.

To add and check the headers:

- `make license` adds the header to every file that lacks it, and `make license-check` lists those files and fails, as CI does. Both need Docker.
- The pre-commit hook adds the header to the staged files that lack it, and stages the result. If you staged only part of such a file, the hook stages the rest of it too.
- The License Headers workflow runs the same check on every pull request, whatever the pull request changes.

## Branches and Commits

Name your branch `<type>/<issue#>-<slug>`, using one of the commit types below and the number of the issue that the branch addresses. For example: `fix/85-stop-logging-the-api-key` or `docs/84-rewrite-the-walkthrough`.

Commit titles and pull request titles follow the [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) specification:

```text
<type>(<scope>)!: <description>
```

- **Type** is the kind of change. This repository uses `feat`, `fix`, `refactor`, `docs`, `test`, `build`, `chore`, `ci` and `style`. `build` is for the build system and external dependencies, such as a new version of an image the stack runs.
- **Scope**, when used, is the area that the change affects, such as `gateway`, `thunderid` or `passport-app`. Separate multiple scopes with commas. Changes that affect the whole repository omit the scope.
- **`!`** marks a breaking change: one after which people who run the demo must act, such as a renamed setting in `ndx/.env` or a new database schema. Omit it otherwise. For a breaking change, add a `BREAKING CHANGE:` footer to the commit body that explains what they must do.
- **Description** is written in lowercase and in the imperative mood, without a final period. For example: `feat: add the Vehicle Registry API`.

The `main` branch accepts only squash merges, so each pull request lands on `main` as a single commit, to which GitHub appends the pull request number, as in `(#83)`. No CI check enforces this format, so please follow it carefully.

## Submitting a Pull Request

Open your pull request against `main` of `openndx/demo-farajaland`. Maintainers push their branches to this repository. Everyone else works on a fork:

1. Fork the repository on GitHub, and clone your fork, so that `origin` is your fork.
2. Add this repository as `upstream`.
3. Base each branch on `upstream/main`, and push it to `origin`.

```bash
git remote add upstream https://github.com/openndx/demo-farajaland.git
git fetch upstream
git switch -c fix/85-stop-logging-the-api-key upstream/main
# make and commit your changes
git push -u origin fix/85-stop-logging-the-api-key
```

In a clone of this repository, where `origin` is this repository, a maintainer uses `origin` in place of `upstream`.

If `main` moves on and your branch needs the new changes, or conflicts with them, rebase your branch with `git fetch upstream && git rebase upstream/main`, and push it with `git push --force-with-lease`. Don't squash or amend commits you have already pushed: push further changes as new commits, so that reviewers can see what changed since they last looked. The squash merge combines them anyway.

When you open the pull request:

- Give it a title in the [commit format](#branches-and-commits).
- Fill in the [pull request template](.github/pull_request_template.md), which GitHub adds to the description when you open the pull request in the browser. Keep every section. Where a section does not apply, say so, for example: "Not applicable; no UI changes."
- Under Related Issues, use `Closes #<n>` or `Fixes #<n>` to close the issue when the pull request is merged, or `Related to #<n>` to link it without closing it.
- Under Deployment Notes, say what someone who runs the demo must do because of the change, or say that there is nothing. Examples:
  - remove the volumes with `docker compose down -v` in `ndx/` or `fudi/`;
  - change a setting in `ndx/.env`;
  - pull a new member image.

### Checks

[CI](.github/workflows/ci.yml) runs these jobs on every pull request and on every push to `main`:

- **Scripts, Compose and mock data:**
  - every shell script parses, and passes ShellCheck at warning level;
  - `ndx/compose.yml` and `fudi/compose.yml` are valid;
  - each `mock_data.json` is valid JSON.
- **Diagram Check:** each diagram's `.svg` is up to date.
- **API gateway configuration and routes:**
  - each route file reads only the variables its list allows;
  - the gateway starts from `ndx/compose.yml` and loads every route.
- **Citizen sign-in through FUDI:** FUDI and ThunderID start from their Compose files. A demo citizen signs in to the Consent Portal, through both, and to the passport app.
- **Identity Registry Adapter tests**, **Civil Registry tests**, **Vehicle Registry tests** and **Passport app tests:** the commands in [Running Tests and Checks](#running-tests-and-checks).
- **Build:** each member image and the `migrate` image builds from its Dockerfile, without being pushed.

The [Docs CI](.github/workflows/docs-ci.yml) workflow runs `make mdlint`, `make linkcheck` and `make prose` when a pull request changes a Markdown file or a docs check setting, or deletes or renames any file. The prose check lists Vale's findings without failing; add a word it doesn't know to [`.github/styles/config/vocabularies/Farajaland/accept.txt`](.github/styles/config/vocabularies/Farajaland/accept.txt).

The [License Headers](.github/workflows/license-headers.yml) workflow runs `make license-check` on every pull request and every push to `main`.

CodeRabbit, an automated reviewer, comments on pull requests, with its settings in [`.coderabbit.yaml`](.coderabbit.yaml). CLA Assistant, rather than a workflow, reports the `license/cla` check.

### Review and Merge

The `main` branch requires:

- a passing `license/cla` check, so every commit author must have signed the [Contributor License Agreement](#contributor-license-agreement);
- at least one approving review;
- approval of the latest push by someone other than the person who pushed it, so a push made after an approval needs a new approval;
- the resolution of every review conversation.

After you push changes that address review comments, re-request review, since a push made after an approval needs a new approval.

Once these requirements are met, the pull request is squash-merged into `main` as a single commit.

## Reporting Issues

Before you open an issue, search the [existing issues](https://github.com/openndx/demo-farajaland/issues?q=is%3Aissue) to see whether it has already been reported. To open a new issue, use one of the [issue forms](https://github.com/openndx/demo-farajaland/issues/new/choose): Report a Bug, Improvement Request or New Feature Request. Blank issues are disabled.

## Reporting Security Vulnerabilities

Please do not report security vulnerabilities through public issues or pull requests. Follow the process in [SECURITY.md](SECURITY.md) instead.

## Getting Help

Ask a question, about this demo or about OpenNDX, in [OpenNDX's GitHub Discussions](https://github.com/openndx/openndx/discussions). To report a problem with this demo or propose a change to it, open an [issue](https://github.com/openndx/demo-farajaland/issues/new/choose).
