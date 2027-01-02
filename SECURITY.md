# Security Policy

## Supported Versions

Farajaland is a demo deployment of OpenNDX. Security fixes are made on `main`. A fix to a member service ships in that service's next image release, and `ndx/.env` then pins the fixed image.

| Version                                                      | Supported |
| ------------------------------------------------------------ | --------- |
| `main`, and the member images that `ndx/.env` pins on `main` | Yes       |
| Earlier commits and images                                   | No        |

## Reporting a Vulnerability

**Please do not report security vulnerabilities through public GitHub issues or pull requests.**

Report them privately, in either of these ways:

- **GitHub private vulnerability reporting:** use the [report form](https://github.com/openndx/demo-farajaland/security/advisories/new), also reachable through **Report a vulnerability** on the repository's Security tab.
- **Email:** write to [security@opensource.lk](mailto:security@opensource.lk).

### What to Include

- A description of the vulnerability and the component it affects
- Steps to reproduce it, and the commit or image you tested
- Its potential impact
- A suggested fix, if you have one

### Response Timeline

- **Initial Response**: Within 48 hours
- **Status Update**: Within 7 days
- **Resolution**: Depends on severity and complexity

We appreciate your responsible disclosure and will acknowledge your contribution once the vulnerability is confirmed and addressed.

## Scope

This policy covers what this repository publishes:

- the member services' code and the images built from it;
- `init.sh`, `members/run-member-services.sh` and the scripts in `scripts/`;
- the configuration in `ndx/` and `fudi/`;
- the workflows in `.github/workflows/`.

It doesn't cover:

- **The demo's local-only setup**, which works as intended and which [Architecture](docs/ARCHITECTURE.md#what-is-exposed) describes:
  - the secrets committed in `ndx/.env`, `fudi/.env` and the member services, which are demo values;
  - plain HTTP unless the gateway's HTTPS listener is turned on;
  - the member services and the passport app's server, which have no sign-in and publish their ports on every network interface;
  - the demo admin accounts of ThunderID and FUDI, and FUDI's port, which is open on every network interface.
- **OpenNDX itself**, that is, the Orchestration Engine, Policy Decision Point, Consent Engine and Consent Portal. Please report those to [openndx/openndx](https://github.com/openndx/openndx/security/policy).
- **The third-party projects the stack runs**, such as ThunderID, the WSO2 API Platform gateway, PostgreSQL and the Argus audit service. Please report those to the project concerned.

## Disclosure Policy

- We will notify you when we receive your report
- We will keep you informed of our progress
- We will credit you for the discovery (unless you prefer to remain anonymous)
- We will coordinate public disclosure after a fix is available
