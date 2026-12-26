# Security Policy

## Supported Versions

| Version | Supported |
| ------- | --------- |
| latest (`1.x`) | :white_check_mark: |
| older releases | :x: |

## Reporting a Vulnerability

If you discover a security or privacy vulnerability in LumaAudio:

1. **Do not** open a public GitHub Issue for sensitive vulnerabilities.
2. Use GitHub's **Private Vulnerability Reporting** (Security Advisories) in this repository, or contact the maintainer directly via GitHub.
3. Include a clear description of the issue, steps to reproduce, and potential impact.

## Release Integrity

- Official release APKs are built transparently by GitHub Actions and published with `SHA256SUMS.txt`.
- Production builds are signed with a dedicated release keystore stored in encrypted GitHub Secrets.
- No third-party AI API keys are embedded in distributed release binaries.
