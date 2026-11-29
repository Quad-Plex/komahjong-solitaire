# Distribution and Store Listings

This is maintainer documentation for how Mahjong Solitaire reaches users. It covers the
community stores, the repository metadata they read, the automated release, the
`koreader/contrib` submodule, and the curated lists. Installation and gameplay instructions
belong in the user-facing [`README.md`](../README.md) and
[`mahjong.koplugin/README.md`](../mahjong.koplugin/README.md).

## Channels

The stores are decentralized: most of them crawl GitHub and require no application form. The
official KOReader user guide links to the `koplugin` search, the `koreader-plugin` topic, and
two curated lists. GitHub's general repository search is capped at 1,000 results, and the
`koplugin` query currently exceeds that cap; the `koreader-plugin`/`koplugin` topic pages are
the reliable discovery paths, not the capped general search.

| Channel | How it finds the plugin | Submission |
|---|---|---|
| [AppStore](https://github.com/omer-faruq/appstore.koplugin) | GitHub search for `topic:koreader-plugin` and repository names ending `.koplugin`. Live search, cached on the device. | None. Keep the topic and release metadata current. |
| [Storefront](https://github.com/ultimatejimmy/storefront.koplugin) | The same topic/name search, plus a generated `catalog.json` snapshot and its refresh flow. | None. Refresh the store if a new release has not appeared yet. |
| [KoStore](https://github.com/ThePixelPro366/KoStore) | Desktop installer that reads the same topic/name results. | None. |
| [Plugin Manager](https://github.com/t2ym5u/pluginmanager.koplugin) | Its **Discover** mode reads the topic/name results. Its curated monorepo is a separate, optional listing. | None for Discover. A manifest PR is only needed for the curated monorepo. |
| [koreader/contrib](https://github.com/koreader/contrib) | A PR adds `mahjong.koplugin` as a git submodule. | PR plus the `koreader-contrib` branch described below. |
| [awesome-koreader (jannick-holm)](https://github.com/jannick-holm/awesome-koreader) | Curated README entry under Games & Entertainment. Linked by the official user guide. | README PR. |
| [awesome-koreader (ruiribeiro04)](https://github.com/ruiribeiro04/awesome-koreader) | Curated README entry under Games & Entertainment. Also linked by the official user guide. | README PR. |
| Official KOReader user guide | Links to `https://github.com/search?q=koplugin&type=repositories`, `https://github.com/topics/koreader-plugin`, and the two awesome lists above. The general `q=koplugin` search is capped at 1,000 results, so use the topic pages as the reliable path. | No direct submission; match the topics and lists. |

Storefront also ships a generated catalog snapshot. A repository can be missing from that
snapshot until the snapshot is rebuilt even though Storefront's live topic search finds it. The
store's refresh action is the first troubleshooting step.

## Required repository metadata

Keep all of the following true; the stores read them directly.

- **Public repository, not archived, not a zero-star fork.** A fork with stars can appear, but a
  normal repository is the intended shape.
- **A directory ending in `.koplugin`** containing `_meta.lua`. The directory name determines the
  installed folder; this project uses `mahjong.koplugin/`.
- **`_meta.lua` fields:** `name`, `fullname`, `description`, and `version`.
  - `version` is a two-part `major.minor` string, for example `"1.35"`.
  - It must match the release tag without the leading `v`. The store compares the installed
    `_meta.version` with the release version; without it, AppStore/Storefront fall back to file
    timestamps.
  - Do not use three-part versions. The test suite and the release stamp both expect
    `major.minor`.
- **GitHub topics:**
  - `koreader-plugin` — required by AppStore, Storefront, KoStore, and Plugin Manager.
  - `koplugin` — puts the repo on the `topic:koplugin` page, a useful secondary directory; the
    official guide's general `q=koplugin` search is capped at 1,000 results and may not surface
    this repo, so do not treat that search as a guaranteed path.
  - `koreader-plugins` — extra discovery; currently set.
  - `mahjong`, `mahjong-solitaire`, `game`, `shanghai`, `e-ink`, `koreader`, and
    `koreader-kindle` help name/description search and are currently set.
- **A stable GitHub release** with an asset named `mahjong.koplugin-vX.Y.zip`. The zip must
  contain `mahjong.koplugin/` at its root, including `_meta.lua`, `icons/`, `translations/`,
  `README.md`, and `LICENSE`. Storefront's Versions tab looks for a `.zip` asset whose name
  contains `koplugin`; the current name satisfies that.
- **A README** with install instructions, a feature summary, screenshots, compatibility notes,
  and a license. The stores show the repository README; contributors and reviewers read it too.
- **A license.** This project is GPL-3.0-or-later. `LICENSE` exists at the repository root for
  GitHub detection and inside `mahjong.koplugin/` so the release zip and contrib submodule ship
  the license text.
- **No device-specific binaries, shell commands, or network services.** The plugin uses
  KOReader's Lua UI APIs only.

The GitHub repository description should mention "Mahjong Solitaire", "Shanghai", "KOReader",
and the layout count so name/description searches can find it.

## Automated release

[`.github/workflows/release.yml`](../.github/workflows/release.yml) owns the release. Do not
create tags or zip files by hand.

1. Push to `main`.
2. The `test` job runs `./tests/run.sh`.
3. The `release` job checks out `main` and verifies that `HEAD` is the triggering commit. If
   `main` advanced during the test job, the release fails; the newer queued run (if there is one)
   publishes its own tested commit. If no run is queued, push another commit. This prevents
   packaging a newer `main` than the run tested; the stamp commit itself is not re-tested, but its
   only delta is the version line covered by the test assertion.
4. The next version is computed from the tags: the latest `vX.Y` becomes `vX.(Y+1)`. A
   major-only tag such as `v2` starts a new series at `v2.0`.
5. `_meta.version` is stamped to the computed version. If the value changed, the job commits
   `chore: set plugin version to X.Y` and pushes it to `main`. Pushes made with `GITHUB_TOKEN`
   do not trigger another workflow run.
6. The zip is built, then checked: the packaged `_meta.lua` must carry the release version and
   `mahjong.koplugin/LICENSE` must be present.
7. The release is created at the stamped commit (or the triggering commit when no stamp is
   needed). The asset is `mahjong.koplugin-vX.Y.zip`.

Consequences:

- **Every push to `main` starts a release run, including documentation-only pushes.** The latest
  queued run normally publishes; a canceled or failed run publishes nothing. Batch unrelated
  changes or accept the minor-version bump.
- **Do not set `_meta.version` higher than the next computed release.** Setting it to the next
  computed version is fine (the v1.35 pass did); the stamp step rejects only a local version that
  is newer than the computed release.
- **The workflow needs permission to push `main`.** If branch protection or a ruleset is added,
  give the Actions token a bypass so the stamp commit can land; otherwise `main` and the contrib
  pin stay on the old version.
- **A failed release after the stamp push is recoverable by pushing a new commit, not by
  re-running the failed workflow.** Re-running keeps `github.sha` on the original commit while
  `main` points at the stamp commit, so the HEAD check fails again. Push another commit; if no
  tag exists for that version, the next run finds `_meta.version` already current and publishes
  from the tested commit.
- **If the tag exists but the release does not** (for example, `gh release create` failed after
  creating the tag), create the release for the existing tag or delete the tag before pushing a
  new commit; otherwise the next run computes the following version and skips the failed one.
- **If the release/tag exists but the asset is wrong,** replace the release asset (and, if
  necessary, the tag), then refresh the contrib pin if it already points at that release.
- **If the stamp fails because `_meta.version` is higher than the computed release,** lower it to
  the computed value and push again.
- **If you rewrite published `mahjong.koplugin/` history,** re-split `koreader-contrib` and bump
  the contrib submodule afterwards; the old pin may become unreachable.

## Post-release verification

```bash
# The release, tag target, and asset
gh release view vX.Y --json tagName,targetCommitish,assets

# The packaged metadata and license
gh release download vX.Y -p '*.zip' -O /tmp/mahjong-vX.Y.zip
unzip -p /tmp/mahjong-vX.Y.zip mahjong.koplugin/_meta.lua
unzip -l /tmp/mahjong-vX.Y.zip | grep LICENSE

# The repository topics the stores and guide use
gh api repos/Quad-Plex/komahjong-solitaire/topics --jq '.names'
```

The topic list should contain `koreader-plugin` and `koplugin`. Confirm the repository appears on
the `topic:koreader-plugin` and `topic:koplugin` pages; the general `q=koplugin` search is capped
at 1,000 results and is not a reliable visibility test. Also confirm
`gh repo view --json licenseInfo` reports GPL-3.0.

## Store notes

- **AppStore** offers the latest stable release asset and compares the release version with the
  installed `_meta.version`. Installs from before the version field existed fall back to a
  timestamp comparison, so the first update still surfaces. If a new release does not appear,
  use the store's refresh action.
- **Storefront** has the same release/version behavior, plus a generated catalog snapshot. The
  live topic search and the Versions tab usually see a new release before the snapshot is
  rebuilt; refresh if the browser list looks stale.
- **KoStore** and **Plugin Manager Discover** read the same GitHub results. No repository change
  is needed.
- **Plugin Manager's curated monorepo** is a separate, optional listing. It requires a
  `manifest.json` entry and a published zip; this repository does not maintain that index.
- **koreader/contrib** is the official KOReader organization's collection. It is not an
  automatic store; users clone or copy the collection. The listing is a submodule PR.
- **awesome-koreader** entries are one sentence, start with a capital letter, end with a period,
  and belong under Games & Entertainment. Disclose that you maintain the plugin when opening
  the PR. The jannick-holm list uses `- [name](url) - description.`; the ruiribeiro04 list uses
  an em dash (`—`).

## Contrib submodule branch

`koreader/contrib` stores each plugin as a git submodule at a path ending in `.koplugin`. A
submodule checks out the whole repository at that path, so the plugin must be at the repository
root at the submodule commit. This repository keeps that mirror on the long-lived
`koreader-contrib` branch instead of creating a second repository; a second repository would
show up as a duplicate plugin in the topic-based stores.

The branch is rebuilt from the **published release tag**, not from an arbitrary local `main`:

```bash
git checkout main
git fetch --tags origin
git subtree split --prefix=mahjong.koplugin vX.Y -b koreader-contrib
git show koreader-contrib:_meta.lua
git push --force-with-lease origin koreader-contrib
```

Run this from a checkout of `main` (or any branch that contains `mahjong.koplugin/`); the split
fails from `koreader-contrib` because that branch has the plugin files at its root. `git fetch
origin` alone does not move local `main`; splitting `vX.Y` guarantees the branch matches the
release asset. `-b` updates an existing branch. Run this after the release exists.
The branch root should contain `_meta.lua`, `main.lua`, `LICENSE`, `README.md`, `icons/`,
`translations/`, and the rest of the plugin files. The split keeps the release's history, so the
previous submodule pin remains an ancestor after the force-push unless the plugin directory's
history was rewritten.

The contrib refresh is two ordered steps: rebuild and push the branch, **then** bump the
submodule. Bumping first points the PR at the old tree. The open PR is
`Quad-Plex/contrib:add-mahjong` against `koreader/contrib:main`.

In a clone of your fork of `koreader/contrib` (so `origin` is the fork, not the plugin
repository), update the PR branch:

```bash
git fetch origin
git checkout add-mahjong
git pull --ff-only origin add-mahjong
git submodule sync -- mahjong.koplugin
git submodule update --init --remote mahjong.koplugin
git -C mahjong.koplugin log -1 --oneline
git add mahjong.koplugin
git commit -m "Update Mahjong Solitaire to vX.Y"
git push origin add-mahjong
```

The expected `.gitmodules` entry is:

```ini
[submodule "mahjong.koplugin"]
	path = mahjong.koplugin
	url = https://github.com/Quad-Plex/komahjong-solitaire.git
	branch = koreader-contrib
```

If the initial contrib PR was already merged, open a small follow-up PR with the updated
submodule commit. If it is still open, push the bump to the same branch. The contrib maintainers
review the plugin itself; keep the branch current so their checkout matches the latest release.

## Troubleshooting

- **AppStore/Storefront does not show the plugin:** confirm the `koreader-plugin` topic is set,
  the repository is public and not archived, and the release is stable (not a draft or
  pre-release). Refresh the store cache.
- **The official `q=koplugin` search does not show the plugin:** the query exceeds GitHub's
  1,000-result search cap and this repo currently ranks outside the visible results. The
  `koplugin` topic still puts the repo on the `topic:koplugin` page; the stores use
  `koreader-plugin`.
- **"Check updates" offers nothing after a release:** confirm `_meta.version` matches the tag
  without `v`, the release asset name contains `koplugin`, and the release is the latest stable
  one.
- **The release workflow fails at "Verify main is the triggering commit":** another push landed
  while the tests ran. The newer run publishes if one is queued; otherwise push another commit.
  Re-running the same failed workflow will fail the check again.
- **The release workflow fails at the version push:** `main` moved, branch protection blocked the
  bot, or `_meta.version` is higher than the computed release. The newer run will publish if
  `main` moved; otherwise allow the Actions token to push or lower the version to the computed
  target.
- **The contrib submodule cannot be cloned:** confirm `koreader-contrib` is pushed, the
  `branch = koreader-contrib` entry is present, and the pinned commit is reachable from that
  branch.
- **Storefront is stale:** use its refresh action. Its generated catalog may lag the live topic
  search.

## Current listing work

The initial distribution pass was opened around the `v1.35` release:

- [koreader/contrib#220](https://github.com/koreader/contrib/pull/220)
- [jannick-holm/awesome-koreader#53](https://github.com/jannick-holm/awesome-koreader/pull/53)
- [ruiribeiro04/awesome-koreader#16](https://github.com/ruiribeiro04/awesome-koreader/pull/16)

Merged PR pages remain useful references; update or remove this section once the listings are
settled.
