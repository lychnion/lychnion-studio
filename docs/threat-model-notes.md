# Threat-model notes

Working notes for [threat-model.md](../threat-model.md): how the first
draft was made, the questions it waits on, and the candidate issues found
on the way. The model describes the contract; this file lists defects and
follow-ups. Nothing here is filed as an issue yet.

## How the first draft was made (2026-12-16)

- Bound on 2026-12-16 to commit `a0760a4` on `main` (committed 2026-11-20). `f6aa71a` landed after it and only
  bumps `setup-dart` in CI, so no claim changes.
- Alpha-Omega `threat-model` plugin 1.2.1 at commit `192fd60`, full flow:
  recon, surface pass, authoring, backtest, sidecar. Draft-first: no
  maintainer answered yet, so the interview became the 19 questions in
  §1.18, and the status is "under maintainer review". Triage policy
  `strict`: an assumption only escalates.
- Every claim carries a tag. Most rest on public sources of this repository
  (README, `docs/publishing.md`, the command-line help, contract comments in
  `lib/`), issues #8 and #11, or the app repository's accepted model and
  docs, cited as documented. No claim is tagged *maintainer*. Where those
  sources are silent, the claim is an assumption and only escalates, for
  example "page text is not vetted, prompt injection included" (Q8): the
  README's "Review and edit it" does not say that.
- The app model (`lychnion/lychnion`, bound to `be565e8`) is the sibling:
  signing, the desktop app, the publisher key in use, key statements,
  attestations and phones stay there. This model takes the part its §1.3
  left out ("Lychnion Studio"). `lychnion-data` is named as a sibling with
  a draft in progress; nothing here depends on it.
- Three project dimensions were added to the contract matrix:
  `x-outbound-requests` (fetch), `x-untrusted-html` (extract, draft) and
  `x-publisher-key-handling` (draft, build, publisher-guide).
- Checks run: `dart pub get --offline --enforce-lockfile` and `dart test`
  (25 tests pass). The command line was run offline on a crafted saved page
  (see the candidate issues). No publisher key was touched. Branch rules
  were read with `gh api`, read-only: `main` is not protected and has no
  ruleset; private vulnerability reporting, secret scanning and push
  protection are on.
- Validator (`tests/harness/validate_model.py` of the plugin): 92 checks
  passed, with 1 warning that the prose (about 10,900 words) is longer than
  the 7,000-word guideline. The validator does not check the confidence
  counts against the tags. The Dart `file:line`
  citations and the quoted source strings were checked with a separate
  script: every citation points at the line it names.
- Backtest: 45 items in 22 clusters, 25 with a real history (17 fixes in
  this repository's history, 4 open items of #8 and #11, 4 issues of the
  app repository), 20 synthesized. Every fixed item routes `VALID`. The
  routing table is producer-side and not committed (`.threat-model/` is
  ignored).

To regenerate the companions after editing the prose: rebuild
`threat-model.yaml` from the prose tables, run the plugin's `export_json.py`,
complete `description` and `trust_boundaries` in the JSON from §1.4, then
run the validator with `--json-report`. The small scripts that do this are
not in this repository yet (a follow-up).

## Questions, by wave

The full text, proposed answers and where each answer lands are in §1.18.

- **Wave 1, scope and setup** (Q1 to Q6): what is in scope and whether the
  library is a supported interface; who is trusted; whether `http://` pages
  are a supported setup; the side-effects inventory, including the proxy
  variables; a `SECURITY.md`; the planned licence checks.
- **Wave 2, what a page can put into a guide** (Q7 to Q10): hidden text;
  page text, instructions to the AI included, is not vetted; size limits on
  local files; `check` on files from others.
- **Wave 3, network and outputs** (Q11 to Q14): which hosts are contacted
  and certificate checks; query strings in published addresses; terminal
  output; the copied id and version rules.
- **Wave 4, supply path, keys and meta** (Q15 to Q19): `main` as
  publication without branch rules; pull requests in CI; dependencies and
  the native SQLite download; the key guide; policy and re-binding.

Beyond the plugin's own bank, a project-specific question bank was used
for text an AI reads, published files and command lines. The studio has no
model, but its output becomes text the app's AI reads, so those questions
shaped Q7 and Q8.

## Candidate issues

"Confirmed" means the code path was read and, where marked, run; "suspected"
means it was not proven. The property is the §1.11 claim each one breaks,
or the §1.12 disclaimer it sits under. Severity is a first guess.

### Break a claimed property

1. **Ids `NUL`, `CON` and ids ending in a dot are accepted** (confirmed by
   running `draft --id NUL` and `--id x.`; low; `draft-shape-before-build`).
   The studio's id rule (`lib/src/draft.dart:16`) is the app's older
   record rule. On Windows, `build` writes `NUL.sqlite`, a device name, and
   an id ending in a dot loses the dot in the file name. The app's record
   rule now refuses both, so the desktop app would refuse to sign; the harm
   is a confusing build on Windows. Fix: refuse them here too, or share
   the rule (#8, "Share id, version and format rules with the app").

### Under a disclaimer, worth fixing

2. **Text hidden other than by markup reaches the draft** (confirmed by
   running; medium; `visible-text-only`, a false friend). Text in elements
   hidden with `style="display:none"`, by a CSS class or off screen, text
   in `textarea`, and zero-width (U+200B) and direction-changing characters
   (U+202E, U+202C) all reach a passage. Only the `hidden` attribute and
   `aria-hidden="true"` are honoured (`lib/src/extract.dart:165`). The
   `pageText` doc comment says "without menus, scripts and hidden text"
   (`lib/src/extract.dart:53`), which reads as more than that. A
   reviewer reading the draft sees the text, but invisible characters and
   direction changes are easy to miss in an editor. Fix: correct the doc
   comment; drop `style` with `display:none` or `visibility:hidden`, and
   `textarea`; strip or flag invisible and bidi control characters.
3. **A redirect from https to http is followed** (confirmed by reading;
   medium; `fetched-page-integrity`). `HttpClient` follows redirects with
   its defaults (`lib/src/fetch.dart:31`); only non-web schemes are
   refused (`lib/src/fetch.dart:46`). Already on #8.
4. **Redirects and addresses may reach private hosts** (confirmed by
   reading; low; `outbound-request-reach`). A page can redirect `draft` to
   `localhost`, a router or a cloud metadata address, and the text of the
   reply lands in the draft, then in a published guide if not reviewed. The
   publisher runs the tool on their own computer, so the reach is theirs.
   Fix, if wanted: refuse redirects to private and loopback addresses.
5. **Query strings and fragments are published** (confirmed by reading;
   medium; `url-query-published`). `_publicUrl` removes only a user name
   and password (`lib/src/draft.dart:49`). A session token in the query
   goes into the guide and is shown to every reader. Fix: warn in `draft`
   when an address has a query string, and say it in `docs/publishing.md`.
6. **Credentials are printed in error lines** (confirmed by reading; low;
   `terminal-output-redaction`). Errors repeat the address as typed,
   user name and password included (`lib/src/fetch.dart:43`,
   `lib/src/fetch.dart:85`, printed at `bin/lychnion_studio.dart:81`), and
   a `SocketException` message may repeat the host and address again.
   Fix: print the address through `_publicUrl`.
7. **The source address is the one typed, not the one read** (confirmed by
   reading; low; `fetched-page-integrity`). `_fetch` returns
   `url: source` (`lib/src/fetch.dart:110`), so after a redirect the guide
   links to the first address while its text came from another. Fix: say
   so in the draft, or keep the final address for review.
8. **`check` does not check source addresses** (confirmed by reading the
   pinned `lychnion_guide`; low; `check-means-safe`). A guide with a
   `javascript:` or `file:` source address passes `check`; `build` refuses
   it only because `draftProblems` checks drafts
   (`lib/src/draft.dart:175`). The app's `source-label-destination`
   property covers what phones do with it. Fix belongs in
   `lychnion_guide` (app repository).
9. **`check` opens files without `trusted_schema=OFF`** (suspected; low;
   `check-crafted-files`). The pinned `lychnion_guide` opens guides
   read-only but sets no defensive SQLite options. Same as app #115; the
   fix belongs there.

10. **Requests go through a proxy named in the environment** (confirmed
    by reading and reproduced; medium; `outbound-request-reach`, §1.5).
    `HttpClient` is created without `findProxy` (`lib/src/fetch.dart:31`),
    so the default reads `http_proxy`, `https_proxy` and `no_proxy` (also
    in capitals). A proxy left set on the publisher's computer, or set by
    other software, sees every address read, and for `http://` pages can
    change the text. The docs say nothing about it. Fix: either document it
    or set `findProxy` to go direct; the maintainers decide (Q4).

### Hardening and documentation

11. **`HTTPS://` in capitals gives an empty source address** (confirmed by
    reading; low; `draft-defaults`). `readPage` accepts the scheme in any
    case, but `makeDraft` checks with a case-sensitive `startsWith`
    (`lib/src/draft.dart:86`), so the address is left empty as for a saved
    file. `build` then refuses the draft until it is filled in.
12. **`readPage` doc comment has the order wrong** (confirmed; doc).
    It says a saved file is tried first (`lib/src/fetch.dart:20`); the code
    tries an http(s) address first (`lib/src/fetch.dart:29`).
13. **`draft.json.new` can be left behind** (confirmed by reading; low;
    `draft-not-replaced`). If the rename fails
    (`bin/lychnion_studio.dart:106`), the `.new` file stays and is not in
    `.gitignore`.
14. **A response without a `Content-Type` is read as HTML** (confirmed by
    reading; low; `fetch-limits`). `lib/src/fetch.dart:88` treats a
    missing type as `text/html`, so a PDF or image sent without a type is
    decoded as UTF-8 and refused only if it is not valid UTF-8. The model
    now says "when the server sends a type".
15. **A kept passage can be longer than 420 characters** (confirmed by
    reading; low; `deep-pages-no-crash` wording). A short closing piece is
    joined to the passage before it (`lib/src/extract.dart:288`), so the
    joined passage can pass 420 characters. The model now says so; a limit
    after joining would keep passages within the app's expectations.
16. **No test for the 5 MB limit while reading** (confirmed; test gap;
    `fetch-limits`). Tests cover `Content-Length` but not the streaming cap
    (`lib/src/fetch.dart:104`) or a compressed body that grows past it.
17. **`main` has no branch protection or required checks** (confirmed with
    `gh api`; medium; `main-review-enforcement`). Publishers download
    `main`. The app repository has a ruleset "main: CI must pass"; this one
    has none. Fix: the same ruleset here.
18. **No `SECURITY.md`** (confirmed; doc). Private vulnerability reporting
    is on, but nothing in the repository says so (Q5).

## What the app model may want to change

- §1.1 "Sibling models: none": name this model and the `lychnion-data`
  draft.
- §1.3 "Lychnion Studio" line: point to this model instead of only putting
  the studio out of scope.
- `publisher-content` (§1.12): say that guides made with the studio carry
  page text as it was, including text hidden by CSS and invisible
  characters, unless the publisher removed it.
- `docs/distribution.md` "Publishing your own packages" describes licence
  checks, translation, signing in the studio and publishing to a node as
  if planned together; only drafting, building and checking are built.
- The app's record id rule is now stricter than the studio's copy (trailing
  dot, Windows device names); sharing it (#8) would keep them in step.
