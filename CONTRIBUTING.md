# Contributing

Contributions are welcome. Open an issue to report a problem or propose a change, and fill in the [pull request template](.github/pull_request_template.md) when you open a pull request.

## Contributor License Agreement

Before your first pull request to this repository can be merged, you need to sign the [Lanka Software Foundation Contributor License Agreement](https://cla-assistant.io/openndx/demo-farajaland). It grants Lanka Software Foundation a license to your contributions, and you keep the copyright. Read it before you sign. If your employer may own what you write, read section 4 of the agreement first.

If you haven't signed yet, the CLA Assistant bot comments on your pull request with a link to sign, and the `license/cla` check blocks the merge until every author of the pull request's commits has signed. Signatures are kept per repository, so each OpenNDX repository you contribute to asks you to sign.

The bot matches each commit to a GitHub account by its author email. If the bot can't match a commit, add that email to your account under **Settings → Emails** and use the recheck link in the bot comment, or amend the commits to use an email that is on your account and push them again.

## Diagrams

Diagrams are draw.io files in `docs/diagrams/`, each with the SVG the docs show beside it. Edit the `.drawio` file in draw.io or its VS Code extension, then run `scripts/diagrams.sh export`, which needs the [draw.io desktop app](https://github.com/jgraph/drawio-desktop/releases), and commit both files. CI's Diagram Check fails when an SVG is out of date. Draw in the style of [OpenNDX's diagrams](https://github.com/openndx/openndx/blob/main/CONTRIBUTING.md#diagrams).
