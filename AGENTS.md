# Project instructions

## Always update Google Drive after a build

The user has given a standing instruction: **every time an iOS build is produced, copy the new
IPA over the Drive copies.** Do it as the last step of the work, without waiting to be asked.

Source: the newest build, which is always the "Latest" GitHub release:

```
https://github.com/aloayeigueh-stack/X-Silo/releases/latest/download/X-Silo-unsigned.ipa
```

The repository is private, so fetch it with an authenticated request (the git credential token
works) rather than a plain browser URL:

```bash
TOKEN=$(printf 'protocol=https\nhost=github.com\n\n' | git credential fill | sed -n 's/^password=//p')
ASSET=$(curl -s -H "Authorization: Bearer $TOKEN" \
  https://api.github.com/repos/aloayeigueh-stack/X-Silo/releases/latest \
  | node -e "let s='';process.stdin.on('data',d=>s+=d).on('end',()=>console.log(JSON.parse(s).assets[0].id))")
curl -sL -H "Authorization: Bearer $TOKEN" -H "Accept: application/octet-stream" \
  "https://api.github.com/repos/aloayeigueh-stack/X-Silo/releases/assets/$ASSET" \
  -o X-Silo-unsigned.ipa
```

(Any JSON reader will do in place of the `node` line — `jq '.assets[0].id'` or a short Python
script — and the release page itself works too when someone is signed in.)

Destinations, all three of them, every time:

1. `x-silo/artifacts/X-Silo-unsigned.ipa` in the working folder (the local reference copy, alongside the
   same bytes named `Silo.ipa`).
2. `G:\My Drive\X-Silo.ipa` — the Drive keeps one `<App>.ipa` per app at its root (`X-Silo.ipa`,
   `Nook.ipa`, `TradeDesk.ipa`). The `myapp\Silo iOS\` folder this rule used to name no longer exists.
3. If that Drive folder tree is ever recreated, mirror there too; report the Drive path actually written.

Then verify with `md5sum` that all copies are identical to the downloaded file, and report the
size and the md5 in the final message.

If the Drive folder is not reachable — a different PC, Drive client signed out — say so
plainly instead of skipping silently. The GitHub release is still the fallback the user
downloads from, so nothing is lost; only the Drive mirror is stale.

This covers iOS only. There is no Android build in this project.

## Every change and release also goes to `aloayeigueh-stack`

The user's standing instruction (2026-12-11): the `aloayeigueh-stack` copies must not fall behind. After a
push to `n2dckjj6nn-arch` or `ALoayye`, push the same commit to `aloayeigueh-stack/X-Silo` `main`, and
publish the build there as a release with the IPA asset named `X-Silo-unsigned.ipa` — that is the download
link the notes above use.

This needs a token for `aloayeigueh-stack` in `.secrets/`. The connected GitHub app can read that account
and can create a release, but it cannot push a branch. If the token is missing, say so in the final
message instead of skipping the step silently.

## The injected JavaScript is parsed on every build

`X-Silo/Web/Fingerprint.swift` builds the script a page receives out of Swift string literals, so a typo
in one of them compiles and ships, and only shows up as a broken patch on a page.
`Tools/check-injected-js.mjs` reads that file, fills the Swift interpolations with a number, closes the
helper function the way `Fingerprint.assemble` does, and parses every literal. CI runs it before
XcodeGen, so a syntax error fails the build. Run it by hand with
`node Tools/check-injected-js.mjs` after touching the file.

A new literal must be complete JavaScript (the helper in `header()` is the one that `assemble` closes).
Any literal the reader cannot find is reported as a failure, never skipped.

## When the accounts are out of macOS minutes, build in a public repo for the duration

A free plan gets about 200 macOS minutes a month (2,000 at the 10× macOS rate), and past that
GitHub refuses the job before it starts — 0 steps, no runner, and the check-run says "recent
account payments have failed or your spending limit needs to be increased". **GitHub Actions is
free and unlimited on public repositories**, so the way through without paying is to make the
repository public for the length of the build and put it back afterwards. The owner approved this
on 2026-12-12 ("change it to public and build").

```
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-public.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\publish-release.ps1
```

`build-public.ps1` records the current visibility, makes the repo public, dispatches `ios.yml`,
polls, downloads the IPA to `artifacts\build-<run>\`, and restores the original visibility in a
`finally` block whatever happens. `publish-release.ps1` creates the release and uploads
`X-Silo-unsigned.ipa`.

Two rules for it. **Never leave the repository public** — the source is visible for those minutes,
which is the price of the free runner, and the scripts exist to keep the window short. And
**bump the version first**: `MARKETING_VERSION` in `project.yml` (+0.5 per shipped build) and
`BUILD_NUMBER` in the repo variables (+1), or the release tag and the About screen will both lie.

Before making a repository public, scan the history for credentials (`git log --all -S'ghp_'` and
the same for `sk-`, `PRIVATE KEY`, `.dev.vars`). The check on 2026-12-12 found none, only a D1
database id in an old `wrangler.toml`.

## Every variant paints its own canvas, and the picture must differ, not just the hash

Canvas readback is where a GPU shows through. Build #55 shipped **400 distinct
canvas hashes** and still failed the owner's test — "no variant should share the
same canvas noise" — because the closest two variants agreed on **96% of their
pixels**. The cause was the sequence, not the strength: the patch stepped a
linear congruential generator on a double, `state * 1103515245 + 12345`. That
product is 2.4e18, past the 9e15 a double holds exactly, so the low bits were
rounded away and every seed fell onto one short cycle — two variants produced
the same noise shifted by a pixel. `canvasPatch` now mixes the seed into a
32-bit xorshift (`Math.imul`, `>>> 0`), and since build #100 the step moves
**up or down** on 4% to 16% of the pixels by one to three steps, clamped at 0
and 255. Green and blue pick their own sign on each moved pixel and may add the
variant's **tint** of 0 to 2 steps to part of them (build #100), so two units of
one model differ in colour as well as in brightness and no fixed rule ties the
three channels together. The batch before build #100 moved 42% to 95% of the
pixels by 7 to 24 steps, which read as edited, not as a phone.

`Tools/canvas.test.mjs` runs the real patch against a fake canvas and measures
the closest pair in the pool: it fails below 0.03 mean absolute channel
difference, below 4% of pixels differing, or when all three channels still
follow one fixed rule. Measured now, at 376 variants (47 Safari rows at 8
identities each, `variantsPerEntry = 8`, `batchSize = 4`): the closest pair of
all 376 is **0.049 per channel in 5.4% of the pixels**. Each Safari string
carries two batches of 4: slots 0 to 3 are the original 188 (variant numbers
`identityBase = 2_000` to 2_187, the same values as Cellu build 131) and slots
4 to 7 are the salted 188 of build 5 (numbers 3_000 to 3_187). The pool
formulas in `UserAgentPool.swift` are density `4 + (id * 5) % 13`, step
`1 + (id * 23) % 3` and tint `(id * 37) % 3`. `valueID(forVariantID:)` reads
the original batch at its own number and the salted batch at
`id - secondBatchBase + identityBase + xSiloValueSalt` with
`xSiloValueSalt = 100_037`, so all 376 variants differ from one another and
stay in a real phone's range.
It finds that pair through each variant's nearest neighbours in mean
luminance, 40 on each side. Run it by hand with `node Tools/canvas.test.mjs`;
CI runs it before XcodeGen and `scripts/isolation-check.sh` has 26a–26e,
27a–27e, 28a–28e and 9ct.

Never reintroduce a floating-point LCG in either patch, and never judge this by
the hash alone: two different hashes can be the same picture.

## Every variant answers with its own audio, and the render is where that is read

The audio fingerprint a site actually takes is not the analyser: it is one
`OfflineAudioContext` render, summed, and hashed. Until build #55 no patch
touched it, so every X-Silo answered with WebKit's own value and **all 400
variants shared one audio hash** — the owner saw exactly that. The pool holds
376 variants (47 Safari rows at 8 identities each: the original 188 at Cellu
values and the 188 salted values of build 5, `xSiloValueSalt = 100_037`).
The gain has 201 whole-millionth steps in its real-phone range, so each batch
of 188 has distinct gains and the two batches share some steps; seeds and
drift keep all 376 audio sums and sample patterns distinct. `audioPatch` in
`X-Silo/Web/Fingerprint.swift` now shapes the rendered buffer itself, once, and
hands the same shaped buffer to `oncomplete`, the `complete` event and the
promise. Never remove that, and never let a variant reuse a neighbour's numbers:

- the seed walks 4,000,000 numbers by 21,241, so two variants are far apart in
  the sequence rather than neighbours in it;
- the gain stays inside ±100 millionths (a hundredth of a percent) since
  build #92 — the ±30% of build #58 read as an edited browser, not a phone;
  the seed and the drift are what make every variant sum to its own value;
- the drift spans 40 values by `5 + (id * 13) % 40`, from 5 to 44 millionths;
- both are whole numbers, never a decimal, so no locale's separator reaches a page.

`Tools/audio.test.mjs` runs the real injected patch against a fake WebKit and
refuses a pool where two variants share a seed, a sum or a sample pattern, or
where a gain leaves the ±100-millionth range a real phone stays in; CI runs it
before XcodeGen, and `scripts/isolation-check.sh` has 25a–25e.
Run it by hand with `node Tools/audio.test.mjs` after touching the patch.

## No text-metrics patch, and no account or login screen

The current Cellu source has no `measureText` patch and no `Tools/text.test.mjs`;
X-Silo is an exact copy of that source, so neither is present. Do not add a text
patch or a text test without a new owner decision.

The account feature is removed from X-Silo. `LoginView.swift`,
`SyncSettingsView.swift` and the `Sync/` folder do not exist. `RootView` shows
the shelf or the notes directly, with no sign-in gate. `SettingsView` has no
account row. `X-SiloStore` has no sync engine and no snapshot apply. The exit
probe uses the server URL directly (`ProxyProbe.ownServer`). Do not add a login
screen, account row or sync engine back to X-Silo. `scripts/isolation-check.sh`
checks `2` and `9cv` pin this.


## A filter rule is dropped, never widened

The bundled rule file is generated, and the one translation that can hurt a page is the path. A
WebKit content blocker keys a rule on a URL pattern and a resource type: `||host^` is expressible,
`||host/path` is not. Shortening it to the host blocks every request to that host — build #53 did
that to 4,928 hosts (github.com, jsdelivr.net, googleapis.com, amazon.com, microsoft.com …) and
pages stopped loading fully. So `Tools/lists.mjs` and `Tools/easylist.mjs` keep a rule only when
nothing follows the host but the `^` boundary, and drop the rest. Never "recover" a path rule by
truncating it; if a path has to be blocked, it belongs in `RuleBuilder.trackerDomains`, which is
already a regex built in Swift.

`Tools/lists.test.mjs` pins this: it runs the converter on a fixture of the shapes the lists
contain, then reads the shipped `easylist-rules.txt` and refuses a widened host. CI runs it before
XcodeGen, `scripts/isolation-check.sh` has 24a–24e, and it can be run by hand with
`node Tools/lists.test.mjs` (or `bun`). Regenerate the file with

```
node Tools/lists.mjs X-Silo/Resources/easylist-rules.txt 107970 <easylist> <easyprivacy> <peter-lowe>
```

## Do not touch the X-Silo button on the Notes screen

Owner instruction (2026-12-19): **the X-Silo button on the Notes screen must be completely transparent
and not visible, and must still be there and work.** Do not change it again until the owner says so.
It is a `.overlay(alignment: .topLeading)` button with a `Color.clear` 64×44 label, a rectangle
content shape and `.buttonStyle(.plain)` in `X-Silo/Views/NotesView.swift`. Do not move it back into a
toolbar item: on iOS 26 the toolbar draws its glass capsule for a clear label, and a toolbar button
with `.opacity(0)` stopped taking taps (build 97). The clear overlay draws nothing and still opens
the shelf (build 98).
