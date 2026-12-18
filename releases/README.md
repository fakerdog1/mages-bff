# Releasing BFF

Use this workflow for both Codex and Claude. Run in the main repository on the maintainer's machine so the local upload receipts are shared. The release command uses the existing GitHub CLI login, SSH configuration and local store credentials. Never commit tokens, saved variables or chat samples.

## Prepare

1. Fetch tags with `git fetch origin --tags` and run `python3 release.py plan`. The first run uses the last known source revisions in products.json. Each later run compares the product's inputs with its own latest GitHub release tag. The preview includes tracked edits and new files.
2. Review release notes in notes.json. The fallback uses relevant commit subjects. The first release takes its version from its TOC. Later releases increment the last patch or prerelease number unless the TOC requests a higher version. Update the in-game release notes and French translation in BFF/UI/News.lua when applicable.
3. Commit reviewed source changes on main. Run `python3 release.py prepare`. Use `--only mage` or another product name for a partial release. Dirty previews cannot be published.
4. Review the ID printed by prepare. The folder under .release contains the target projects, changelogs, exact download files, SHA-256 checksums, core revision and English and French website pages. Run `python3 release.py check ID` for a read-only destination check. This checks local credential availability without uploading a test file.

## Publish and verify

For a release requested by the maintainer, run `python3 release.py publish ID` with the reviewed ID. It pushes main to origin, posts to the configured stores, transfers and verifies the website ZIPs before changing the links, and creates a GitHub release with a tag for each product.

Keep `.release/receipts` and the review folder. Check the public ZIP hashes and GitHub assets after publication. Store acceptance and public availability are separate steps. If a release stops, resume with the same ID from this checkout. Previously acknowledged uploads are skipped. A pending receipt means the store may already have the file. Check its dashboard, then run `python3 release.py resolve ID mage curseforge sent` if it accepted the upload, or use `retry` if you verified it did not. Substitute the corresponding product and store as needed.

## Adding an edition or store

The folders in products.json define the inputs to each edition. An edition can use a standalone builder. The builder receives the destination ZIP as its argument. Check the matching tests when adding an edition. The full suite includes the core, Mage, Enchanting and Professions. Each standalone product gets its own project IDs and tags.

Use `X-Curse-Project-ID` and `X-Wago-ID` on the product TOC. A missing ID leaves that store out of the release. For a project created after publication, add `"stores": {"curseforge": "1234567"}` with the real ID to that product in products.json and commit it. Use `python3 release.py backfill ID enchanter curseforge` to send the published ZIP unchanged. The next build embeds the ID. The same applies to Wago using `wago`.

## Environment

Use Python 3.10 or later on Linux, Lua 5.1, Git, gh, rsync and SSH. Local credentials come from `CURSEFORGE_TOKEN` and `WAGO_TOKEN` or the existing ignored .secrets files. Set the deployment SSH alias and absolute directory with `BFF_WEBSITE_HOST` and `BFF_WEBSITE_ROOT` or the ignored `.secrets/website-host.txt` and `.secrets/website-root.txt` files. Run `python3 tests/test_release.py` for offline tests. Set `BFF_AUDIT_BOOK` to the path to your own trusted BFF_Enchanting.lua saved variables to run the matcher audit with an actual book. The audit and benchmarks default to synthetic books. The Enchanting4Ever benchmark can also read a trusted settings file specified by `BFF_BENCH_E4E`.

## Public chat regression tests

The Mage and Enchanter release checks run `lua5.1 tests/public.lua` with example requests and seller adverts. Set `BFF_PUBLIC_CASES` to an absolute path outside the repository to replay a locally reviewed sample as well. Each line contains the expected service ID, a tab, and the message. Use `-` for no match, `?` for unscored examples, or sorted IDs joined by `+` for several services. The test compares recognized services before shop settings or availability checks. Failures report row numbers without printing the messages.

## Website updates

For website-only changes, fetch the release tags and run `python3 release.py prepare-site`. It regenerates both languages with the latest published download links. Check and publish the resulting ID in the usual way. The deploy verifies that every linked ZIP exists and skips store uploads and GitHub release creation. The main branch still gets the reviewed website commit.
