# BFF project rules

## Critical privacy requirement

Protect the maintainer's personal information in every edition, tool, test, example, website asset and release. This rule applies to every contributor and agent.

- Resolve paths relative to the project, autodetect the local WoW installation, or use local environment variables or ignored configuration. Never hardcode a machine-specific path, even in a fallback, test, comment or launcher.
- Keep real usernames, personal emails, account IDs, character and realm details, private hostnames, credentials, SavedVariables, chat logs and audit data local. Use synthetic fixtures and examples. Redact logs, screenshots and metadata before sharing.
- Before committing or publishing, review the staged changes, Git author and committer, generated files and release archives for private information. Run the privacy check below as an additional safeguard. Use the project's GitHub noreply identity for public commits. Fix leaks before publishing and report them without repeating the values.

```sh
python3 -c 'from releases.build import check_private_paths; check_private_paths()'
```

See [the release workflow](releases/README.md) for publication and verification.

After a history cleanup, use a fresh clone for other checkouts. Never merge or push pre-cleanup branches, tags or backups.
