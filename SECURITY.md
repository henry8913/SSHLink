# Security Policy

SSHLink handles SSH credentials, private keys and encrypted vault data, so
security reports are taken seriously.

## Supported versions

| Version | Supported |
| --- | --- |
| 1.0.x | yes |
| older | no |

Security fixes are released for the latest published version.

## Reporting a vulnerability

**Do not open a public issue for a security problem.**

Send a private report to **henry8913@hotmail.it** with:

- a short description of the issue
- the affected version, platform and device
- reproduction steps or a proof of concept
- the impact you believe it has
- any suggestion for a fix, if you have one

Please do not include real passwords, private keys or third-party data. If you
need to demonstrate the issue, use a test host you own.

You should receive an acknowledgement within 72 hours. I will keep you updated
on the fix and coordinate disclosure. Please allow a reasonable period before
publishing details.

There is no paid bug bounty. Credit is given in the release notes if you want it.

## Scope

In scope:

- SSH authentication, host-key verification and known-hosts handling
- the encrypted vault, key storage and keychain fallback
- private-key import/export and the key-generation flow
- SFTP, port forwarding and the terminal data path
- data leakage through logs, backups or screenshots
- Android/iOS/macOS build and signing configuration

Out of scope:

- attacks that require a compromised device or jailbreak
- denial of service against your own server
- social engineering
- third-party SSH servers or network operators
- vulnerabilities in dependencies that are already fixed upstream and not
  reachable from SSHLink

## Safe harbour

Good-faith research that follows this policy is welcome. Do not access, modify
or exfiltrate data that is not yours, do not disrupt services, and do not test
against hosts without permission.
