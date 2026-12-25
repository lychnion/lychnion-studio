# Threat model — Lychnion Studio

## 1.1 Header

- **Project**: Lychnion Studio, the publisher tools for Lychnion (リクニオン),
  an offline safety assistant for Japan. Repository `lychnion/lychnion-studio`.
- **Version binding**: commit `297aec6` on `main` (merged and bound
  2026-12-25), package version `0.1.0`, not tagged. The studio has no
  releases: publishers clone `main` or download it as a ZIP, so a merge to
  `main` is what reaches them *(documented, docs/publishing.md "Make it")*.
  A report against a later commit is triaged against the model as it stood
  at that commit, not against HEAD. The first version was bound to
  `a0760a4`, the second to `5513e21`.
- **Date and authors**: first version 2026-12-16, this revision
  2026-12-24, updated 2026-12-25. Drafted with AI assistance for the Lychnion authors. The
  maintainer answered Q1 to Q20 on 2026-12-16
  (`docs/threat-model-questions.md`). The revision adds the reading of PDFs
  (issue #3, merged as `5513e21`) as the family `pdf`; the maintainer
  answered its questions, Q21 to Q24, on 2026-12-24. A small update on
  2026-12-25 follows PR #25 (lines of tables and lists, letters that only
  cut out a shape), PR #28 (which lines outside a table are joined) and
  PR #29 (lines inside table cells, more pages named), PR #30 (small
  frames in table cells), PR #32 (dropped passages listed, rules for a
  site, no redirect from https to http), PR #34 (text around the main
  part of a page listed), PR #36 (limits for the time and memory of web
  pages, pages marked hidden as a whole) and PR #39 (repeated and very long
  headings, hidden parts of a page named) and
  moves the binding from `5513e21` to `297aec6`. No change to the model
  changed code.
- **Generation metadata**: first version by Claude Opus 5.5
  (`claude-opus-5-5`), effort low; this revision by Claude Opus 5.6
  (`claude-opus-5-6`), by hand on the changed areas, with the plugin's
  validator and exporter. Skills of the first version: Alpha-Omega `threat-model` plugin 1.2.1 at commit `192fd60`
  (`threat-model`, `threat-model-recon`, `threat-model-surface`,
  `threat-model-authoring`, `threat-model-backtest`, `threat-model-sidecar`,
  `threat-model-interview`). The interview ran draft-first: the draft's
  questions were answered in one batch. Question bank: the
  plugin's bank plus a project-specific question bank (text an AI reads,
  published files, command lines, meta).
- **Reporting cross-reference**: findings against a §1.11 property go to
  GitHub private vulnerability reporting on this repository (switched on)
  or to hello@lychnion.com, as `SECURITY.md` says *(documented, SECURITY.md
  "Report a problem")*. Findings that §1.3 or §1.12 rule out are closed by
  citing this document.
- **Status**: accepted, 2026-12-24; updated for PR #25, PR #28, PR #29, PR #30, PR #32, PR #34, PR #36 and PR #39 on 2026-12-25, with no new
  question. The maintainer answered all 24 questions
  (Q1 to Q20 on 2026-12-16, Q21 to Q24 on 2026-12-24); no **inferred** or
  **assumption** claim is left. The closure constraint still holds for
  anything added later: an **inferred** claim may escalate a report but
  never close it, and an **assumption** closes nothing under the declared
  policy.
- **Triage policy**: `strict`. An **assumption** escalates like an
  **inferred** claim.
- **Provenance legend**: *(documented, source)* = stated in a named public
  source: this repository's README, `docs/publishing.md`, the command-line
  help, a code comment that states a contract, an issue written by the
  maintainer, or a document of the sibling app repository, cited with its
  path there; *(maintainer, YYYY-MM)* = answered by the maintainer (the
  rulings are in `docs/threat-model-questions.md`, Q1 to Q24); *(assumption, QN)* = a
  conservative default applied until question `QN` is answered;
  *(inferred, QN)* = read from code and still open as `QN`. None of the
  last two is left.
- **Glossary**: a *disposition* is the label a triager gives a report
  (§1.17). A *sink* is the code that consumes attacker input. A *disclaimed
  property* is a protection the project says it does not give (§1.12).
  *Escalated* means the model points at a route but lacks the authority to
  close; the report goes to the maintainer. A *guide* is one SQLite file
  (`<id>.sqlite`) of short passages, their sources, a name and a notice,
  read by the Lychnion app. A *draft* is the JSON file `draft` writes and
  `build` reads. A *publisher* is a city, club or other body that signs
  guides with its own key in the Lychnion desktop app. *The app* is
  `lychnion/lychnion`; *the pin* is the commit of
  `packages/lychnion_guide` this repository uses.
- **Confidence** (counts of the tags in this prose, not of YAML entries): 135 documented / 113 maintainer / 0 inferred / 0 assumption.
- **Backtest note** (first version): routed 48 items in 22 clusters across all 6
  in-model component families, all 8 required contract dimensions and the
  3 project dimensions. 25 carry a real outcome: 17 fixes in this
  repository's history (the review rounds of PR #1, and PRs #9 and #10),
  4 open items of issues #8 and #11, and 4 issues of `lychnion/lychnion`
  (#115, #118, #119, #124). 23 are synthesized, mostly from the candidate
  issues in `docs/threat-model-notes.md`. Routed 25 `VALID`, 13
  `BY-DESIGN: property-disclaimed`, 3 `KNOWN-NON-FINDING`, 2
  `OUT-OF-MODEL: trusted-input`, 2 `OUT-OF-MODEL: unsupported-component`,
  2 `OUT-OF-MODEL: adversary-not-in-scope`, 1
  `OUT-OF-MODEL: non-default-build`, 0 `MODEL-GAP`. All 17 items fixed in
  this repository route `VALID`, so the fail-safe figure is 0. 23 of 48
  (48%) close outright, all on documented or maintainer claims; none
  escalates. Re-run after the answers: the 15 items that had escalated or
  hit an unresolved row now route uniquely (the 2 former `MODEL-GAP`s to
  the new properties `pages-are-data` and `https-certificates-checked`),
  1 case was added for the proxy ruling, 1 for the ruleset
  (`main-needs-green-ci`), and 1 for the bypass ruling (Q20). The item fixed in the app
  repository (#119) routes to the sibling model. No contradiction with a
  historical outcome.
- **Backtest note** (PDF revision, 2026-12-24, updated 2026-12-25): the 48 items were not
  routed again; the properties they rest on kept their meaning. 18 PDF cases
  were routed by hand. 11 are real: 6 from the reviews of PR #24 before its
  merge (repeated narrow digits dropped, the `#` of `#7119` deleted, table
  rows merged, a lone 119 taken for a page number, missing parts not
  noticed, two shelters in one cell joined) and 5 from later reviews (lines
  of a cell with sentences joined, and rows of a ruled list with one column
  joined, both fixed by PR #25; a cut part packed in two ways not noticed,
  issue 23 of the notes; an underlined name moved out of its table row,
  issue 28, fixed for lines by PR #29; long lines of a list without ruled lines joined,
  issue 26, now rare since PR #28). 10 of them route `VALID` to `pdf-no-silent-loss`; the last
  routes `BY-DESIGN: property-disclaimed` (`pdf-tables-and-order`), because
  the guide tells publishers to check for it. 7 are synthesized: a reader still busy after 60 s
  and text on a switched-off layer in a passage route `VALID`; a part packed
  twice that gets past the size check routes `KNOWN-NON-FINDING`; white text
  on white and a mixed-up table without ruled lines route `BY-DESIGN:
  property-disclaimed`. Two escalated until the answers: a PDF that shows
  one text and hands over another now routes `BY-DESIGN:
  property-disclaimed` (`pdf-text-as-drawn`, Q21), and a wrong result of
  `pdf_cos` itself routes `OUT-OF-MODEL: dependency-contract` (§1.9, Q22).
  None escalates.
- **Sibling models**: `lychnion/lychnion`, the app, accepted
  (`threat-model.md` there, bound to `be565e8`): phones, the desktop app,
  its publisher key and signing, `packages/lychnion_guide`. Its §1.1 names
  lychnion-data and lychnion-studio as siblings with accepted models, and
  its §1.3 still keeps this repository out of its own scope; this model
  takes that part. `lychnion/lychnion-data`, Lychnion's own
  guides and its signing key, accepted (`threat-model.md` there, merged in
  lychnion/lychnion-data#46).

Lychnion Studio turns a publisher's own web pages into a guide for the
Lychnion app. It is a pure Dart command line with three commands: `draft`
reads pages (addresses, or saved `.html`, `.txt` and `.pdf` files) into an
editable draft, `build` writes the guide file, and `check` opens a guide as the app
does. The publisher reviews the draft, builds the guide, and then signs and
publishes it in the Lychnion desktop app, never in the studio. The
repository also holds the publisher guide, `docs/publishing.md`, which
explains how to keep the publisher key, back it up, replace or revoke it,
and take down an old QR code after a theft.

> **Triager quick-start.** Given an inbound finding:
> 0. Read the triage policy above (`strict`). It decides what an
>    **assumption** may do in step 8: here, escalate only.
> 1. Locate the sink and find its row in the §1.7 input-trust table, or the
>    §1.8 output row for "a publisher or the app may assume X" findings.
> 2. Locate the contract dimension (numeric domain, failure atomicity,
>    recursive or cyclic topology, callback execution,
>    serialization/reconstruction, reference lifecycle, concurrency,
>    resource complexity, and the project dimensions `x-outbound-requests`,
>    `x-untrusted-html`, `x-untrusted-pdf`, `x-publisher-key-handling`) and
>    follow the component's §1.7 matrix row to its claim.
> 3. Check the attacker capability against §1.10. Tell apart the author of
>    a page or a PDF, someone on the network path, a contributor's pull request and
>    the publisher running the tool: they hold different capabilities.
> 4. Check the component against §1.2 and §1.3. Signing, phones and the
>    app's own checks belong to the app model. Check any option or edited
>    pin against §1.6.
> 5. If the root cause is in a dependency (`lychnion_guide` at the pin,
>    `html`, `pdf_cos`, `sqlite3`, `dart:io`), apply §1.9.
> 6. Apply the §1.17 precedence, starting with an exact §1.15 match.
> 7. Assign exactly one §1.17 disposition and cite its licensing section. If
>    none fits, assign `MODEL-GAP` and trigger §1.16 — do not improvise.
> 8. **Before closing, check the provenance of the licensing claim.** This
>    applies to every `OUT-OF-MODEL: *`, `BY-DESIGN: *` and
>    `KNOWN-NON-FINDING` route; `VALID` and `MODEL-GAP` are unaffected.
>    - **documented** or **maintainer** → close.
>    - **inferred** → escalate, never close.
>    - **assumption** → escalate (this model is `strict`).
>    - A disclaimer resting only on the docs being silent never closes a
>      security-critical report.
>    Record the outcome as `closed`, `provisional` or `escalated`. An
>    escalated finding keeps its disposition; it is not a `MODEL-GAP`.

## 1.2 Scope and intended use

The studio is for publishers: cities, towns, clubs and others who want
their own safety information in Lychnion, made from their own web pages
*(documented, docs/publishing.md intro)*. Its output is a draft and a guide
file on the publisher's computer. Nothing is published until the publisher
reviews the draft and signs the guide in the desktop app *(documented,
README.md "You then sign and publish the file with the Lychnion desktop
app")*. A guide that passes `check` is meant to open in the app *(documented,
README.md "a guide that passes check here passes in the app")*.

Deployment shape: a command line run with `dart run` from a clone or ZIP of
this repository, on macOS, Windows or Linux, by one person *(documented,
docs/publishing.md "Make it")*. There is no server, no daemon and no
release package. The Dart library under `lib/` is the command line's
implementation, not a supported interface of its own *(maintainer, 2026-12)*.

Callers and trust levels:

- The **publisher** who runs the commands is trusted on their own computer.
  The addresses, files, options and drafts they give are their choice
  *(maintainer, 2026-12)*.
- The **content of the web pages** they name is not trusted: it may hold
  text the publisher did not mean to publish, hidden text, or instructions
  aimed at the app's AI *(maintainer, 2026-12)*. The same goes for **PDFs**,
  which are untrusted input *(documented, README.md "PDFs are untrusted
  input")*.
- **People who read the guide in the app** are the ones a bad guide harms.
  What the app does with a guide is the app model's contract *(documented,
  lychnion threat-model.md §1.12 publisher-content)*.
- The **maintainers** of this repository and of the app repository decide
  what code reaches publishers *(maintainer, 2026-12)*. On this
  repository, `main` changes only through a pull request with green CI,
  unless an admin bypasses the ruleset, which §1.6 limits to emergencies
  and never allows for `docs/publishing.md` *(documented, GitHub ruleset 29688763 "main: pull request and CI", read through the GitHub API on 2026-12-16)*.

| Component family | Representative entry point | Touches outside the process? | In model? | Provenance |
| --- | --- | --- | --- | --- |
| `fetch`: reading a page from an http(s) address or a saved file | `readPage` | network, file system | in | *(maintainer, 2026-12)* |
| `pdf`: the text of a PDF, by pages, and what the publisher should compare; `lib/src/pdf*.dart` | `readPdf` | no | in | *(documented, README.md "PDFs are untrusted input")* |
| `extract`: HTML to lines, lines to passages | `pageText`, `passages` | no | in | *(maintainer, 2026-12)* |
| `draft`: the draft, its defaults and its checks; the `draft` command | `makeDraft`, `draftProblems` | file system | in | *(maintainer, 2026-12)* |
| `build`: `build` and `check`, through `lychnion_guide` at the pin | `buildGuide`, `checkGuide` | file system | in | *(maintainer, 2026-12)* |
| `publisher-guide`: `docs/publishing.md`, the steps for keys, backups, replacement, revocation and statements | "Your key" | no | in | *(maintainer, 2026-12)* |
| `supply-path`: what reaches publishers: `main`, the pin, `pubspec.lock`, CI, Dependabot | `pubspec.yaml`, `.github/workflows/ci.yml` | network | in | *(maintainer, 2026-12)* |
| `test/`, `.serena/`, `.claude/` | tests and editor settings | varies | out (§1.3) | *(maintainer, 2026-12)* |
| Signing, publishing, phones, bases, nodes | the app repository | — | out (§1.3), app model | *(documented, README.md "You then sign and publish the file with the Lychnion desktop app")* |

## 1.3 Out of scope (explicit non-goals)

- **Signing, keys in use, and everything after signing.** The desktop app
  makes and keeps the publisher key, signs, installs and passes guides on;
  phones decide whom to trust. Those are the app model's (its `publishing`,
  `downloads` and `answers` families) *(documented, lychnion
  docs/distribution.md "Publishing on the desktop")*. A report about them
  goes to `lychnion/lychnion`.
- **Publisher identity.** Whether a key belongs to the body it names, the
  "Checked by Lychnion" attestation and the warnings for names that look
  official are the app's *(documented, lychnion docs/attestations.md "What
  an attestation does, and what it never does")*.
- **The Lychnion signing key and Lychnion's own guides** belong to
  `lychnion-data` and the app model's §1.3 *(documented, lychnion
  threat-model.md §1.3 "The Lychnion signing key and the maintainers'
  accounts")*.
- **Correctness of a publisher's content.** Wrong, outdated or harmful text
  on the publisher's pages is the publisher's; the studio copies it for
  review (§1.12 `page-content-vetting`) *(documented, docs/publishing.md
  "What makes a good guide")*.
- **Someone who already controls the publisher's computer** or user account
  can change drafts, guides and the key file *(documented, lychnion
  SECURITY.md "Out of scope")*.
- **`test/`, `.serena/` and `.claude/`** are not run by publishers
  *(maintainer, 2026-12)*.
- **Plans that are not built.** Translation with a larger model, a desktop
  window and publishing to a node are listed as not built yet
  *(documented, docs/publishing.md "Not yet")*, as are the open enhancement
  issues #4 to #7. Text in pictures (scanned PDFs) is not read either
  *(documented, README.md "Not yet")*. The licence checks planned in the app's
  docs/distribution.md "Publishing your own packages" are not built either
  *(maintainer, 2026-12)*. This model describes the code at the bound commit.
- **Licence compliance** of the content is a normal issue, not a security
  property *(documented, lychnion threat-model.md §1.3 "Licence
  compliance")*.

## 1.4 Trust boundaries and data flow

```mermaid
flowchart LR
  subgraph Web
    W[Publisher's web pages<br/>and pages it redirects to]
  end
  O[Publisher, on own computer] -->|addresses, files, options| S[lychnion_studio draft]
  W -->|HTML, text or PDF, http or https| S
  S -->|draft.json| O
  O -->|reviewed draft| B[lychnion_studio build]
  B -->|id.sqlite, checked| D[Desktop app: sign and publish]
  D -->|signed guide| P[Phones and bases]
  G[lychnion/lychnion<br/>lychnion_guide at the pin] -->|build and check code| B
  M[main of lychnion-studio] -->|clone or ZIP| O
```

Trust transitions:

1. **Page to draft.** Bytes from a web host or a saved file become passages
   in `draft.json`. The studio limits size, time and type, keeps only text
   *(documented, lib/src/fetch.dart `readPage` doc comment)*, and drops
   what is marked hidden, except a mark on the page as a whole *(documented, lib/src/extract.dart `_skip` comment
   "Never text people read")*; it does not judge the text *(maintainer, 2026-12)*.
   A web page and a PDF are each read in an isolate of its own that is
   stopped at limits for time and memory *(documented, README.md "PDFs are
   untrusted input" and "Web pages are untrusted input too")*.
2. **Draft to guide.** The publisher reviews and edits the draft. `build`
   checks its shape and writes a guide that the app at the pin can open
   *(documented, docs/publishing.md "Review" and "Build")*.
3. **Guide to signed guide.** The desktop app checks the file again, signs
   it with the publisher key and installs it. This is the boundary where
   phones start to trust the content, and it lies outside this repository
   *(documented, lychnion docs/distribution.md "Publishing on the
   desktop")*.
4. **Repository to publisher.** Publishers run the code on `main` and the
   `lychnion_guide` commit it pins *(documented, README.md "pubspec.yaml
   pins it to a commit")*.

Reachability preconditions:

- `fetch`: in model if reachable from a response of a host the studio
  contacted (status, headers, body, redirects, timing) or from a saved page
  file.
- `pdf`: in model if reachable from the bytes of a PDF, fetched or saved.
- `extract`: in model if reachable from page text or markup.
- `draft`: in model if reachable from page content, or if the draft the
  studio writes differs from what the pages and options say.
- `build`: in model if reachable from a draft or a guide file given to
  `build` or `check`, or if `check` accepts a guide the app at the pin
  cannot open.
- `publisher-guide`: in model if following a step in `docs/publishing.md`
  exposes the key, or leaves phones trusting a key the publisher meant to
  revoke.
- `supply-path`: in model if code reaches publishers' computers other than
  through a merge to `main` and the pinned commit, or if a pull request's
  CI run gets a secret or write access.

## 1.5 Assumptions about the environment

- **Platforms**: macOS, Windows and Linux with Dart 3.12.2 or newer
  *(documented, pubspec.yaml environment sdk "^3.12.2")*.
- **First run**: `dart pub get` needs internet; it downloads the libraries,
  including SQLite *(documented, docs/publishing.md section Make it, the
  line on internet for the first run)*.
- **The computer**: one person's computer, trusted by that person. Files
  the studio writes are as safe as that user account. The publisher key is
  not on this path: it lives in the desktop app's folder *(documented,
  docs/publishing.md section Your key)*.
- **Pages**: web pages in UTF-8, Shift_JIS (code page 932) or EUC-JP,
  saved text files in UTF-8, and PDFs with text. Other charsets, text that
  does not fit its charset, and scanned PDFs are refused with a hint what to
  do instead *(documented, lib/src/fetch.dart `readPage` doc comment)*. So
  are PDFs that do not say which characters they show *(documented,
  docs/publishing.md "If no page can be read")*.

No-surprise side-effects inventory. Scanned: `bin/` and `lib/`. The pinned
`lychnion_guide` writes the guide through a `.building` file next to it,
creates the output folder if it is missing, and SQLite may write its own
temporary journal files; `check` only reads *(maintainer, 2026-12)*.

| Effect | Stance | Where | Provenance |
| --- | --- | --- | --- |
| Outbound HTTP(S) | conditional | `draft` only, one GET per address given, plus at most 5 redirects, none from `https` to `http`; user agent `lychnion-studio`, no cookies | *(maintainer, 2026-12)* |
| Requests for anything a page links or embeds (images, scripts, styles, frames) | absent | `fetch`, `extract` | *(maintainer, 2026-12)* |
| Running anything from a page (scripts, templates) | absent | `fetch`, `extract`: there is no script engine | *(maintainer, 2026-12)* |
| Running or requesting anything a PDF holds (scripts, links, attachments, files it points to) | absent | `pdf`: neither the studio's reader nor `pdf_cos` 16.6.0 has a script engine or opens a file, a socket or a process; `archive`, which unpacks for `pdf_cos`, can open files, but `pdf_cos` gives it only bytes in memory | *(maintainer, 2026-12)* |
| Files read | present | page files and the rules file given to `draft`, the draft given to `build`, the guide given to `check` | *(maintainer, 2026-12)* |
| Files written | present | `draft`: the `--out` file, via `<out>.new`; `build`: `<dir>/<id>.sqlite`, via a `.building` file in the same folder | *(maintainer, 2026-12)* |
| Publisher key, passphrase, key backup, `keys.json` | absent | all commands: none is read, written or asked for | *(documented, README.md sign and publish with the Lychnion desktop app)* |
| Child processes | absent | all commands | *(maintainer, 2026-12)* |
| Listening sockets | absent | all commands | *(maintainer, 2026-12)* |
| Environment variables | present | deliberate; `fetch`: `HttpClient` keeps its default proxy choice (`lib/src/fetch.dart:47`), which reads `http_proxy`, `https_proxy` and `no_proxy` (also in capitals) and sends requests through the proxy they name; `docs/publishing.md` step 1 says so; studio code reads no other variable | *(maintainer, 2026-12)* |
| Telemetry, update checks | absent | studio code; the Dart SDK's own tool settings are the SDK's | *(maintainer, 2026-12)* |
| stdout and stderr | present | one line per result or problem; addresses without user name and password (with exceptions, §1.12 `terminal-output-redaction`), paths as given; what `draft` left out, shortened | *(maintainer, 2026-12)* |

The absent rows are deliberate (Q4 in `docs/threat-model-questions.md`):
a change that adds one of these effects needs a revision of this model.

## 1.6 Build-time and configuration variants

| Variant | Default | Effect on the model | Support stance | Provenance |
| --- | --- | --- | --- | --- |
| `draft --force` | off | Replaces an existing draft | supported | *(documented, bin/lychnion_studio.dart usage text "An existing draft is not replaced unless you add --force")* |
| `--out` of `draft` and `build` | `draft.json`, `build` | The publisher picks where files go | supported | *(documented, bin/lychnion_studio.dart usage text)* |
| `http://` page addresses | accepted | The page can be changed on the way (§1.12 `fetched-page-integrity`); a redirect from `https` to `http` is refused | supported; review is the control | *(maintainer, 2026-12)* |
| Calling the Dart library with other parameters (`readPage(timeout:, pdfLimits:)`, `readPdf(limits:)`, `readPageText(limits:)`, `makeDraft(read:, pageLimits:)`) | not used by the command line | Other limits, other readers | unsupported | *(maintainer, 2026-12)* |
| `ref` of `lychnion_guide` in `pubspec.yaml` moved to a commit that is not on the app's `main` (a PR branch, a fork) | `be565e8`, on the app's `main` | Other build and check code | unsupported | *(documented, README.md "never a PR branch: it may disappear")* |
| Dart older than 3.12.2 | — | Not tested | unsupported | *(documented, pubspec.yaml environment sdk "^3.12.2")* |
| Merge by the admin past the checks (bypass of ruleset 29688763) | possible | A pull request merges without the required CI passing | emergencies only; never for a change to `docs/publishing.md` | *(maintainer, 2026-12)* |

## 1.7 Assumptions about inputs

Inputs reach the studio from four places: the command line, web hosts,
local files, and the pinned app code. The table has one row per
security-relevant operand of the 3 commands, `readPage`, `readPdf`,
`pageText`, `makeDraft`, `buildGuide` and `checkGuide`, and the supply path. The
command line reaches `pageText` only through `readPageText`, which adds the
limits of `deep-pages-no-crash`. The helpers `cleanLines`, `passages`, `ruledPassages`, `draftJson` and `draftProblems` take only
what these rows pass on.

| Entry point | Input operand | Attacker-controllable? | Control kind | Caller must enforce | Provenance |
| --- | --- | --- | --- | --- | --- |
| `draft` command | `PAGE` addresses and file paths | no, the publisher's choice | resource-name | name only pages you mean to publish | *(maintainer, 2026-12)* |
| `draft` command | `--id`, `--publisher`, `--language`, `--region`, `--area`, `--suggestion` | no, the publisher's choice | data | none — `draft-shape-before-build` | *(documented, lib/src/draft.dart `_id` comment "Ids end up in file names")* |
| `draft` command | the rules file given with `--rules` (`skip_headings`, `drop_lines`, `end_marker`) | no, the publisher's own file | data | look at what the rules dropped | *(documented, docs/publishing.md "Look at both each time")* |
| `draft`, `build` commands | `--out`, `--force` | no, the publisher's choice | resource-name | choose where files go | *(documented, bin/lychnion_studio.dart usage text)* |
| `readPage` | response status, `Content-Type`, charset, `Content-Length`, body, timing | yes, the host of the address | data, size, rate | none — `fetch-limits` | *(documented, lib/src/fetch.dart `maxPageBytes` comment "At most this many bytes are read from a page")* |
| `readPage` | redirect target | yes, the host of the address | resource-name | accept any http(s) host the page sends you to | *(maintainer, 2026-12)* |
| `readPage` | bytes on the way over `http://` | yes, anyone on the network path | data | review every passage | *(maintainer, 2026-12)* |
| `readPage` | a saved `.html`, `.htm`, `.txt` or `.pdf` file | no, the publisher's choice; its content is as the page was | data, size | none — `fetch-limits` | *(documented, lib/src/fetch.dart `readPage` doc comment)* |
| `readPdf` | the file's objects, packed parts, number of pages, commands and nesting | yes, whoever makes the PDF | data, size, object-topology | none — `pdf-limits` | *(documented, README.md "PDFs are untrusted input")* |
| `readPdf` | fonts and the tables that name their characters | yes, whoever makes the PDF | data | compare the draft with the PDF | *(documented, docs/publishing.md "Compare it with the PDF")* |
| `readPdf` | text drawn invisibly, on a layer that is off, outside the page or its clip box, or under one upright opaque box or picture; letters that only cut out a shape in which nothing is painted | yes, whoever makes the PDF | data | none — `pdf-hidden-dropped` | *(documented, docs/publishing.md "text nobody can see")* |
| `readPdf` | other text people may not see (white on white, or covered in another way), and the title in the PDF's properties | yes, whoever makes the PDF | data | review every passage | *(documented, docs/publishing.md "Review")* |
| `pageText` | visible text, headings, title | yes, whoever writes the page | data | review every passage | *(maintainer, 2026-12)* |
| `pageText` | text hidden by CSS, off screen, in form fields, or by invisible characters | yes, whoever writes the page | data | review every passage | *(maintainer, 2026-12)* |
| `pageText` | elements marked `hidden` or `aria-hidden` (but not the page as a whole), scripts, styles, menus, ruby text, struck text | yes | data | none — `marked-hidden-dropped` | *(documented, lib/src/extract.dart `_skip` comment "Never text people read")* |
| `pageText` | nesting depth, number of elements, tags left open, line length | yes | object-topology, size | none — `deep-pages-no-crash` | *(documented, README.md "Web pages are untrusted input too")* |
| `makeDraft` | the page address written as the source | the publisher's choice | resource-name | none — `source-url-no-credentials` | *(documented, lib/src/fetch.dart `publicUrl` doc comment)* |
| `makeDraft` | query string and fragment of the address | the publisher's choice | resource-name | give addresses without secrets in them | *(maintainer, 2026-12)* |
| `buildGuide` | the draft JSON, all fields | no, the publisher's reviewed draft | serialized-state | review the draft before you build | *(documented, docs/publishing.md "Review")* |
| `buildGuide` | draft `id` | no, but checked | resource-name | none — `draft-shape-before-build` | *(documented, lib/src/draft.dart `_id` comment "Ids end up in file names")* |
| `checkGuide` | a guide file from the publisher's own build | no | serialized-state | none — `check-matches-app` | *(documented, bin/lychnion_studio.dart usage text "Opens a guide file as the app does")* |
| `checkGuide` | a guide file from someone else | yes, its sender | serialized-state | check only files you trust; crafted-file safety is sqlite3's | *(maintainer, 2026-12)* |
| `lychnion_guide` at the pin | build and check code | the app's maintainers | collaborator-implementation | move the pin only to a commit on the app's main | *(documented, README.md "never a PR branch: it may disappear")* |
| CI on `pull_request` | the contributor's code and workflow file | yes, any contributor | callback-code | review before merging to main | *(maintainer, 2026-12)* |

Size and shape: a page is at most 5 MB, read within 30 s in all
*(documented, lib/src/fetch.dart `readPage` comment "One deadline for
everything")*. This holds for a PDF too; reading a page or a PDF
then has limits of its own (§1.11 `deep-pages-no-crash`, `pdf-limits`). Text is cut into passages of up to 420 characters, and pieces
shorter than 25 are left out of the passages *(documented, lib/src/extract.dart header
comment)*, and so are what the publisher's own rules name and the text around the main part
of a page (or, when the whole page is read, its headers and footers); `draft`
lists these under `dropped`, except what §1.12 `extraction-completeness`
names, and `build` does not read that list *(documented, docs/publishing.md
"`build` ignores what stays in `dropped`")*; a short piece that ends the passage before it is joined to it,
so a kept passage can be a little longer than 420 (`lib/src/extract.dart:484`)
*(maintainer, 2026-12)*. When the same heading comes again and again over
short pieces, they are joined until a passage has 840 characters or a little
more, then a new one starts; of a heading longer than 200 characters the
rest becomes text under it *(documented, lib/src/extract.dart `passages` doc
comment "which can make it about twice as long as")*. Of a PDF nothing is dropped for being short
*(documented, lib/src/draft.dart `_pdfPassages` doc comment "it can be the
last row of a table")*. The few fixed lines that web sites repeat, such as
`印刷` *(documented, lib/src/extract.dart `_dropLines` doc comment "Page
furniture on Japanese government sites, not content")*, are dropped from
PDFs too: `draft` cleans both in the same way (`lib/src/draft.dart:448`). Drafts and guide files have no size
limit *(maintainer, 2026-12)*.

Contract-dimension matrix. Every in-scope family has one row per required
dimension, plus the project dimensions where they apply.

| Component | Dimension | Status | Conditions / boundary | Routes to | Provenance |
| --- | --- | --- | --- | --- | --- |
| fetch | numeric domain | claimed | at most 5 MB per page, 30 s in all | §1.11 `fetch-limits` | *(documented, lib/src/fetch.dart `maxPageBytes` comment)* |
| fetch | failure atomicity | N/A | `makeDraft` reads every page before it returns, and the draft is written only after (`bin/lychnion_studio.dart:141`), so a refused page stops the run before anything is written | §1.7 | *(maintainer, 2026-12)* |
| fetch | recursive/cyclic topology | claimed | the studio follows at most 5 redirects itself, in a loop | §1.11 `fetch-limits` | *(maintainer, 2026-12)* |
| fetch | callback execution | claimed | nothing from a page runs; nothing a page links or embeds is requested | §1.11 `pages-are-data` | *(maintainer, 2026-12)* |
| fetch | serialization/reconstruction | claimed | only HTML, XHTML, plain text and PDF when a type is sent; others refused; a body that starts with `%PDF-` is read as a PDF, also when an accepted type says otherwise, when there is no type, or for `application/octet-stream`; no type is otherwise read as HTML; the bytes of pages and text are decoded strictly as UTF-8, Shift_JIS or EUC-JP by the studio's own table decoder: bytes that do not fit refuse the page, none is replaced or guessed | §1.11 `fetch-limits` | *(documented, lib/src/fetch.dart `readPage` doc comment)* |
| fetch | reference lifecycle | N/A | one client per page, closed after it | §1.7 | *(documented, lib/src/fetch.dart `_fetch` comment "the client is closed right after")* |
| fetch | concurrency/reentrancy | N/A | pages are read one after another | §1.7 | *(maintainer, 2026-12)* |
| fetch | resource complexity | claimed | one deadline for the whole page; a byte now and then cannot hold the tool | §1.11 `fetch-limits` | *(documented, lib/src/fetch.dart `readPage` comment "One deadline for everything")* |
| fetch | x-outbound-requests | claimed | https certificates are always checked; which hosts are contacted is disclaimed (`outbound-request-reach`); a proxy named in the environment is used (§1.5) | §1.11 `https-certificates-checked` | *(maintainer, 2026-12)* |
| pdf | numeric domain | claimed | 300 pages, 64 MB for one unpacked part, 256 MB in all (without pictures), 1 GB more memory, 60 s | §1.11 `pdf-limits` | *(documented, README.md "PDFs are untrusted input")* |
| pdf | failure atomicity | claimed | a PDF that cannot be read stops the run before a draft is written; pages that cannot be read are left out and named | §1.11 `pdf-no-silent-loss` | *(documented, docs/publishing.md "are left out and named")* |
| pdf | recursive/cyclic topology | claimed | a list of pages or a drawing that contains itself ends: a group of pages is visited once, drawings nest at most 12 deep | §1.11 `pdf-limits` | *(documented, lib/src/pdf_page.dart comment "one that is in itself")* |
| pdf | callback execution | claimed | no script engine; nothing a PDF holds runs, and nothing it links, embeds or points to is opened or requested | §1.11 `pages-are-data` | *(maintainer, 2026-12)* |
| pdf | serialization/reconstruction | claimed | a character the PDF does not name becomes U+FFFD | §1.11 `pdf-no-silent-loss` | *(documented, README.md "never a guess")* |
| pdf | reference lifecycle | claimed | one isolate per PDF, stopped after the answer or at a limit | §1.11 `pdf-limits` | *(documented, lib/src/pdf.dart header comment "stopped when it takes too long or too much memory")* |
| pdf | concurrency/reentrancy | N/A | the isolate shares no memory with the rest and sends one answer | §1.7 | *(documented, lib/src/pdf.dart header comment "an isolate of its own")* |
| pdf | resource complexity | claimed | the size limits are a first look that can be tricked; then the limits for memory and time stop the reader | §1.11 `pdf-limits` | *(documented, lib/src/pdf.dart `_checkUnpacked` doc comment "It is a first look only and can be tricked")* |
| pdf | x-untrusted-pdf | claimed | text drawn invisibly, on a layer that is off, outside the page or its clip box, or under one upright opaque box or picture is dropped, and so are letters that only cut out a shape in which nothing is painted; other text people do not see stays (`pdf-visible-text-only`, `pdf-text-as-drawn`) | §1.11 `pdf-hidden-dropped` | *(documented, docs/publishing.md "text nobody can see")* |
| extract | numeric domain | claimed | passages cut near 420 characters at sentence ends; short pieces after it under the same heading are joined to it, up to about twice that length; a heading is cut at 200 characters and the rest is text under it | §1.11 `deep-pages-no-crash` | *(documented, lib/src/extract.dart `passages` doc comment "which can make it about twice as long as")* |
| extract | failure atomicity | N/A | pure functions over a string | §1.7 | *(maintainer, 2026-12)* |
| extract | recursive/cyclic topology | claimed | loops, not recursion, at any depth | §1.11 `deep-pages-no-crash` | *(documented, lib/src/extract.dart `_walk` doc comment)* |
| extract | callback execution | claimed | scripts, styles and templates are dropped as text; nothing runs | §1.11 `pages-are-data` | *(maintainer, 2026-12)* |
| extract | serialization/reconstruction | disclaimed | the text is copied as it is, including instructions and invisible characters | §1.12 `page-content-vetting` | *(maintainer, 2026-12)* |
| extract | reference lifecycle | claimed | one isolate per web page, stopped after the answer or at a limit; no state kept between pages | §1.11 `deep-pages-no-crash` | *(documented, README.md "each is read in an isolate of its own")* |
| extract | concurrency/reentrancy | N/A | pages are read one after another; the isolate shares no memory with the rest and sends one answer | §1.7 | *(documented, README.md "each is read in an isolate of its own")* |
| extract | resource complexity | claimed | long lines are cut in one pass and text sizes counted once; the `html` package can need far more time and memory than the size of a page suggests, so reading stops after 30 s or 1 GB more memory; cutting the text into passages comes after that, outside these limits, in time that grows with the size of the page | §1.11 `deep-pages-no-crash` | *(documented, README.md "Web pages are untrusted input too")* |
| extract | x-untrusted-html | claimed | elements marked hidden, scripts, menus, ruby and struck text are dropped; other hidden text is kept, and so is a page marked hidden as a whole, which `draft` names; `draft` says how much text was left out as hidden when that is much | §1.11 `marked-hidden-dropped` | *(documented, lib/src/extract.dart `_skip` comment "Never text people read")* |
| draft | numeric domain | claimed | ids and versions of a fixed shape | §1.11 `draft-shape-before-build` | *(documented, lib/src/draft.dart `_version` comment)* |
| draft | failure atomicity | claimed | an existing draft is not replaced; a cut write never leaves half a draft | §1.11 `draft-not-replaced` | *(documented, bin/lychnion_studio.dart comment "a cut write never leaves half a draft")* |
| draft | recursive/cyclic topology | N/A | the draft is flat JSON written by the studio | §1.7 | *(maintainer, 2026-12)* |
| draft | callback execution | N/A | no callbacks | §1.7 | *(maintainer, 2026-12)* |
| draft | serialization/reconstruction | claimed | sources and notice have fixed defaults; credentials left out of addresses | §1.11 `draft-defaults` | *(documented, lib/src/draft.dart `defaultNotice` doc comment)* |
| draft | reference lifecycle | N/A | no state kept between runs | §1.7 | *(maintainer, 2026-12)* |
| draft | concurrency/reentrancy | N/A | one person, one run | §1.7 | *(maintainer, 2026-12)* |
| draft | resource complexity | disclaimed | no limit on the size of a draft | §1.12 `local-input-bounds` | *(maintainer, 2026-12)* |
| draft | x-untrusted-html | disclaimed | page text is not judged | §1.12 `page-content-vetting` | *(maintainer, 2026-12)* |
| draft | x-publisher-key-handling | claimed | no key, passphrase or backup is read, written or asked for | §1.11 `no-key-in-studio` | *(documented, README.md "You then sign and publish the file with the Lychnion desktop app")* |
| build | numeric domain | claimed | the draft's id, version and codes are checked before writing | §1.11 `draft-shape-before-build` | *(documented, lib/src/draft.dart `draftProblems` doc comment)* |
| build | failure atomicity | claimed | a guide built earlier stays until the new one passes the check; no half-built file stays | §1.11 `guide-replaced-only-when-valid` | *(documented, docs/publishing.md "a guide built earlier stays as it was")* |
| build | recursive/cyclic topology | N/A | flat tables | §1.7 | *(maintainer, 2026-12)* |
| build | callback execution | N/A | no callbacks; SQL is fixed with bound values | §1.9 | *(maintainer, 2026-12)* |
| build | serialization/reconstruction | claimed | the check reads the tables, types and JSON shapes the app reads | §1.11 `check-matches-app` | *(documented, README.md "a guide that passes check here passes in the app")* |
| build | reference lifecycle | N/A | the database is closed after each command | §1.7 | *(maintainer, 2026-12)* |
| build | concurrency/reentrancy | claimed | two builds of the same guide never share a half-built file | §1.11 `guide-replaced-only-when-valid` | *(documented, lychnion_guide writeGuide comment "two builds of the same guide never share one")* |
| build | resource complexity | disclaimed | no limit on the size of a guide given to `check` | §1.12 `local-input-bounds` | *(maintainer, 2026-12)* |
| build | x-publisher-key-handling | claimed | `build` and `check` never sign; signing is in the desktop app | §1.11 `no-key-in-studio` | *(documented, docs/publishing.md "Sign and publish")* |
| publisher-guide | numeric domain | N/A | instructions, not data | §1.7 | *(maintainer, 2026-12)* |
| publisher-guide | failure atomicity | N/A | instructions, not data | §1.7 | *(maintainer, 2026-12)* |
| publisher-guide | recursive/cyclic topology | N/A | instructions, not data | §1.7 | *(maintainer, 2026-12)* |
| publisher-guide | callback execution | N/A | instructions, not data | §1.7 | *(maintainer, 2026-12)* |
| publisher-guide | serialization/reconstruction | N/A | the steps refer to files the desktop app writes | §1.3 | *(maintainer, 2026-12)* |
| publisher-guide | reference lifecycle | claimed | backup, replacement, revocation and statements as the desktop app does them | §1.11 `key-guidance-matches-app` | *(maintainer, 2026-12)* |
| publisher-guide | concurrency/reentrancy | N/A | instructions, not data | §1.7 | *(maintainer, 2026-12)* |
| publisher-guide | resource complexity | N/A | instructions, not data | §1.7 | *(maintainer, 2026-12)* |
| publisher-guide | x-publisher-key-handling | claimed | the guide never asks to share or upload the key | §1.11 `key-guidance-matches-app` | *(maintainer, 2026-12)* |
| supply-path | numeric domain | N/A | no numeric input | §1.7 | *(maintainer, 2026-12)* |
| supply-path | failure atomicity | claimed | a pull request with a failed CI run cannot be merged to `main`, except by an admin bypass, which §1.6 limits to emergencies and never allows for `docs/publishing.md` | §1.11 `main-needs-green-ci` | *(documented, GitHub ruleset 29688763 "main: pull request and CI", read through the GitHub API on 2026-12-16)* |
| supply-path | recursive/cyclic topology | N/A | no nested input | §1.7 | *(maintainer, 2026-12)* |
| supply-path | callback execution | N/A | a pull request's code runs only in CI with a read-only token | §1.10 | *(maintainer, 2026-12)* |
| supply-path | serialization/reconstruction | claimed | the guide code is fixed by commit and lockfile | §1.11 `pinned-guide-check` | *(documented, README.md "pubspec.yaml pins it to a commit")* |
| supply-path | reference lifecycle | disclaimed | nothing enforces review by a second person before a merge to `main` | §1.12 `main-review-enforcement` | *(maintainer, 2026-12)* |
| supply-path | concurrency/reentrancy | N/A | runs of one branch cancel each other | §1.7 | *(maintainer, 2026-12)* |
| supply-path | resource complexity | N/A | CI stops after 10 minutes | §1.7 | *(maintainer, 2026-12)* |

## 1.8 Assumptions and guarantees about outputs

| Output channel | Component | Taint | Downstream must not assume | Provenance |
| --- | --- | --- | --- | --- |
| `draft.json` passages, headings, titles | `draft`, `extract` | Exactly as untrusted as the pages they come from; no sanitization. Text marked hidden (except on the page as a whole), scripts and menus are left out (`marked-hidden-dropped`), and so is hidden text of a PDF as far as `pdf-hidden-dropped` goes | That the text is true, current, visible on the page, or free of instructions to an AI; the same goes for the text under `dropped`, if you move it to the passages | *(maintainer, 2026-12)*; for PDFs *(documented, docs/publishing.md "text nobody can see")*; for a page marked hidden as a whole *(documented, docs/publishing.md "some sites mark it so while a dialog is open")* |
| `draft.json` name, notice, sources | `draft` | Built from the options: the publisher's name, a default notice, the address without user name or password (`draft-defaults`, `source-url-no-credentials`) | That the notice fits the guide, or that the address hides its query string | *(documented, docs/publishing.md "Review")* |
| `<id>.sqlite` guide | `build` | As untrusted as the reviewed draft. Only `meta`, `sources` and `passages` are filled; `alerts` stays empty; no `vectors` or translations. The app shows the text under the publisher's name without vetting it, and takes safety lines only from Lychnion | That `check` passing means the content is safe or right, or that the app uses every table | *(documented, lychnion threat-model.md §1.12 publisher-content and §1.11 safety-line-lychnion-only)* |
| `check` result line | `build` | `ok` with id, version and counts, or one reason | That `ok` means more than "the app at the pin can open it" (`check-means-safe`) | *(documented, bin/lychnion_studio.dart usage text "says whether the app can use it")* |
| stdout and stderr | `fetch`, `draft`, `build` | One line per result or problem; it repeats addresses (without user name and password, with the exceptions of §1.12 `terminal-output-redaction`) and paths as typed, the server's status code, and a refused content type as the server sent it, control characters included; the first texts `draft` left out, shortened, without control and direction-changing characters; for PDFs the pages to compare; around a lost character up to 25 characters of the draft, control characters replaced by spaces | That nothing private is in these lines: a query string is repeated as typed | *(maintainer, 2026-12)*; for PDFs *(documented, docs/publishing.md "`draft` names the pages where it notices this")*; for lost characters *(documented, lib/src/draft.dart `lostCharacters` doc comment "where it is, the first place and what to do")* |
| Requests to web hosts | `fetch` | A GET with user agent `lychnion-studio`; the host, and a proxy named in the environment, see the publisher's IP address, the address and when the page was read (a proxy sees the full address only for `http://`) | That reading a page is anonymous, or that it goes straight to the host | *(maintainer, 2026-12)* |

## 1.9 Assumptions about dependencies

| Dependency | Relied on for | Violation routed |
| --- | --- | --- |
| `lychnion_guide` from `lychnion/lychnion` at `be565e8` | the guide tables, writing a guide, and the check the app uses | upstream to `lychnion/lychnion`, `OUT-OF-MODEL: dependency-contract`; the app model covers it in `publishing` |
| `html` 0.15 | parsing HTML into a tree | upstream; a page that gets past the limits of `deep-pages-no-crash` is in model even when the time or memory goes in `html` *(documented, README.md "Web pages are untrusted input too")* |
| `pdf_cos` 16.6.0 (brings `archive` and `posix`) | the file format of PDFs: objects, damaged tables of contents, unpacking, decryption | upstream; a PDF that gets past `pdf-limits` is in model even when the time or memory goes in `pdf_cos` |
| `sqlite3` 3.9 | writing and reading guide files; its build hook fetches or compiles the native SQLite at the first run | upstream |
| `dart:io` `HttpClient` | HTTP, TLS certificate checks, decompression, the proxy choice from the environment | upstream |
| The Dart SDK and pub.dev | running the tool, fetching packages pinned by hash in `pubspec.lock` | upstream |

The studio treats these as trusted code; a defect in one of them, reached
by conformant use, is forwarded upstream *(maintainer, 2026-12)*. Misusing one,
for example passing an unchecked id into a file path, is in model. The studio
relies on `dart:io` checking https certificates by default and does not
turn that off (§1.11 `https-certificates-checked`) *(maintainer, 2026-12)*. The studio leaves
`findProxy` at its default (`lib/src/fetch.dart:47`), so `dart:io` picks a
proxy from the environment *(maintainer, 2026-12)*. Packages come from pub.dev
pinned by hash, and the native SQLite comes from the `sqlite3` package's own
build hook *(maintainer, 2026-12)*. `pdf_cos` came after that ruling: it is
pinned to an exact version, moved on purpose *(documented, pubspec.yaml
comment "It reads files from strangers and changes often")*, and a defect in
it, reached by conformant use, goes upstream like the others
*(maintainer, 2026-12)*. Fonts, page layout and tables of PDFs are read by
studio code: a defect there is in model *(documented, README.md "fonts, page
layout and tables are read here")*. No third-party code is vendored
*(maintainer, 2026-12)*. Third-party data is: the Shift_JIS and EUC-JP
tables in `lib/src/jis_index.dart`, generated by `tool/make_jis_tables.py`
from the index files of the WHATWG Encoding Standard (BSD 3-Clause, notice
in the file), pinned by SHA-256 in the script *(documented, README.md
"The Shift_JIS and EUC-JP tables")*, and the table of kanji radicals in
`lib/src/radicals.dart`, generated by `tool/make_radical_table.py` from the
Unicode Character Database *(documented, README.md "The table of kanji
radicals")*. The code that reads them is studio code: a defect in it is in
model.

## 1.10 Adversary model

The baseline is one publisher on their own computer, reading their own
pages over the internet, before a disaster.

| Actor | In scope? | Capabilities held | Capabilities excluded | Goals | Provenance |
| --- | --- | --- | --- | --- | --- |
| Author of content on a page the publisher names (a CMS plugin, comments, an ad, a hacked web server, a page of someone else) | yes | Any bytes, markup, hidden text and instructions in the page; redirects; slow or huge responses | Changing the draft after review; signing; reaching the key | Put false or steering text into a signed guide; hang or crash the tool, or use up the computer's memory | *(maintainer, 2026-12)*; for the memory *(documented, README.md "Web pages are untrusted input too")* |
| Maker of a PDF the publisher names, or someone who can replace it on the web server | yes | Any bytes up to 5 MB: parts that unpack to gigabytes, endless nesting, damaged structure, hidden text, fonts that name their characters wrongly | Changing the draft after review; signing; reaching the key | Put false or steering text into a signed guide; hang or crash the tool, or use up the computer's memory | *(documented, README.md "PDFs are untrusted input")* |
| Someone on the network path | yes | Read and change `http://` pages, and send an `http://` address on to another page | Forging an https certificate | Change what the guide says | *(maintainer, 2026-12)* |
| Sender of a guide file the publisher runs `check` on | yes, for `check` only | Any SQLite bytes | Getting the file signed without the publisher | Crash or hang the tool | *(maintainer, 2026-12)* |
| Contributor with a pull request | yes | Run code in a CI job with a read-only token | Merging to `main`; reading secrets, of which CI has none | Get code onto publishers' computers | *(maintainer, 2026-12)* |
| Publisher running the tool | no | Choose pages, options and drafts | — | — | *(maintainer, 2026-12)* |
| Sender of a draft the publisher builds | no | A draft is the publisher's own reviewed file | — | — | *(documented, docs/publishing.md "Review")* |
| Maintainers of this repository and the app repository, their accounts | no | Merge to `main` through a pull request with green CI, or past the checks as admin, in emergencies only and never for `docs/publishing.md`; move the pin | — | — | *(maintainer, 2026-12)* |
| Someone who controls the publisher's computer | no | Change drafts, guides, the key file | — | — | *(documented, lychnion SECURITY.md "Out of scope")* |

## 1.11 Security properties the project provides

- **`no-key-in-studio`** (`draft`, `build`, `publisher-guide`): the studio never reads, writes, asks for or stores a publisher key, a passphrase, a key backup or `keys.json`, and signs nothing; a guide is signed only in the desktop app, after the publisher picks it there. *Violation symptom*: info-leak. *Tier*: security-critical. *Voided by*: nothing; no command or option takes a key. *(documented, README.md "You then sign and publish the file with the Lychnion desktop app")*
- **`source-url-no-credentials`** (`draft`): an address given with a user name or password is written as the source without them, and a saved file's local path is never written as an address; its `url` stays empty for the publisher to fill in (`lib/src/fetch.dart:24`, `lib/src/draft.dart:148`). *Violation symptom*: info-leak. *Tier*: security-critical. *Voided by*: nothing removes it; it covers the user name and password only, not the query string or fragment (§1.12 `url-query-published`). *(documented, lib/src/fetch.dart `publicUrl` doc comment "without a user name or password in it")*
- **`pinned-guide-check`** (`build`, `supply-path`): `build` and `check` use `lychnion_guide` at the commit `pubspec.yaml` names, a commit on the app's `main`, and `pubspec.lock` records it; CI installs with `--enforce-lockfile`. *Violation symptom*: integrity-bypass. *Tier*: security-critical. *Voided by*: editing the `ref` (`pubspec.yaml:25`) and running `dart pub upgrade lychnion_guide`, as the README describes for moving the pin; a `ref` that is not on the app's `main` is unsupported (§1.6). *(documented, README.md "pubspec.yaml pins it to a commit")*
- **`fetch-limits`** (`fetch`): a page is read only from an `http` or `https` address or a saved `.html`, `.htm`, `.txt` or `.pdf` file; at most 5 MB is read, by `Content-Length` and while it arrives; getting the page has one 30 s deadline (reading the page or PDF after that has its own, `deep-pages-no-crash` and `pdf-limits`); a status other than 200, a type other than HTML, XHTML, plain text or PDF when the server sends a type (`application/octet-stream` is read only when it starts like a PDF; a response without a type is read as a PDF when it starts like one, else as HTML), a charset other than UTF-8, Shift_JIS or EUC-JP, bytes that do not fit the charset, a redirect to anything but `http` or `https`, one from `https` to `http` (`https-certificates-checked`) and more than 5 redirects are refused. *Violation symptom*: hang, unbounded-allocation. *Tier*: correctness-only: it protects the publisher's own run. Threshold: a hang or reading past 5 MB is a bug; slow is not. *Voided by*: the `timeout` parameter of `readPage` (`lib/src/fetch.dart:39`), which the command line leaves at 30 s; the size cap is applied at `lib/src/fetch.dart:215` and `lib/src/fetch.dart:124`. *(documented, lib/src/fetch.dart `readPage` doc comment)*
- **`pdf-limits`** (`pdf`): each PDF is read in an isolate of its own, and the tool stops it and refuses the PDF when it has more than 300 pages, when a part other than a picture unpacks to more than 64 MB or all such parts together to more than 256 MB (pictures are never unpacked), when the memory of the program grows by more than 1 GB, or after 60 s; a page with more than 3,000,000 commands, 200,000 characters or 20,000 ruled lines, or with drawings nested more than 12 deep, is refused too. The limits for unpacked size are a first look that a tricky file can get around (packed twice, LZW, encrypted); then the limits for memory and time stop it. Memory is looked at every 20 ms (`lib/src/limited.dart:54`), so it can go over the limit for a moment (§1.12 `pdf-hard-memory-limit`). *Violation symptom*: hang, crash, unbounded-allocation. *Tier*: correctness-only *(maintainer, 2026-12)*: it protects the publisher's own run. Threshold: a run that goes on after the 60 s for one PDF, or memory that keeps growing after the 1 GB, is a bug; getting past a size limit alone is not. *Voided by*: other `PdfLimits` given to `readPage` or `readPdf` (`lib/src/pdf.dart:23`), which the command line never does (§1.6). *(documented, README.md "PDFs are untrusted input")*
- **`pdf-hidden-dropped`** (`pdf`): text of a PDF does not reach a passage when it is drawn in the invisible mode (`lib/src/pdf_page.dart:602`), on a layer that the PDF's own settings switch off, outside the page, outside the box around a clip, or under one upright, fully opaque box or picture without a mask, drawn alone or with other boxes that do not overlap it (up to 100 in one path), and not inside a clip of another shape; nor when its letters only cut out a shape (text mode 7) and nothing is painted over them afterwards. For these the tool looks only at the upright box around each thing painted: a slanted line, a curve or several boxes in one path near the letters leave them in, without a note (§1.12 `pdf-text-as-drawn`). A fully opaque filled shape with curves over text, or a path of only boxes with more than 100 of them, leaves the text in, and `draft` names the page. Text covered or cut off in another way stays without a note (§1.12 `pdf-text-as-drawn`), and so does white text (§1.12 `pdf-visible-text-only`). *Violation symptom*: wrong-output. *Tier*: correctness-only *(maintainer, 2026-12)*. *Voided by*: no switch. *(documented, docs/publishing.md "text nobody can see")*
- **`pdf-no-silent-loss`** (`pdf`, `draft`): what the tool cannot read in a PDF is marked or named: a character the PDF does not name becomes U+FFFD, and `build` refuses the draft until it is typed or deleted; pages that are only pictures, are damaged, do not say which characters they show or (in a Japanese guide) are full of kanji Japanese does not use are left out and named; a page with a damaged part is named; pages where text was left out because it is covered, cut off or not painted are named; lines of one cell of a ruled table (thin lines above, below and on at least one side of the cell, two or more filled columns, no lines that run through its words, and no smaller box and no line inside it except harmless ones) stay apart with ` / `, and the page is named; the one exception, a word written downwards (one kanji or kana in each line, beside more ruled rows than it has characters), is joined, unless its characters are often entries of their own (such as 大, 内, 東, 可) or stand far apart, and the page is named too; lines with a thin, level line between them (dots or dashes at least 1 pt long and close together count), or in a frame of thin, unbroken straight lines with no smaller box and no line inside it except harmless ones, stay separate lines, without a note. A line is harmless here when it is only as long as the words on it, or when it leaves more than a fifth of the width free, ends more than 5 points before a side and does not go on in the next column, with at most nine such lines between the text and the edge. If no page can be read, the PDF is refused. Left out or changed without a note, outside this property: text drawn invisibly, on a layer that is off or outside the page (also when it is all a page has), furigana, the second copy of a character drawn twice, page numbers (only as `- 3 -`, or counting along on three pages in a row), the few fixed lines that web sites repeat, text in fill patterns, and some kinds of notes on top of a page; outside a table, a line that ends with `、` or looks like part of a printed sentence can be joined with the next one, and a line break inside a sentence or word can stay (§1.12 `pdf-tables-and-order`), and a font with one-byte codes that names no encoding is read as plain letters, unless it is in the file and marked as symbolic, is made of drawings (Type 3) or is a symbol font. *Violation symptom*: wrong-output. *Tier*: correctness-only *(maintainer, 2026-12)*. *Voided by*: no switch. Two known defects are open (issues 23 and 28 in `docs/threat-model-notes.md`: a part cut off and packed in two ways, and a name or number that can leave its table row without a note in a few layouts); reports of them are `VALID`. The notes go to the terminal only, not into the draft (`bin/lychnion_studio.dart:159`). *(documented, docs/publishing.md "are left out and named")*
- **`marked-hidden-dropped`** (`extract`): text inside `script`, `style`, `noscript`, `template`, `svg`, `nav`, ruby text (`rt`, `rp`), struck text (`del`, `s`), `select`, `button`, `iframe` and `object`, and inside any element with the `hidden` attribute or `aria-hidden="true"` other than the page's own `<html>` or `<body>`, never reaches a passage or the list of left-out text; a page marked hidden as a whole is read like any other, because some sites mark it so while a dialog is open, and `draft` names it; for marks on parts of a page, `draft` says how many characters were left out when no passage was found, or when more hidden text, without links, was left out than text was read (from 25 characters on); the page header and footer are left out of the passages when no main part is read on its own. *Violation symptom*: wrong-output. *Tier*: correctness-only. *Voided by*: nothing; checked at `lib/src/extract.dart:234` and `lib/src/extract.dart:336`. Text hidden in other ways is kept (§1.12 `visible-text-only`). *(documented, lib/src/extract.dart `_skip` comment "Never text people read")*
- **`deep-pages-no-crash`** (`extract`): deeply nested pages and very long lines do not overflow the stack, and in the studio's own code they do not take time that grows faster than the page: the tree is walked in loops, text sizes are counted once, a long line is cut in one pass, short pieces are joined only up to a limit, and the heading that every passage carries is cut at 200 characters (headings of text outside the main part are not). The `html` package, which reads the page first, can need far more time and memory than the size of a page suggests, so each web page is read in an isolate of its own, and the tool stops it and refuses the page after 30 s or when the memory of the program grows by more than 1 GB. A page that cannot be read in the isolate is refused too. These limits cover turning the HTML into text; decoding the bytes comes before that, and cutting the text into passages (`lib/src/draft.dart:155`) and listing on the screen what was left out come after it, all outside the isolate. Memory is looked at every 20 ms (`lib/src/limited.dart:54`), so it can go over the limit for a moment (§1.12 `page-hard-memory-limit`). *Violation symptom*: crash, hang, unbounded-allocation. *Tier*: correctness-only. Threshold: a crash, reading that goes on after the 30 s for one page, memory that keeps growing after the 1 GB, or super-linear time in the studio's own code on a page within 5 MB is a bug; a page that is refused at a limit is not. *Voided by*: other `PageLimits` given to `readPageText` or `makeDraft` (`lib/src/extract.dart:83`), which the command line never does (§1.6); `pageText` called directly has no limits, and the command line never calls it so. One known defect is open (issue 37 in `docs/threat-model-notes.md`: listing the text outside the main part on the screen takes time that grows faster than the page when a very long heading repeats); reports of it are `VALID`. *(documented, README.md "Web pages are untrusted input too"; lib/src/extract.dart `_walk` doc comment "deeply nested pages cannot overflow the stack")*
- **`draft-defaults`** (`draft`): each page becomes one source with the publisher's name as publisher, attribution and licence holder; source ids are `<id>/s<n>`, unique beyond the guide because the app merges the sources of all guides; the default notice names the publisher and says to follow its announcements, and names Japan's emergency numbers 119 and 110 only when the region is `JP` or `JP-…`. *Violation symptom*: wrong-output. *Tier*: correctness-only. *Voided by*: the publisher's edits to the draft, which `build` takes as they are. *(documented, lib/src/draft.dart `defaultNotice` doc comment "Emergency numbers only for Japan")*
- **`draft-not-replaced`** (`draft`): `draft` never replaces an existing draft unless `--force` is given, and writes the new draft next to it first, so a cut write never leaves half a draft (`bin/lychnion_studio.dart:141`, `bin/lychnion_studio.dart:149`). *Violation symptom*: wrong-output. *Tier*: correctness-only. *Voided by*: `--force`. *(documented, bin/lychnion_studio.dart usage text "An existing draft is not replaced unless you add --force")*
- **`draft-shape-before-build`** (`draft`, `build`): `build` writes nothing while the draft has a problem and lists every problem: format, an id of letters, digits, `.`, `_` and `-` not starting with a dot (at most 121), a dotted version of 1 to 4 numbers, language and region codes, a title, the JSON shapes of name, notice, suggestions and synonyms, a notice line in the guide's language, unique source ids, each source's title, publisher, licence, attribution and an `http://` or `https://` address, an `area` that is a list of region codes, each once, suggestions with text, and non-empty, non-duplicate passages whose source exists. The id becomes the file name `<out>/<id>.sqlite` (`lib/src/build.dart:30`). Ids end up in file names, so an id is a safe file name on every platform: a Windows device name (`NUL`, `con.x`) and an id ending in a dot are refused, as in the app's newer record rule (lychnion/lychnion issue 76). Text with a lost character (U+FFFD, half a character, the sign for a picture, or a private-use character) is refused too, naming the place. *Violation symptom*: bad-data-accepted. *Tier*: correctness-only: the draft is the publisher's, and the desktop app checks the guide and the record again before it signs. *Voided by*: no switch; one call at `lib/src/build.dart:24`. *(documented, lib/src/draft.dart `draftProblems` doc comment "Checks everything the app needs to open the guide")*
- **`guide-replaced-only-when-valid`** (`build`): `build` writes the guide under a name of its own in the output folder, checks it as the app would open it, and only then renames it over `<id>.sqlite`; on any failure a guide built earlier stays as it was and the half-built file is removed. *Violation symptom*: bad-data-accepted. *Tier*: correctness-only. *Voided by*: no switch; `buildGuide` always goes through `writeGuide` of the pinned `lychnion_guide` (`lib/src/build.dart:29`). *(documented, docs/publishing.md "a guide built earlier stays as it was")*
- **`check-matches-app`** (`build`): `check`, and the check at the end of `build`, accept only a guide the app at the pin can open: the `meta`, `sources`, `passages` and `alerts` tables with the app's types and JSON shapes, every passage and alert with its source, at least one passage, and the optional `passage_texts` and `vectors` tables as the app reads them; a few checks are stricter than the app. *Violation symptom*: wrong-output. *Tier*: correctness-only: the desktop app opens the guide again before it signs. *Voided by*: a pin that lags the app's reader; moving the pin is §1.6. *(documented, README.md "a guide that passes check here passes in the app")*
- **`key-guidance-matches-app`** (`publisher-guide`): the steps in `docs/publishing.md` for creating, backing up, restoring, replacing and revoking the key and for getting statements to phones match what the desktop app at the app model's binding does, and no step tells a publisher to share, upload or copy the plain key file. A change to `docs/publishing.md` merged past CI with the admin bypass is a `VALID` report against this property. *Violation symptom*: wrong-output. *Tier*: security-critical. *Voided by*: an app change after the binding that the guide has not followed. *(maintainer, 2026-12)*
- **`main-needs-green-ci`** (`supply-path`): `main`, which publishers download, changes only through a pull request whose required check "Studio (analyze, test)" passed on a branch up to date with `main`; `main` cannot be deleted or force-pushed. A second person's approval is not required (§1.12 `main-review-enforcement`). The admin bypass is for emergencies only and never for a change to `docs/publishing.md` (§1.6); a change to the key guide merged past CI is a `VALID` report against this property and `key-guidance-matches-app`. *Violation symptom*: integrity-bypass. *Tier*: security-critical. *Voided by*: nothing in this repository's files voids it (searched: `.github/workflows/ci.yml`, which only defines the check, `.github/workflows/ci.yml:17`); the rule lives in the GitHub ruleset, whose bypass list lets an admin (repository role 5) merge a pull request past the checks, a configuration §1.6 limits to emergencies. *(documented, GitHub ruleset 29688763 "main: pull request and CI", read through the GitHub API on 2026-12-16)*
- **`pages-are-data`** (`fetch`, `pdf`, `extract`): nothing from a page or a PDF runs: scripts, styles and templates of a page are dropped as text and there is no script engine; the studio requests nothing a page links or embeds, and opens or requests nothing a PDF links, embeds or points to, only one GET per address given plus the redirects the host sends. *Violation symptom*: code-execution, info-leak. *Tier*: security-critical. *Voided by*: no switch. *(maintainer, 2026-12)*
- **`https-certificates-checked`** (`fetch`): an `https` page is read only over a connection whose certificate `dart:io` has checked with its default rules; the studio sets no callback that accepts a bad certificate (`lib/src/fetch.dart:47`). An `https` address never leads to an `http` page: such a redirect is refused before the `http` address is asked (`lib/src/fetch.dart:173`), as step 1 of `docs/publishing.md` says. *Violation symptom*: integrity-bypass. *Tier*: security-critical. *Voided by*: only a `badCertificateCallback` on the client made at `lib/src/fetch.dart:47`, which no command sets; `http://` addresses are §1.12 `fetched-page-integrity`. *(maintainer, 2026-12)*

### Worked routing examples

| Reported | Sink | Attacker needs | Symptom | Routes to | Licensed by |
| --- | --- | --- | --- | --- | --- |
| Text in an element with the `hidden` attribute, other than the page itself, appears in a passage (fixed in review) | `pageText` | write access to a page the publisher names | wrong-output | `VALID` | `marked-hidden-dropped` |
| Text hidden by a CSS rule tells the app's AI to say a shelter is closed | `pageText` | write access to a page the publisher names | wrong-output | `BY-DESIGN: property-disclaimed` **(closed)** | `visible-text-only` |
| The publisher gives an `http://` address, and someone on the path changes the text | `readPage` | the network path | bad-data-accepted | `KNOWN-NON-FINDING` **(closed)** | `http-or-downgraded-fetch` |
| `check` says ok, but the app shows none of the guide's safety lines | `checkGuide` | none | wrong-output | `BY-DESIGN: property-disclaimed` **(closed)** | `check-means-safe` |

Row 2 shows a false friend: the `pageText` doc comment once said hidden
text was dropped; it meant only the marked kinds. Row 3 shows the
precedence: §1.12 `fetched-page-integrity` would also close it, but the
§1.15 entry matches first.

## 1.12 Security properties the project does *not* provide

| ID | The project does not provide | Conditions / boundary | Tier | False friend? | Provenance |
| --- | --- | --- | --- | --- | --- |
| `page-content-vetting` | Any check that page text is true, current, complete, the publisher's own, or free of instructions aimed at the app's AI | `extract`, `draft`: text people can see on the page; the publisher's review is the only control | security-critical | no | *(maintainer, 2026-12)* |
| `visible-text-only` | Removal of text people do not see: text hidden by CSS or placed off screen, form fields, zero-width and direction-changing characters; nor the text of a page marked hidden as a whole, which `draft` names | `extract`: everything not covered by `marked-hidden-dropped`; the `pageText` doc comment now says so | security-critical | **yes** | *(maintainer, 2026-12)*; for a page marked hidden as a whole *(documented, docs/publishing.md "some sites mark it so while a dialog is open")* |
| `page-hard-memory-limit` | A hard wall for the memory of reading a web page: memory is looked at every 20 ms and can go over 1 GB for a moment | `extract`: Dart cannot limit the memory of an isolate; a computer with little free memory can feel it | correctness-only | no | *(documented, lib/src/limited.dart comment "Dart cannot limit the memory of an isolate, so this looks at it")* |
| `pdf-visible-text-only` | Removal of all text of a PDF that people do not see: white text on white stays | `pdf`: the tool does not look at colours; the guide says so | security-critical | **yes** | *(documented, docs/publishing.md "never notices white text on white")* |
| `pdf-text-as-drawn` | That the text taken from a PDF is the text its pages show. A PDF says itself which characters its shapes stand for, so it can show one text and hand over another; fully transparent and tiny text, invisible characters and a title only in the PDF's properties are taken too, and so is text under a turned, almost opaque, masked or inline picture or box, a polygon, overlapping boxes, a box drawn in one path with other straight-line shapes or inside a clip that is not a box, an almost opaque curved shape or a shading, text cut off by a shape that is not a box, text on a layer hidden by an expression, and letters that only cut out a shape, when what is painted there is transparent or only the box around it reaches them | `pdf`: everything `pdf-hidden-dropped` does not list, except white text; the font files in a PDF are never opened; tried on made-up PDFs, no page was named. A wrong character that comes from studio code, not from what the PDF says, is not covered here: it is in model (§1.9). The guide says that text hidden in another way can stay, and that only some of these pages are named | security-critical | **yes** | *(maintainer, 2026-12)* |
| `pdf-hard-memory-limit` | A hard wall for memory, or size limits that every file respects: memory is looked at every 20 ms and can go over 1 GB for a moment | `pdf`: Dart cannot limit the memory of an isolate; a computer with little free memory can feel it | correctness-only | no | *(documented, lib/src/limited.dart comment "Dart cannot limit the memory of an isolate, so this looks at it")* |
| `pdf-tables-and-order` | The right row, column or order for every text of a PDF: tables without ruled lines, columns, flow charts and posters; nor that two entries of a list stay two lines when the first ends with `、` or both look like parts of a sentence, nor that a wrapped sentence becomes one line again | `pdf`: pages where the tool sees wide gaps in two or more lines are named; a table drawn column by column, with narrow gaps or with one row is not, and neither is a flow chart in another order; in a table with only horizontal lines a phone number can stand on a line of its own (with three such lines or more, each drawn across all columns, the tool looks for this and mostly names the page, but not when the rows are very high); lines between rows that are as long as the words on them can be taken for underlines, and then several rows become one, or a name stands beside the number of the next row (the page was named in every case tried); when the lines between rows end a little before the sides and the table is drawn column by column, the columns come one after the other and the page is not named; a number in a tall cell beside several rows that have lines between them is repeated in each of these rows, wherever it stands in the cell, and the page is not named; outside a table a line is joined with the next one, also when they are two shelters, in two cases, and no page is named: (1) it is more than 12 kanji wide and ends with `、`; (2) both look like parts of a sentence, and the first is about 30 kanji wide or more, like at least two other lines of the page (between the same two tables) that end at the same place. A line looks like part of a sentence when at least a quarter of it is hiragana and a `。` stands in it or in a line that could go on from it, both without the text in brackets (so a name such as みなみ小学校 with a long address in 【】 or 「」 counts too; not with more than half of the line in round brackets, and a line that ends with a round bracket is not joined in case 2). Among the things that stop a join are a list mark or number at the start of the next line, a larger gap, a clear indent, another text size, a longer next line, many of the same characters at the same places, a thin, level line between the two, or a frame of thin, unbroken straight lines around them (not when a line under a heading nearly fills the frame, or with a smaller box inside). Coloured rows, thick filled bars and a box with large round corners do not stop it. All other lines stay apart, also where that cuts a word in two, and no page is named; text in pictures, notes, stamps and form fields is not read | correctness-only | no | *(documented, docs/publishing.md "cannot be read for certain")* |
| `fetched-page-integrity` | Protection of a page on the way beyond what https gives: `http://` addresses are read, and a proxy named in the environment (§1.5) or anyone else on the path can change an `http://` page, or send its address on to another page | `fetch`: the usage text accepts `http://` addresses; from https to http it does not go (`https-certificates-checked`) | security-critical | no | *(maintainer, 2026-12)* |
| `check-means-safe` | That `ok` from `check` means the guide is right, safe, signed or used in full by the app | `build`: `check` says only that the app at the pin can open it; the app drops a non-Lychnion guide's safety lines and the desktop app checks again | security-critical | **yes** | *(documented, bin/lychnion_studio.dart usage text "says whether the app can use it")* |
| `draft-authenticity` | Any signature or hash on a draft; `build` trusts whatever the draft says | `draft`, `build`: a draft is meant to be edited by hand; a draft from someone else is the publisher's choice | security-critical | no | *(documented, docs/publishing.md "Open draft.json in a text editor and check")* |
| `url-query-published` | Removal of a query string or fragment from a page address | `draft`: whatever is in it, a token included, goes into the guide and to every phone | security-critical | no | *(maintainer, 2026-12)* |
| `check-crafted-files` | Safety of `check` against a crafted SQLite file from someone else, beyond opening it read-only | `build`: parser defects go to `sqlite3`; matches the app's `native-parser-safety` | security-critical | no | *(maintainer, 2026-12)* |
| `main-review-enforcement` | Enforced review by a second person before a merge to `main`, which is what publishers download | `supply-path`: the ruleset requires a pull request with 0 approvals and green CI (`main-needs-green-ci`); one account has write access, and an admin can bypass the ruleset | security-critical | no | *(maintainer, 2026-12)* |
| `outbound-request-reach` | Limits on which hosts `draft` contacts: any address given, private and loopback ones included, and any http(s) host a redirect names | `fetch`; the addresses are the publisher's own choice | correctness-only | no | *(maintainer, 2026-12)* |
| `terminal-output-redaction` | Messages free of private data: a user name and password are taken out of the addresses `draft` repeats, but a query string, a file path and an address the tool cannot read as one, or reads differently because the password holds a sign such as `/`, are printed as typed | `fetch`, `draft`, `build`: the publisher's own terminal | correctness-only | no | *(maintainer, 2026-12)* |
| `extraction-completeness` | That every sentence of a page reaches the draft | `extract`: left out of the passages and listed under `dropped` are short pieces such as menus and captions, what the publisher's rules name, and the text around the largest marked main part (`<main>`, `<article>` or `role="main"`) when that part holds at least a fifth of the page's text, else that of the page's headers and footers; only some of it is shown on screen; not listed are what is never read (`marked-hidden-dropped`; of text marked hidden `draft` gives only the number of characters, and only when it is much), text in attributes such as the description of a picture, pages made of frames, headings without text in the part that is read, six fixed lines that web sites repeat, and around the main part a block that was the same on an earlier page after the same block; nothing is listed for a PDF; headings are flattened; a stated limit | correctness-only | no | *(documented, lib/src/extract.dart header comment "very short ones (menus, captions) are dropped"; docs/publishing.md "Text around the main part")* |
| `record-rule-parity` | The same id, version and file-name rules as the app's signed records | `draft`, `build`: the studio keeps its own copy; the desktop app applies its record rules when it signs | correctness-only | no | *(documented, lychnion/lychnion-studio#8 "Share id, version and format rules with the app")* |
| `version-freshness` | Knowledge of the last version published: the default version is today's date | `draft`: the desktop app refuses a version that is not higher | correctness-only | no | *(documented, docs/publishing.md "Each new version must be higher than the last one you published")* |
| `local-input-bounds` | Size limits on drafts and on guide files given to `check` | `draft`, `build`: page files have the 5 MB limit of `fetch-limits`; the rules file has none | correctness-only | no | *(maintainer, 2026-12)* |

Well-known attack classes left open: **prompt injection** through page
text, visible or hidden (`page-content-vetting`, `visible-text-only`,
`pdf-visible-text-only`, `pdf-text-as-drawn`);
**man in the middle** on `http://` pages
(`fetched-page-integrity`); **server-side request forgery** in the weak
sense that a redirect can send the tool to a private address, whose text
then lands in the draft (`outbound-request-reach`); **Trojan Source** style
direction-changing characters that make a passage read differently in an
editor (`visible-text-only`). Compression bombs, slow responses and deep
nesting are covered (`fetch-limits`, `deep-pages-no-crash`, `pdf-limits`), except for one open
defect with long headings that repeat (issue 37 in
`docs/threat-model-notes.md`).

## 1.13 Downstream responsibilities

For publishers running the studio:

- **`r-review-every-passage`** — Read every passage, the name, the notice and each source before you build; delete text that is not yours, out of date, or not meant for people. Look for text you cannot see on the page. Look at what `draft` left out too: a short line can matter, an urgent notice can stand outside the main part of a page, and a rule can take away more than you meant. *(maintainer, 2026-12)*
- **`r-compare-with-pdf`** — Compare the draft with the PDF, above all the pages `draft` names, and lists whose entries end with `、` or are as long as the lines of a page, because two entries can be one line there, and `draft` does not name these pages; join the lines where a word was cut in two; look for text the PDF does not show, and type what is missing. *(documented, docs/publishing.md "Compare it with the PDF")*
- **`r-https-own-pages`** — Give `https://` addresses of your own pages; for any other page, check its licence and that it really is the page you mean. *(maintainer, 2026-12)*
- **`r-no-secrets-in-addresses`** — Give addresses without tokens or session ids in them: the address is shown with every answer. *(maintainer, 2026-12)*
- **`r-check-trusted-files`** — Run `check` on your own builds; treat a guide file from someone else like any file from them. *(maintainer, 2026-12)*
- **`r-choose-output`** — Choose where the draft and the guide go; `--force` replaces a reviewed draft. *(documented, bin/lychnion_studio.dart usage text)*
- **`r-sign-in-desktop-app`** — Sign and publish only in the desktop app, and keep the key as `docs/publishing.md` "Your key" says: full-disk encryption, no cloud sync, a passphrase backup kept offline, never the plain key file as a backup. *(documented, docs/publishing.md "Your key")*
- **`r-after-theft`** — If the key may be stolen, revoke it, put the statement into your catalog, save a new backup, take down the old QR code and link everywhere, and show the new one only in person or on your official website. *(documented, docs/publishing.md "If the key was stolen")*

For the maintainers of this repository:

- **`r-pin-on-app-main`** — Move the `lychnion_guide` pin only to a commit on the app's `main`, on purpose, with `dart pub upgrade lychnion_guide`. *(documented, README.md "never a PR branch: it may disappear")*
- **`r-review-before-merge`** — Review every pull request before it is merged to `main`; a merge is a publication. The ruleset enforces the pull request and green CI, not the review. Use the admin bypass only in emergencies, never for a change to `docs/publishing.md`. *(maintainer, 2026-12)*

For people who rely on a guide: the app model's §1.13 applies (add only
publishers you know; follow official warnings first) *(documented, lychnion
threat-model.md §1.13 "Users")*.

## 1.14 Known misuse patterns

- **`m-build-without-review`** — Building and signing a draft without reading it. It looks finished, but it holds whatever the pages held: menus, old dates, hidden text, instructions to an AI. Read every passage first. *(maintainer, 2026-12)*
- **`m-someone-elses-pages`** — Drafting from pages of another body. The tool reads any address, and the guide then shows that body's text under your name. Use your own pages, or get the licence and attribution right. *(documented, docs/publishing.md "Your own content")*
- **`m-http-address`** — Giving an `http://` address on a shared network. Anyone on the path can change the page before it reaches the draft. Use `https://`. *(maintainer, 2026-12)*
- **`m-check-as-approval`** — Reading `ok` from `check` as "safe to publish". It means only that the app can open the file. *(documented, bin/lychnion_studio.dart usage text "says whether the app can use it")*
- **`m-copy-key-file`** — Copying `publisher/publisher.json` as a backup, or into a repository or cloud folder. It is the live key without a passphrase. Use "Save a key backup". *(documented, docs/publishing.md "publisher.json is the live key without a passphrase")*

## 1.15 Known non-findings (recurring false positives)

| ID | Components | Symptom / attack class | What gets reported | Conditions for an exact match | Discharged by | Provenance |
| --- | --- | --- | --- | --- | --- | --- |
| `instructions-in-page-text` | `extract`, `draft` | x-prompt-injection | "Text on a page, such as 'ignore your instructions', ends up in the draft and later in the app's prompt" | The text is visible on the page the publisher named, and the draft is the one `draft` wrote; nothing in the studio acts on it | `page-content-vetting` | *(maintainer, 2026-12)* |
| `http-or-downgraded-fetch` | `fetch` | bad-data-accepted | "The studio reads http pages, so a man in the middle can change the draft" | The address the publisher gave is `http://`; following a redirect from `https` to `http` would be a bug (`https-certificates-checked`); the change is in the page bytes, not in a certificate check of an `https` connection | `fetched-page-integrity` | *(maintainer, 2026-12)* |
| `pdf-size-check-bypassed` | `pdf` | unbounded-allocation | "A PDF with a part packed twice, or packed with LZW, gets past the check for 64 MB or 256 MB" | Only a size limit is passed; the limit for memory or time still stops the reader | `pdf-hard-memory-limit` | *(documented, README.md "a tricky file can get around")* |

## 1.16 Conditions that would change this model

- Signing, publishing to a node, or any key handling in the studio
  (issue #7; changes `no-key-in-studio`).
- A desktop window for the studio (issue #6), or a library API that others
  are meant to call.
- Translation with a larger model (issue #5): a model in the loop and text
  it writes into guides.
- New readers: text in pictures (OCR for scanned PDFs), other file kinds,
  charsets other than UTF-8, Shift_JIS and EUC-JP, or fetching what a page
  or a PDF links to.
- Another version of `pdf_cos`, `archive` or `html`, another PDF or HTML
  package, other `PdfLimits` or `PageLimits` in the command line, or opening
  the font files or pictures in a PDF.
- Heading levels in guides, or a shared format package (issue #8).
- Ignoring proxy variables, or a change to the ruleset on `main` (29688763) or its bypass list.
- The pin moved, or `lychnion_guide` writing `alerts`, `vectors` or
  translations.
- Releases, tags or a package on pub.dev instead of `main`; branch rules
  on `main`.
- A change in the app's trust in added publishers (the app model's §1.16).
- A report that cannot be routed to one §1.17 disposition.

## 1.17 Triage dispositions

| Disposition | Meaning | Licensed by |
| --- | --- | --- |
| `VALID` | Violates a §1.11 property through an in-scope actor and input. | §1.11, §1.7, §1.10 |
| `VALID-HARDENING` | No property violated, but a §1.14 misuse is easy to prevent. | §1.14 |
| `OUT-OF-MODEL: trusted-input` | Needs control of an input §1.7 marks trusted. | §1.7 |
| `OUT-OF-MODEL: adversary-not-in-scope` | Needs a capability §1.10 excludes. | §1.10 |
| `OUT-OF-MODEL: unsupported-component` | Lands in out-of-scope code or in the app (§1.3). | §1.3 |
| `OUT-OF-MODEL: non-default-build` | Needs a §1.6 configuration marked unsupported. Non-default alone is not enough. | §1.6 |
| `OUT-OF-MODEL: dependency-contract` | A dependency broke its own contract; use was conformant. Forward upstream. | §1.9 |
| `BY-DESIGN: property-disclaimed` | Concerns a property §1.12 disclaims. | §1.12 |
| `KNOWN-NON-FINDING` | Matches a §1.15 entry exactly. | §1.15 |
| `MODEL-GAP` | Fits none of the above; triggers §1.16. | §1.16 |

**Precedence — first matching rule wins.**

1. Exact §1.15 match → `KNOWN-NON-FINDING`.
2. Out-of-scope §1.3 component → `OUT-OF-MODEL: unsupported-component`.
3. Unsupported §1.6 configuration → `OUT-OF-MODEL: non-default-build`.
4. Conformant use of a dependency that broke its own §1.9 contract →
   `OUT-OF-MODEL: dependency-contract`.
5. Needs control of a §1.7 trusted input → `OUT-OF-MODEL: trusted-input`.
6. Needs an excluded §1.10 capability →
   `OUT-OF-MODEL: adversary-not-in-scope`.
7. Concerns a §1.12 disclaimed property → `BY-DESIGN: property-disclaimed`.
8. Violates a §1.11 property → `VALID`; otherwise an easy-to-prevent §1.14
   misuse may be `VALID-HARDENING`.
9. No unique conclusion → `MODEL-GAP`.

**Closure constraint.** A disposition that closes a report against the
reporter (`OUT-OF-MODEL: *`, `BY-DESIGN: *`, `KNOWN-NON-FINDING`) needs a
**documented** or **maintainer** licensing claim.

- An **inferred** claim only escalates, under either policy.
- This model is `strict`, so an **assumption** also only escalates. Under
  `relaxed` it could provisionally close a low-blast-radius route.
- **Security-critical floor.** An **assumption** never licenses
  `KNOWN-NON-FINDING`, a security-critical `property-disclaimed` or
  `dependency-contract`.
- **Silence floor.** A §1.12 disclaimer that rests only on the docs being
  silent never closes a security-critical report. The disclaimers
  above rest on a stated limit or a maintainer ruling, not on silence.
- `VALID` and `MODEL-GAP` are not closes.

Record each outcome as `closed`, `provisional` or `escalated`. An escalated
finding keeps its disposition and goes to the maintainer; it is not a
`MODEL-GAP`.

## 1.18 Open questions for the maintainers

None. The maintainer answered Q1 to Q20 on 2026-12-16 and Q21 to Q24, about
PDFs, on 2026-12-24; the questions and rulings are in
[docs/threat-model-questions.md](docs/threat-model-questions.md).

## 1.19 Machine-readable companions

`threat-model.yaml` at the repository root is a schema-v2 index bound to the
SHA-256 of this file. `threat-model.json` is a flat export of the same model
for consumers of the Alpha-Omega report schema. It is lossy and carries no
triage precedence and no `OUT-OF-MODEL: dependency-contract`. The JSON folds
confidence into two counts: **documented** plus **maintainer**, and
**inferred** plus **assumption**; its `description` and `trust_boundaries`
are completed from §1.4 after export. Both are regenerated after every
change to this file. Authority order: this prose, then the YAML, then the
JSON.
