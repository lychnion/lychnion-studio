# Threat model — Lychnion Studio

## 1.1 Header

- **Project**: Lychnion Studio, the publisher tools for Lychnion (リクニオン),
  an offline safety assistant for Japan. Repository `lychnion/lychnion-studio`.
- **Version binding**: commit `a0760a4` on `main` (committed 2026-11-20; bound 2026-12-16), package
  version `0.1.0`, not tagged. The studio has no releases: publishers clone
  `main` or download it as a ZIP, so a merge to `main` is what reaches them
  *(documented, docs/publishing.md "Make it")*. `main` later gained
  `f6aa71a`, which only bumps the `setup-dart` action in CI. A report
  against a later commit is triaged against the model as it stood at that
  commit, not against HEAD.
- **Date and authors**: 2026-12-16. First draft, written with AI assistance
  for the Lychnion authors. No maintainer has answered a question yet.
- **Generation metadata**: model Claude Opus 5.5 (`claude-opus-5-5`), effort
  low. Skills: Alpha-Omega `threat-model` plugin 1.2.1 at commit `192fd60`
  (`threat-model`, `threat-model-recon`, `threat-model-surface`,
  `threat-model-authoring`, `threat-model-backtest`, `threat-model-sidecar`;
  draft-first, so the interview step became §1.18). Question bank: the
  plugin's bank plus a project-specific question bank (text an AI reads,
  published files, command lines, meta).
- **Reporting cross-reference**: findings against a §1.11 property go to
  GitHub private vulnerability reporting on this repository, which is
  switched on, or to the channels in the app's `SECURITY.md`. This
  repository has no `SECURITY.md` yet *(assumption, Q5)*. Findings that §1.3
  or §1.12 rule out are closed by citing this document.
- **Status**: under maintainer review, 2026-12-16. The draft rests on public
  documents and code; 19 questions in §1.18 wait for answers. An
  **inferred** claim may escalate a report but never close it, and an
  **assumption** closes nothing under the declared policy.
- **Triage policy**: `strict`. An **assumption** escalates like an
  **inferred** claim.
- **Provenance legend**: *(documented, source)* = stated in a named public
  source: this repository's README, `docs/publishing.md`, the command-line
  help, a code comment that states a contract, an issue written by the
  maintainer, or a document of the sibling app repository, cited with its
  path there; *(maintainer, YYYY-MM)* = answered by the maintainer in this
  review, none yet; *(assumption, QN)* = a conservative default the author
  applies until §1.18 question `QN` is answered; *(inferred, QN)* = read
  from code and still open as `QN`.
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
- **Draft confidence** (counts of the tags in this prose, not of YAML entries): 87 documented / 0 maintainer / 21 inferred / 85 assumption.
- **Backtest note**: routed a 45-item corpus in 22 clusters across all 6
  in-model component families, all 8 required contract dimensions and the
  3 project dimensions. 25 items carry a real historical outcome: 17 fixes
  in this repository's git history (the review rounds of PR #1, and PRs #9
  and #10), 4 open items of issues #8 and #11, and 4 related issues of
  `lychnion/lychnion` (#115, #118, #119, #124). 20 are synthesized, mostly
  from the candidate issues in `docs/threat-model-notes.md`.
  Dispositions: 21 `VALID`, 12 `BY-DESIGN: property-disclaimed`, 3
  `KNOWN-NON-FINDING`, 2 `OUT-OF-MODEL: trusted-input`, 2
  `OUT-OF-MODEL: unsupported-component`, 2
  `OUT-OF-MODEL: adversary-not-in-scope`, 1
  `OUT-OF-MODEL: non-default-build`, 2 `MODEL-GAP`, both owned by an
  `unresolved` matrix row (Q4, Q11). All 17 items fixed in this repository
  route `VALID`, so the fail-safe figure is 0. 22 of 45 items (49%) take a
  closing route; 9 close and 13 escalate on an **assumption** or
  **inferred** claim. The one item fixed in the app repository (#119)
  routes to the sibling model. No contradiction with a historical call.
  Routing narrowed the hidden-text claim to `marked-hidden-dropped` and
  added `draft-defaults`, so that items fixed in review do not close.
- **Sibling models**: `lychnion/lychnion`, the app, accepted
  (`threat-model.md` there, bound to `be565e8`): phones, the desktop app,
  its publisher key and signing, `packages/lychnion_guide`. Its §1.1 says
  "Sibling models: none" and its §1.3 puts this repository out of scope;
  this model takes that part. `lychnion/lychnion-data`, Lychnion's own
  guides and its signing key, draft in progress.

Lychnion Studio turns a publisher's own web pages into a guide for the
Lychnion app. It is a pure Dart command line with three commands: `draft`
reads pages (addresses, or saved `.html` and `.txt` files) into an editable
draft, `build` writes the guide file, and `check` opens a guide as the app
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
>    `x-untrusted-html`, `x-publisher-key-handling`) and follow the
>    component's §1.7 matrix row to its claim.
> 3. Check the attacker capability against §1.10. Tell apart the author of
>    a page, someone on the network path, a contributor's pull request and
>    the publisher running the tool: they hold different capabilities.
> 4. Check the component against §1.2 and §1.3. Signing, phones and the
>    app's own checks belong to the app model. Check any option or edited
>    pin against §1.6.
> 5. If the root cause is in a dependency (`lychnion_guide` at the pin,
>    `html`, `sqlite3`, `dart:io`), apply §1.9.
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
implementation, not a supported interface of its own *(assumption, Q1)*.

Callers and trust levels:

- The **publisher** who runs the commands is trusted on their own computer.
  The addresses, files, options and drafts they give are their choice
  *(assumption, Q2)*.
- The **content of the web pages** they name is not trusted: it may hold
  text the publisher did not mean to publish, hidden text, or instructions
  aimed at the app's AI *(assumption, Q8)*.
- **People who read the guide in the app** are the ones a bad guide harms.
  What the app does with a guide is the app model's contract *(documented,
  lychnion threat-model.md §1.12 publisher-content)*.
- The **maintainers** of this repository and of the app repository decide
  what code reaches publishers *(assumption, Q15)*.

| Component family | Representative entry point | Touches outside the process? | In model? | Provenance |
| --- | --- | --- | --- | --- |
| `fetch`: reading a page from an http(s) address or a saved file | `readPage` | network, file system | in | *(assumption, Q1)* |
| `extract`: HTML to lines, lines to passages | `pageText`, `passages` | no | in | *(assumption, Q1)* |
| `draft`: the draft, its defaults and its checks; the `draft` command | `makeDraft`, `draftProblems` | file system | in | *(assumption, Q1)* |
| `build`: `build` and `check`, through `lychnion_guide` at the pin | `buildGuide`, `checkGuide` | file system | in | *(assumption, Q1)* |
| `publisher-guide`: `docs/publishing.md`, the steps for keys, backups, replacement, revocation and statements | "Your key" | no | in | *(assumption, Q1)* |
| `supply-path`: what reaches publishers: `main`, the pin, `pubspec.lock`, CI, Dependabot | `pubspec.yaml`, `.github/workflows/ci.yml` | network | in | *(assumption, Q1)* |
| `test/`, `.serena/`, `.claude/` | tests and editor settings | varies | out (§1.3) | *(assumption, Q1)* |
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
- **`test/`, `.serena/` and `.claude/`** are not run by publishers; the
  tests use only loopback servers they start themselves *(assumption, Q1)*.
- **Plans that are not built.** Translation with a larger model, a desktop
  window and publishing to a node are listed as not built yet
  *(documented, docs/publishing.md "Not yet")*, as are the open enhancement
  issues #2 to #7. The licence checks planned in the app's
  docs/distribution.md "Publishing your own packages" are not built either
  *(assumption, Q6)*. This model describes the code at the bound commit.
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
  W -->|HTML or text, http or https| S
  S -->|draft.json| O
  O -->|reviewed draft| B[lychnion_studio build]
  B -->|id.sqlite, checked| D[Desktop app: sign and publish]
  D -->|signed guide| P[Phones and bases]
  G[lychnion/lychnion<br/>lychnion_guide at the pin] -->|build and check code| B
  M[main of lychnion-studio] -->|clone or ZIP| O
```

Trust transitions:

1. **Page to draft.** Bytes from a web host or a saved file become passages
   in `draft.json`. The studio limits size, time and type, keeps only text,
   *(documented, lib/src/fetch.dart `readPage` doc comment)*, and drops
   what is marked hidden *(documented, lib/src/extract.dart `_skip` comment
   "Never text people read")*; it does not judge the text *(assumption, Q8)*.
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
- **Pages**: UTF-8 web pages and text files; other charsets and PDFs are
  refused with a hint to copy the text into a UTF-8 file *(documented,
  README.md section Not yet)*.

No-surprise side-effects inventory. Scanned: `bin/` and `lib/`. The pinned
`lychnion_guide` writes the guide through a `.building` file next to it,
creates the output folder if it is missing, and SQLite may write its own
temporary journal files; `check` only reads *(inferred, Q17)*.

| Effect | Stance | Where | Provenance |
| --- | --- | --- | --- |
| Outbound HTTP(S) | conditional | `draft` only, one GET per address given, plus the redirects the host sends; user agent `lychnion-studio`, no cookies | *(assumption, Q4)* |
| Requests for anything a page links or embeds (images, scripts, styles, frames) | absent | `fetch`, `extract` | *(assumption, Q4)* |
| Running anything from a page (scripts, templates) | absent | `fetch`, `extract`: there is no script engine | *(assumption, Q4)* |
| Files read | present | page files given to `draft`, the draft given to `build`, the guide given to `check` | *(assumption, Q4)* |
| Files written | present | `draft`: the `--out` file, via `<out>.new`; `build`: `<dir>/<id>.sqlite`, via a `.building` file in the same folder | *(assumption, Q4)* |
| Publisher key, passphrase, key backup, `keys.json` | absent | all commands: none is read, written or asked for | *(documented, README.md sign and publish with the Lychnion desktop app)* |
| Child processes | absent | all commands | *(assumption, Q4)* |
| Listening sockets | absent | all commands | *(assumption, Q4)* |
| Environment variables | conditional | `fetch`: `HttpClient` keeps its default proxy choice (`lib/src/fetch.dart:31`), which reads `http_proxy`, `https_proxy` and `no_proxy` (also in capitals) and sends requests through the proxy they name; studio code reads no other variable | *(inferred, Q4)* |
| Telemetry, update checks | absent | studio code; the Dart SDK's own tool settings are the SDK's | *(assumption, Q4)* |
| stdout and stderr | present | one line per result or problem; addresses and paths as given | *(inferred, Q13)* |

Searches behind the absent rows, over the shipped code:
`grep -rn "Process\.\|Platform.environment\|ServerSocket\|HttpServer\|bind(" bin lib`
— 0 hits; `grep -rn "HttpClient\|getUrl" bin lib` — only
`lib/src/fetch.dart`; `grep -rni "publisher.json\|passphrase\|ed25519\|keys.json" bin lib`
— 0 hits.

## 1.6 Build-time and configuration variants

| Variant | Default | Effect on the model | Support stance | Provenance |
| --- | --- | --- | --- | --- |
| `draft --force` | off | Replaces an existing draft | supported | *(documented, bin/lychnion_studio.dart usage text "An existing draft is not replaced unless you add --force")* |
| `--out` of `draft` and `build` | `draft.json`, `build` | The publisher picks where files go | supported | *(documented, bin/lychnion_studio.dart usage text)* |
| `http://` page addresses, and redirects from `https` to `http` | accepted | The page can be changed on the way (§1.12 `fetched-page-integrity`) | supported; review is the control | *(assumption, Q3)* |
| Calling the Dart library with other parameters (`readPage(timeout:)`, `makeDraft(read:)`) | not used by the command line | Other limits, other readers | unsupported | *(assumption, Q1)* |
| `ref` of `lychnion_guide` in `pubspec.yaml` moved to a commit that is not on the app's `main` (a PR branch, a fork) | `be565e8`, on the app's `main` | Other build and check code | unsupported | *(documented, README.md "never a PR branch: it may disappear")* |
| Dart older than 3.12.2 | — | Not tested | unsupported | *(documented, pubspec.yaml environment sdk "^3.12.2")* |

## 1.7 Assumptions about inputs

Inputs reach the studio from four places: the command line, web hosts,
local files, and the pinned app code. The table has one row per
security-relevant operand of the 3 commands, `readPage`, `pageText`,
`makeDraft`, `buildGuide` and `checkGuide`, and the supply path. The
helpers `cleanLines`, `passages`, `draftJson` and `draftProblems` take only
what these rows pass on.

| Entry point | Input operand | Attacker-controllable? | Control kind | Caller must enforce | Provenance |
| --- | --- | --- | --- | --- | --- |
| `draft` command | `PAGE` addresses and file paths | no, the publisher's choice | resource-name | name only pages you mean to publish | *(assumption, Q2)* |
| `draft` command | `--id`, `--publisher`, `--language`, `--region` | no, the publisher's choice | data | none — `draft-shape-before-build` | *(documented, lib/src/draft.dart `_id` comment "Ids end up in file names")* |
| `draft`, `build` commands | `--out`, `--force` | no, the publisher's choice | resource-name | choose where files go | *(documented, bin/lychnion_studio.dart usage text)* |
| `readPage` | response status, `Content-Type`, charset, `Content-Length`, body, timing | yes, the host of the address | data, size, rate | none — `fetch-limits` | *(documented, lib/src/fetch.dart `maxPageBytes` comment "At most this many bytes are read from a page")* |
| `readPage` | redirect target | yes, the host of the address | resource-name | accept any http(s) host the page sends you to | *(assumption, Q11)* |
| `readPage` | bytes on the way over `http://`, or after a redirect to `http://` | yes, anyone on the network path | data | review every passage | *(inferred, Q3)* |
| `readPage` | a saved `.html`, `.htm` or `.txt` file | no, the publisher's choice; its content is as the page was | data, size | none — `fetch-limits` | *(documented, lib/src/fetch.dart `readPage` doc comment)* |
| `pageText` | visible text, headings, title | yes, whoever writes the page | data | review every passage | *(assumption, Q8)* |
| `pageText` | text hidden by CSS, off screen, in form fields, or by invisible characters | yes, whoever writes the page | data | review every passage | *(inferred, Q7)* |
| `pageText` | elements marked `hidden` or `aria-hidden`, scripts, styles, menus, ruby text, struck text | yes | data | none — `marked-hidden-dropped` | *(documented, lib/src/extract.dart `_skip` comment "Never text people read")* |
| `pageText` | nesting depth, number of elements, line length | yes | object-topology, size | none — `deep-pages-no-crash` | *(documented, lib/src/extract.dart `_walk` doc comment "deeply nested pages cannot overflow the stack")* |
| `makeDraft` | the page address written as the source | the publisher's choice | resource-name | none — `source-url-no-credentials` | *(documented, lib/src/draft.dart `_publicUrl` doc comment)* |
| `makeDraft` | query string and fragment of the address | the publisher's choice | resource-name | give addresses without secrets in them | *(assumption, Q12)* |
| `buildGuide` | the draft JSON, all fields | no, the publisher's reviewed draft | serialized-state | review the draft before you build | *(documented, docs/publishing.md "Review")* |
| `buildGuide` | draft `id` | no, but checked | resource-name | none — `draft-shape-before-build` | *(documented, lib/src/draft.dart `_id` comment "Ids end up in file names")* |
| `checkGuide` | a guide file from the publisher's own build | no | serialized-state | none — `check-matches-app` | *(documented, bin/lychnion_studio.dart usage text "Opens a guide file as the app does")* |
| `checkGuide` | a guide file from someone else | yes, its sender | serialized-state | check only files you trust; crafted-file safety is sqlite3's | *(assumption, Q10)* |
| `lychnion_guide` at the pin | build and check code | the app's maintainers | collaborator-implementation | move the pin only to a commit on the app's main | *(documented, README.md "never a PR branch: it may disappear")* |
| CI on `pull_request` | the contributor's code and workflow file | yes, any contributor | callback-code | review before merging to main | *(assumption, Q16)* |

Size and shape: a page is at most 5 MB, read within 30 s in all
*(documented, lib/src/fetch.dart `readPage` comment "One deadline for
everything")*. Text is cut into passages of up to 420 characters, and pieces
shorter than 25 are dropped *(documented, lib/src/extract.dart header
comment)*; a short piece that ends the passage before it is joined to it,
so a kept passage can be a little longer than 420 (`lib/src/extract.dart:288`)
*(inferred, Q9)*. Drafts and guide files have no size
limit *(assumption, Q9)*.

Contract-dimension matrix. Every in-scope family has one row per required
dimension, plus the project dimensions where they apply.

| Component | Dimension | Status | Conditions / boundary | Routes to | Provenance |
| --- | --- | --- | --- | --- | --- |
| fetch | numeric domain | claimed | at most 5 MB per page, 30 s in all | §1.11 `fetch-limits` | *(documented, lib/src/fetch.dart `maxPageBytes` comment)* |
| fetch | failure atomicity | N/A | `makeDraft` reads every page before it returns, and the draft is written only after (`bin/lychnion_studio.dart:97`), so a refused page stops the run before anything is written | §1.7 | *(inferred, Q4)* |
| fetch | recursive/cyclic topology | N/A | redirects are followed by `dart:io` up to its own limit; no recursion of the studio's | §1.9 | *(assumption, Q11)* |
| fetch | callback execution | unresolved | nothing from a page runs; no resource is requested | §1.18 Q4 | *(inferred, Q4)* |
| fetch | serialization/reconstruction | claimed | only HTML, XHTML and plain text in UTF-8 when a type is sent; others refused; no type is read as HTML | §1.11 `fetch-limits` | *(documented, lib/src/fetch.dart `readPage` doc comment)* |
| fetch | reference lifecycle | N/A | one client per page, closed after it | §1.7 | *(documented, lib/src/fetch.dart `_fetch` comment "the client is closed right after")* |
| fetch | concurrency/reentrancy | N/A | pages are read one after another | §1.7 | *(assumption, Q4)* |
| fetch | resource complexity | claimed | one deadline for the whole page; a byte now and then cannot hold the tool | §1.11 `fetch-limits` | *(documented, lib/src/fetch.dart `readPage` comment "One deadline for everything")* |
| fetch | x-outbound-requests | unresolved | which hosts are contacted, through which proxy, and whether https certificates are always checked | §1.18 Q4, Q11 | *(inferred, Q11)* |
| extract | numeric domain | claimed | passages cut near 420 characters at sentence ends; a short closing piece may be joined | §1.11 `deep-pages-no-crash` | *(documented, lib/src/extract.dart header comment)* |
| extract | failure atomicity | N/A | pure functions over a string | §1.7 | *(assumption, Q1)* |
| extract | recursive/cyclic topology | claimed | loops, not recursion, at any depth | §1.11 `deep-pages-no-crash` | *(documented, lib/src/extract.dart `_walk` doc comment)* |
| extract | callback execution | unresolved | scripts are dropped as text; nothing runs | §1.18 Q4 | *(inferred, Q4)* |
| extract | serialization/reconstruction | disclaimed | the text is copied as it is, including instructions and invisible characters | §1.12 `page-content-vetting` | *(assumption, Q8)* |
| extract | reference lifecycle | N/A | no state kept between pages | §1.7 | *(assumption, Q1)* |
| extract | concurrency/reentrancy | N/A | no shared state | §1.7 | *(assumption, Q1)* |
| extract | resource complexity | claimed | long lines are cut in one pass; text sizes counted once | §1.11 `deep-pages-no-crash` | *(documented, lib/src/extract.dart `_pieces` comment "only the window is read")* |
| extract | x-untrusted-html | claimed | elements marked hidden, scripts, menus, ruby and struck text are dropped; other hidden text is kept | §1.11 `marked-hidden-dropped` | *(documented, lib/src/extract.dart `_skip` comment "Never text people read")* |
| draft | numeric domain | claimed | ids and versions of a fixed shape | §1.11 `draft-shape-before-build` | *(documented, lib/src/draft.dart `_version` comment)* |
| draft | failure atomicity | claimed | an existing draft is not replaced; a cut write never leaves half a draft | §1.11 `draft-not-replaced` | *(documented, bin/lychnion_studio.dart comment "a cut write never leaves half a draft")* |
| draft | recursive/cyclic topology | N/A | the draft is flat JSON written by the studio | §1.7 | *(assumption, Q9)* |
| draft | callback execution | N/A | no callbacks | §1.7 | *(assumption, Q1)* |
| draft | serialization/reconstruction | claimed | sources and notice have fixed defaults; credentials left out of addresses | §1.11 `draft-defaults` | *(documented, lib/src/draft.dart `defaultNotice` doc comment)* |
| draft | reference lifecycle | N/A | no state kept between runs | §1.7 | *(assumption, Q1)* |
| draft | concurrency/reentrancy | N/A | one person, one run | §1.7 | *(assumption, Q2)* |
| draft | resource complexity | disclaimed | no limit on the size of a draft | §1.12 `local-input-bounds` | *(assumption, Q9)* |
| draft | x-untrusted-html | disclaimed | page text is not judged | §1.12 `page-content-vetting` | *(assumption, Q8)* |
| draft | x-publisher-key-handling | claimed | no key, passphrase or backup is read, written or asked for | §1.11 `no-key-in-studio` | *(documented, README.md "You then sign and publish the file with the Lychnion desktop app")* |
| build | numeric domain | claimed | the draft's id, version and codes are checked before writing | §1.11 `draft-shape-before-build` | *(documented, lib/src/draft.dart `draftProblems` doc comment)* |
| build | failure atomicity | claimed | a guide built earlier stays until the new one passes the check; no half-built file stays | §1.11 `guide-replaced-only-when-valid` | *(documented, docs/publishing.md "a guide built earlier stays as it was")* |
| build | recursive/cyclic topology | N/A | flat tables | §1.7 | *(assumption, Q1)* |
| build | callback execution | N/A | no callbacks; SQL is fixed with bound values | §1.9 | *(assumption, Q17)* |
| build | serialization/reconstruction | claimed | the check reads the tables, types and JSON shapes the app reads | §1.11 `check-matches-app` | *(documented, README.md "a guide that passes check here passes in the app")* |
| build | reference lifecycle | N/A | the database is closed after each command | §1.7 | *(assumption, Q17)* |
| build | concurrency/reentrancy | claimed | two builds of the same guide never share a half-built file | §1.11 `guide-replaced-only-when-valid` | *(documented, lychnion_guide writeGuide comment "two builds of the same guide never share one")* |
| build | resource complexity | disclaimed | no limit on the size of a guide given to `check` | §1.12 `local-input-bounds` | *(assumption, Q9)* |
| build | x-publisher-key-handling | claimed | `build` and `check` never sign; signing is in the desktop app | §1.11 `no-key-in-studio` | *(documented, docs/publishing.md "Sign and publish")* |
| publisher-guide | numeric domain | N/A | instructions, not data | §1.7 | *(assumption, Q18)* |
| publisher-guide | failure atomicity | N/A | instructions, not data | §1.7 | *(assumption, Q18)* |
| publisher-guide | recursive/cyclic topology | N/A | instructions, not data | §1.7 | *(assumption, Q18)* |
| publisher-guide | callback execution | N/A | instructions, not data | §1.7 | *(assumption, Q18)* |
| publisher-guide | serialization/reconstruction | N/A | the steps refer to files the desktop app writes | §1.3 | *(assumption, Q18)* |
| publisher-guide | reference lifecycle | claimed | backup, replacement, revocation and statements as the desktop app does them | §1.11 `key-guidance-matches-app` | *(assumption, Q18)* |
| publisher-guide | concurrency/reentrancy | N/A | instructions, not data | §1.7 | *(assumption, Q18)* |
| publisher-guide | resource complexity | N/A | instructions, not data | §1.7 | *(assumption, Q18)* |
| publisher-guide | x-publisher-key-handling | claimed | the guide never asks to share or upload the key | §1.11 `key-guidance-matches-app` | *(assumption, Q18)* |
| supply-path | numeric domain | N/A | no numeric input | §1.7 | *(assumption, Q15)* |
| supply-path | failure atomicity | N/A | a failed CI run publishes nothing | §1.7 | *(assumption, Q16)* |
| supply-path | recursive/cyclic topology | N/A | no nested input | §1.7 | *(assumption, Q15)* |
| supply-path | callback execution | N/A | a pull request's code runs only in CI with a read-only token | §1.10 | *(assumption, Q16)* |
| supply-path | serialization/reconstruction | claimed | the guide code is fixed by commit and lockfile | §1.11 `pinned-guide-check` | *(documented, README.md "pubspec.yaml pins it to a commit")* |
| supply-path | reference lifecycle | disclaimed | nothing enforces review before a merge to `main` | §1.12 `main-review-enforcement` | *(inferred, Q15)* |
| supply-path | concurrency/reentrancy | N/A | runs of one branch cancel each other | §1.7 | *(assumption, Q16)* |
| supply-path | resource complexity | N/A | CI stops after 10 minutes | §1.7 | *(assumption, Q16)* |

## 1.8 Assumptions and guarantees about outputs

| Output channel | Component | Taint | Downstream must not assume | Provenance |
| --- | --- | --- | --- | --- |
| `draft.json` passages, headings, titles | `draft`, `extract` | Exactly as untrusted as the pages they come from; no sanitization. Text marked hidden, scripts and menus are left out (`marked-hidden-dropped`) | That the text is true, current, visible on the page, or free of instructions to an AI | *(assumption, Q8)* |
| `draft.json` name, notice, sources | `draft` | Built from the options: the publisher's name, a default notice, the address without user name or password (`draft-defaults`, `source-url-no-credentials`) | That the notice fits the guide, or that the address hides its query string | *(documented, docs/publishing.md "Review")* |
| `<id>.sqlite` guide | `build` | As untrusted as the reviewed draft. Only `meta`, `sources` and `passages` are filled; `alerts` stays empty; no `vectors` or translations. The app shows the text under the publisher's name without vetting it, and takes safety lines only from Lychnion | That `check` passing means the content is safe or right, or that the app uses every table | *(documented, lychnion threat-model.md §1.12 publisher-content and §1.11 safety-line-lychnion-only)* |
| `check` result line | `build` | `ok` with id, version and counts, or one reason | That `ok` means more than "the app at the pin can open it" (`check-means-safe`) | *(documented, bin/lychnion_studio.dart usage text "says whether the app can use it")* |
| stdout and stderr | `fetch`, `draft`, `build` | One line per result or problem; it repeats addresses and paths as typed, and server status codes | That an address with a user name and password is masked in these lines | *(inferred, Q13)* |
| Requests to web hosts | `fetch` | A GET with user agent `lychnion-studio`; the host, and a proxy named in the environment, see the publisher's IP address, the address and when the page was read (a proxy sees the full address only for `http://`) | That reading a page is anonymous, or that it goes straight to the host | *(inferred, Q4)* |

## 1.9 Assumptions about dependencies

| Dependency | Relied on for | Violation routed |
| --- | --- | --- |
| `lychnion_guide` from `lychnion/lychnion` at `be565e8` | the guide tables, writing a guide, and the check the app uses | upstream to `lychnion/lychnion`, `OUT-OF-MODEL: dependency-contract`; the app model covers it in `publishing` |
| `html` 0.15 | parsing HTML into a tree | upstream |
| `sqlite3` 3.9 | writing and reading guide files; its build hook fetches or compiles the native SQLite at the first run | upstream |
| `dart:io` `HttpClient` | HTTP, TLS certificate checks, redirects, decompression, the proxy choice from the environment | upstream |
| The Dart SDK and pub.dev | running the tool, fetching packages pinned by hash in `pubspec.lock` | upstream |

The studio treats these as trusted code; a defect in one of them, reached
by conformant use, is forwarded upstream *(assumption, Q17)*. Misusing one,
for example passing an unchecked id into a file path, is in model. The
studio never turns off certificate checks
(`grep -rn "badCertificateCallback" bin lib` — 0 hits); that `dart:io`
checks them by default is relied on *(inferred, Q11)*. The studio leaves
`findProxy` at its default (`lib/src/fetch.dart:31`), so `dart:io` picks a
proxy from the environment *(inferred, Q4)*. Packages come from pub.dev
pinned by hash, and the native SQLite comes from the `sqlite3` package's own
build hook *(assumption, Q17)*. No third-party code is vendored
*(assumption, Q17)*.

## 1.10 Adversary model

The baseline is one publisher on their own computer, reading their own
pages over the internet, before a disaster.

| Actor | In scope? | Capabilities held | Capabilities excluded | Goals | Provenance |
| --- | --- | --- | --- | --- | --- |
| Author of content on a page the publisher names (a CMS plugin, comments, an ad, a hacked web server, a page of someone else) | yes | Any bytes, markup, hidden text and instructions in the page; redirects; slow or huge responses | Changing the draft after review; signing; reaching the key | Put false or steering text into a signed guide; hang or crash the tool | *(assumption, Q8)* |
| Someone on the network path | yes | Read and change `http://` pages, and pages after a redirect to `http://` | Forging an https certificate | Change what the guide says | *(inferred, Q3)* |
| Sender of a guide file the publisher runs `check` on | yes, for `check` only | Any SQLite bytes | Getting the file signed without the publisher | Crash or hang the tool | *(assumption, Q10)* |
| Contributor with a pull request | yes | Run code in a CI job with a read-only token | Merging to `main`; reading secrets, of which CI has none | Get code onto publishers' computers | *(assumption, Q16)* |
| Publisher running the tool | no | Choose pages, options and drafts | — | — | *(assumption, Q2)* |
| Sender of a draft the publisher builds | no | A draft is the publisher's own reviewed file | — | — | *(documented, docs/publishing.md "Review")* |
| Maintainers of this repository and the app repository, their accounts | no | Merge to `main`, move the pin | — | — | *(assumption, Q15)* |
| Someone who controls the publisher's computer | no | Change drafts, guides, the key file | — | — | *(documented, lychnion SECURITY.md "Out of scope")* |

## 1.11 Security properties the project provides

- **`no-key-in-studio`** (`draft`, `build`, `publisher-guide`): the studio never reads, writes, asks for or stores a publisher key, a passphrase, a key backup or `keys.json`, and signs nothing; a guide is signed only in the desktop app, after the publisher picks it there. *Violation symptom*: info-leak. *Tier*: security-critical. *Voided by*: nothing; the commands have no option for a key, and `grep -rni "publisher.json\|passphrase\|ed25519\|keys.json\|sign(" bin lib` gives 0 hits. *(documented, README.md "You then sign and publish the file with the Lychnion desktop app")*
- **`source-url-no-credentials`** (`draft`): an address given with a user name or password is written as the source without them, and a saved file's local path is never written as an address; its `url` stays empty for the publisher to fill in (`lib/src/draft.dart:53`, `lib/src/draft.dart:91`). *Violation symptom*: info-leak. *Tier*: security-critical. *Voided by*: nothing removes it; it covers the user name and password only, not the query string or fragment (§1.12 `url-query-published`). *(documented, lib/src/draft.dart `_publicUrl` doc comment "without a user name or password in it")*
- **`pinned-guide-check`** (`build`, `supply-path`): `build` and `check` use `lychnion_guide` at the commit `pubspec.yaml` names, a commit on the app's `main`, and `pubspec.lock` records it; CI installs with `--enforce-lockfile`. *Violation symptom*: integrity-bypass. *Tier*: security-critical. *Voided by*: editing the `ref` (`pubspec.yaml:21`) and running `dart pub upgrade lychnion_guide`, as the README describes for moving the pin; a `ref` that is not on the app's `main` is unsupported (§1.6). *(documented, README.md "pubspec.yaml pins it to a commit")*
- **`fetch-limits`** (`fetch`): a page is read only from an `http` or `https` address or a saved `.html`, `.htm` or `.txt` file; at most 5 MB is read, by `Content-Length` and while it arrives; the whole read has one 30 s deadline; a status other than 200, a type other than HTML, XHTML or plain text when the server sends a type (a response without one is read as HTML), a charset other than UTF-8, and a redirect to anything but `http` or `https` are refused. *Violation symptom*: hang, unbounded-allocation. *Tier*: correctness-only: it protects the publisher's own run. Threshold: a hang or reading past 5 MB is a bug; slow is not. *Voided by*: the `timeout` parameter of `readPage` (`lib/src/fetch.dart:26`), which the command line leaves at 30 s; the size cap is applied at `lib/src/fetch.dart:104` and `lib/src/fetch.dart:67`. *(documented, lib/src/fetch.dart `readPage` doc comment)*
- **`marked-hidden-dropped`** (`extract`): text inside `script`, `style`, `noscript`, `template`, `svg`, `nav`, ruby text (`rt`, `rp`), struck text (`del`, `s`), `select`, `button`, `iframe` and `object`, and inside any element with the `hidden` attribute or `aria-hidden="true"`, never reaches a passage; the page header and footer are left out when no main part is marked. *Violation symptom*: wrong-output. *Tier*: correctness-only. *Voided by*: nothing; one check at `lib/src/extract.dart:192`. Text hidden in other ways is kept (§1.12 `visible-text-only`). *(documented, lib/src/extract.dart `_skip` comment "Never text people read")*
- **`deep-pages-no-crash`** (`extract`): deeply nested pages and very long lines do not overflow the stack or take time that grows faster than the page: the tree is walked in loops, text sizes are counted once, and a long line is cut in one pass. *Violation symptom*: crash, hang. *Tier*: correctness-only. Threshold: a crash or super-linear time on a page within 5 MB is a bug. *Voided by*: no switch. *(documented, lib/src/extract.dart `_walk` doc comment "deeply nested pages cannot overflow the stack")*
- **`draft-defaults`** (`draft`): each page becomes one source with the publisher's name as publisher, attribution and licence holder; source ids are `<id>/s<n>`, unique beyond the guide because the app merges the sources of all guides; the default notice names the publisher and says to follow its announcements, and names Japan's emergency numbers 119 and 110 only when the region is `JP` or `JP-…`. *Violation symptom*: wrong-output. *Tier*: correctness-only. *Voided by*: the publisher's edits to the draft, which `build` takes as they are. *(documented, lib/src/draft.dart `defaultNotice` doc comment "Emergency numbers only for Japan")*
- **`draft-not-replaced`** (`draft`): `draft` never replaces an existing draft unless `--force` is given, and writes the new draft next to it first, so a cut write never leaves half a draft (`bin/lychnion_studio.dart:97`, `bin/lychnion_studio.dart:105`). *Violation symptom*: wrong-output. *Tier*: correctness-only. *Voided by*: `--force`. *(documented, bin/lychnion_studio.dart usage text "An existing draft is not replaced unless you add --force")*
- **`draft-shape-before-build`** (`draft`, `build`): `build` writes nothing while the draft has a problem and lists every problem: format, an id of letters, digits, `.`, `_` and `-` not starting with a dot (at most 128), a dotted version of 1 to 4 numbers, language and region codes, a title, the JSON shapes of name, notice, suggestions and synonyms, a notice line in the guide's language, unique source ids, each source's title, publisher, licence, attribution and an `http://` or `https://` address, and non-empty, non-duplicate passages whose source exists. The id becomes the file name `<out>/<id>.sqlite` (`lib/src/build.dart:30`). *Violation symptom*: bad-data-accepted. *Tier*: correctness-only: the draft is the publisher's, and the desktop app checks the guide and the record again before it signs. *Voided by*: no switch; one call at `lib/src/build.dart:24`. *(documented, lib/src/draft.dart `draftProblems` doc comment "Checks everything the app needs to open the guide")*
- **`guide-replaced-only-when-valid`** (`build`): `build` writes the guide under a name of its own in the output folder, checks it as the app would open it, and only then renames it over `<id>.sqlite`; on any failure a guide built earlier stays as it was and the half-built file is removed. *Violation symptom*: bad-data-accepted. *Tier*: correctness-only. *Voided by*: no switch; `buildGuide` always goes through `writeGuide` of the pinned `lychnion_guide` (`lib/src/build.dart:29`). *(documented, docs/publishing.md "a guide built earlier stays as it was")*
- **`check-matches-app`** (`build`): `check`, and the check at the end of `build`, accept only a guide the app at the pin can open: the `meta`, `sources`, `passages` and `alerts` tables with the app's types and JSON shapes, every passage and alert with its source, at least one passage, and the optional `passage_texts` and `vectors` tables as the app reads them; a few checks are stricter than the app. *Violation symptom*: wrong-output. *Tier*: correctness-only: the desktop app opens the guide again before it signs. *Voided by*: a pin that lags the app's reader; moving the pin is §1.6. *(documented, README.md "a guide that passes check here passes in the app")*
- **`key-guidance-matches-app`** (`publisher-guide`): the steps in `docs/publishing.md` for creating, backing up, restoring, replacing and revoking the key and for getting statements to phones match what the desktop app at the app model's binding does, and no step tells a publisher to share, upload or copy the plain key file. *Violation symptom*: wrong-output. *Tier*: correctness-only until ratified. *Voided by*: an app change after the binding that the guide has not followed. *(assumption, Q18)*

### Worked routing examples

| Reported | Sink | Attacker needs | Symptom | Routes to | Licensed by |
| --- | --- | --- | --- | --- | --- |
| Text in an element with the `hidden` attribute appears in a passage (fixed in review) | `pageText` | write access to a page the publisher names | wrong-output | `VALID` | `marked-hidden-dropped` |
| Text hidden by a CSS rule tells the app's AI to say a shelter is closed | `pageText` | write access to a page the publisher names | wrong-output | `BY-DESIGN: property-disclaimed` **(escalated)** | `visible-text-only`, still **inferred** (Q7) |
| An https page redirects to http, and someone on the path changes the text | `readPage` | the network path | bad-data-accepted | `KNOWN-NON-FINDING` **(escalated)** | `http-or-downgraded-fetch`, still **inferred** (Q3) |
| `check` says ok, but the app shows none of the guide's safety lines | `checkGuide` | none | wrong-output | `BY-DESIGN: property-disclaimed` **(closed)** | `check-means-safe` |

Row 2 shows the provenance gate: the route is right, but its disclaimer is
not ratified, so the report goes to the maintainer. Row 3 shows the
precedence: §1.12 `fetched-page-integrity` would also apply, but the
§1.15 entry matches first; both rest on Q3, so it escalates too.

## 1.12 Security properties the project does *not* provide

| ID | The project does not provide | Conditions / boundary | Tier | False friend? | Provenance |
| --- | --- | --- | --- | --- | --- |
| `page-content-vetting` | Any check that page text is true, current, complete, the publisher's own, or free of instructions aimed at the app's AI | `extract`, `draft`: text people can see on the page; the publisher's review is the only control | security-critical | no | *(assumption, Q8)* |
| `visible-text-only` | Removal of text people do not see: text hidden by CSS or placed off screen, form fields, zero-width and direction-changing characters | `extract`: everything not covered by `marked-hidden-dropped`. The `pageText` doc comment says "hidden text"; it means only the marked kinds | security-critical | **yes** | *(inferred, Q7)* |
| `fetched-page-integrity` | Protection of a page on the way beyond what https gives: `http://` addresses are read, and a redirect from https to http is followed | `fetch`: the usage text accepts `http://` addresses; refusing the downgrade redirect is an open enhancement | security-critical | no | *(inferred, Q3)* |
| `check-means-safe` | That `ok` from `check` means the guide is right, safe, signed or used in full by the app | `build`: `check` says only that the app at the pin can open it; the app drops a non-Lychnion guide's safety lines and the desktop app checks again | security-critical | **yes** | *(documented, bin/lychnion_studio.dart usage text "says whether the app can use it")* |
| `draft-authenticity` | Any signature or hash on a draft; `build` trusts whatever the draft says | `draft`, `build`: a draft is meant to be edited by hand; a draft from someone else is the publisher's choice | security-critical | no | *(documented, docs/publishing.md "Open draft.json in a text editor and check")* |
| `url-query-published` | Removal of a query string or fragment from a page address | `draft`: whatever is in it, a token included, goes into the guide and to every phone | security-critical | no | *(assumption, Q12)* |
| `check-crafted-files` | Safety of `check` against a crafted SQLite file from someone else, beyond opening it read-only | `build`: parser defects go to `sqlite3`; matches the app's `native-parser-safety` | security-critical | no | *(assumption, Q10)* |
| `main-review-enforcement` | Enforced review or required checks before a merge to `main`, which is what publishers download | `supply-path`: `main` has no branch protection or ruleset; one account has write access; CI runs but does not gate | security-critical | no | *(inferred, Q15)* |
| `outbound-request-reach` | Limits on which hosts `draft` contacts: any address given, private and loopback ones included, and any http(s) host a redirect names | `fetch`; the addresses are the publisher's own choice | correctness-only | no | *(assumption, Q11)* |
| `terminal-output-redaction` | Masking of addresses in messages: a user name and password typed into an address are printed in error lines | `fetch`, `draft`, `build`: the publisher's own terminal | correctness-only | no | *(inferred, Q13)* |
| `extraction-completeness` | That every sentence of a page reaches the draft | `extract`: short pieces such as menus and captions are dropped; headings are flattened; a stated limit | correctness-only | no | *(documented, lib/src/extract.dart header comment "very short ones (menus, captions) are dropped")* |
| `record-rule-parity` | The same id, version and file-name rules as the app's signed records | `draft`, `build`: the studio keeps its own copy; the desktop app applies its record rules when it signs | correctness-only | no | *(documented, lychnion/lychnion-studio#8 "Share id, version and format rules with the app")* |
| `version-freshness` | Knowledge of the last version published: the default version is today's date | `draft`: the desktop app refuses a version that is not higher | correctness-only | no | *(documented, docs/publishing.md "Each new version must be higher than the last one you published")* |
| `local-input-bounds` | Size limits on drafts and on guide files given to `check` | `draft`, `build`: page files have the 5 MB limit of `fetch-limits` | correctness-only | no | *(assumption, Q9)* |

Well-known attack classes left open: **prompt injection** through page
text, visible or hidden (`page-content-vetting`, `visible-text-only`);
**man in the middle** on `http://` pages and downgrade redirects
(`fetched-page-integrity`); **server-side request forgery** in the weak
sense that a redirect can send the tool to a private address, whose text
then lands in the draft (`outbound-request-reach`); **Trojan Source** style
direction-changing characters that make a passage read differently in an
editor (`visible-text-only`). Compression bombs, slow responses and deep
nesting are covered (`fetch-limits`, `deep-pages-no-crash`).

## 1.13 Downstream responsibilities

For publishers running the studio:

- **`r-review-every-passage`** — Read every passage, the name, the notice and each source before you build; delete text that is not yours, out of date, or not meant for people. Look for text you cannot see on the page. *(assumption, Q8)*
- **`r-https-own-pages`** — Give `https://` addresses of your own pages; for any other page, check its licence and that it really is the page you mean. *(assumption, Q3)*
- **`r-no-secrets-in-addresses`** — Give addresses without tokens or session ids in them: the address is shown with every answer. *(assumption, Q12)*
- **`r-check-trusted-files`** — Run `check` on your own builds; treat a guide file from someone else like any file from them. *(assumption, Q10)*
- **`r-choose-output`** — Choose where the draft and the guide go; `--force` replaces a reviewed draft. *(documented, bin/lychnion_studio.dart usage text)*
- **`r-sign-in-desktop-app`** — Sign and publish only in the desktop app, and keep the key as `docs/publishing.md` "Your key" says: full-disk encryption, no cloud sync, a passphrase backup kept offline, never the plain key file as a backup. *(documented, docs/publishing.md "Your key")*
- **`r-after-theft`** — If the key may be stolen, revoke it, put the statement into your catalog, save a new backup, take down the old QR code and link everywhere, and show the new one only in person or on your official website. *(documented, docs/publishing.md "If the key was stolen")*

For the maintainers of this repository:

- **`r-pin-on-app-main`** — Move the `lychnion_guide` pin only to a commit on the app's `main`, on purpose, with `dart pub upgrade lychnion_guide`. *(documented, README.md "never a PR branch: it may disappear")*
- **`r-review-before-merge`** — Review every pull request before it is merged to `main`; a merge is a publication. *(assumption, Q15)*

For people who rely on a guide: the app model's §1.13 applies (add only
publishers you know; follow official warnings first) *(documented, lychnion
threat-model.md §1.13 "Users")*.

## 1.14 Known misuse patterns

- **`m-build-without-review`** — Building and signing a draft without reading it. It looks finished, but it holds whatever the pages held: menus, old dates, hidden text, instructions to an AI. Read every passage first. *(assumption, Q8)*
- **`m-someone-elses-pages`** — Drafting from pages of another body. The tool reads any address, and the guide then shows that body's text under your name. Use your own pages, or get the licence and attribution right. *(documented, docs/publishing.md "Your own content")*
- **`m-http-address`** — Giving an `http://` address on a shared network. Anyone on the path can change the page before it reaches the draft. Use `https://`. *(assumption, Q3)*
- **`m-check-as-approval`** — Reading `ok` from `check` as "safe to publish". It means only that the app can open the file. *(documented, bin/lychnion_studio.dart usage text "says whether the app can use it")*
- **`m-copy-key-file`** — Copying `publisher/publisher.json` as a backup, or into a repository or cloud folder. It is the live key without a passphrase. Use "Save a key backup". *(documented, docs/publishing.md "publisher.json is the live key without a passphrase")*

## 1.15 Known non-findings (recurring false positives)

| ID | Components | Symptom / attack class | What gets reported | Conditions for an exact match | Discharged by | Provenance |
| --- | --- | --- | --- | --- | --- | --- |
| `instructions-in-page-text` | `extract`, `draft` | x-prompt-injection | "Text on a page, such as 'ignore your instructions', ends up in the draft and later in the app's prompt" | The text is visible on the page the publisher named, and the draft is the one `draft` wrote; nothing in the studio acts on it | `page-content-vetting` | *(assumption, Q8)* |
| `http-or-downgraded-fetch` | `fetch` | bad-data-accepted | "The studio reads http pages, or follows an https to http redirect, so a man in the middle can change the draft" | The page or a redirect target is `http://`; the change is in the page bytes, not in a certificate check of an `https` connection | `fetched-page-integrity` | *(inferred, Q3)* |

## 1.16 Conditions that would change this model

- Signing, publishing to a node, or any key handling in the studio
  (issue #7; changes `no-key-in-studio`).
- A desktop window for the studio (issue #6), or a library API that others
  are meant to call.
- Translation with a larger model (issue #5): a model in the loop and text
  it writes into guides.
- New readers: PDFs (issue #3), Shift_JIS and EUC-JP (issue #2), or
  fetching what a page links to.
- Refusing https to http redirects, or other changes from issue #8.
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
  silent never closes a security-critical report. The documented
  disclaimers above rest on a stated limit: issue #8, the usage text, or
  the draft's editing step.
- `VALID` and `MODEL-GAP` are not closes.

Record each outcome as `closed`, `provisional` or `escalated`. An escalated
finding keeps its disposition and goes to the maintainer; it is not a
`MODEL-GAP`.

## 1.18 Open questions for the maintainers

Wave 1: scope, intended use, configuration, side effects, reporting.

- **Q1** — Scope. We believe one model covers the six families of §1.2; `test/`, `.serena/` and `.claude/` are out; the Dart library under `lib/` is not a supported interface apart from the command line, so calls with other parameters are unsupported (§1.6).
  - Proposed answer: yes to all three.
  - Lands in: §1.2, §1.3, §1.6, and the N/A matrix rows that cite Q1.
- **Q2** — Who is trusted. We believe the person running the studio is trusted on their own computer: the addresses, files, options and drafts they give are their choice, and only the content of the pages is untrusted.
  - Proposed answer: yes; a draft from someone else is the publisher's choice to build.
  - Lands in: §1.2, §1.7 trusted rows, §1.10.
- **Q3** — `http://` addresses. The usage text accepts any http(s) address, and the studio follows a redirect from https to http (issue #8). We believe `http://` is a supported setup, with the publisher's review as the control, and that publishers should prefer `https://` addresses of their own pages.
  - Proposed answer: supported; the integrity gap stays the documented disclaimer `fetched-page-integrity`; refusing the downgrade stays an enhancement.
  - Lands in: §1.6, §1.13 `r-https-own-pages`.
- **Q4** — Side effects. §1.5 lists them: one GET per address plus redirects; no request for anything a page links or embeds; nothing from a page runs; reads and writes only of the files named; no child processes or sockets; no telemetry; pages read one after another. One item is not an absence: `HttpClient` keeps its default proxy choice, so `http_proxy`, `https_proxy` and `no_proxy` decide whether requests go through a proxy.
  - Proposed answer: confirm the list; for the environment, either keep the proxy behaviour and document it as a known side effect, or decide that the studio should ignore proxy variables. The model records it as `conditional` until then.
  - Lands in: §1.5, §1.8 requests row, §1.9, the `callback execution` rows of `fetch` and `extract`, matrix rows citing Q4.
- **Q5** — Reporting. There is no `SECURITY.md` here; private vulnerability reporting is on for this repository.
  - Proposed answer: add a short `SECURITY.md` that names private reporting on this repository and hello@lychnion.com, and links this model; where they differ, the model wins.
  - Lands in: §1.1 reporting line.
- **Q6** — Licence checks. The app's docs/distribution.md "Publishing your own packages" plans licence checks in the studio; the README and `docs/publishing.md` "Not yet" list the other plans (translation, a desktop window, publishing to a node) but not this one.
  - Proposed answer: licence checks are not built and not promised; the source licence is the publisher's to set in the draft.
  - Lands in: §1.3.

Wave 2: what a page can put into a guide.

- **Q7** — Hidden text. Only text marked hidden is dropped; text hidden by CSS, off screen, in form fields, or by zero-width and direction-changing characters is kept. The `pageText` doc comment says "without ... hidden text".
  - Proposed answer: disclaim it as `visible-text-only`, a security-critical false friend, and correct the doc comment; warning about such text in the draft is an enhancement.
  - Lands in: §1.12, §1.7 row.
- **Q8** — Page text is not vetted by the studio. The app model already disclaims vetting of a publisher's guides, steering text included (`publisher-content`). On the studio side, we believe nothing filters page text, the publisher's review is the only control, and the disclaimer is security-critical.
  - Proposed answer: yes; say it in the README or `docs/publishing.md` "Review" (instructions to an AI and text you cannot see), so `page-content-vetting` and `instructions-in-page-text` can close reports.
  - Lands in: §1.2, §1.4, §1.7, §1.8, §1.10, §1.12 `page-content-vetting`, §1.13, §1.14, §1.15 `instructions-in-page-text`.
- **Q9** — Local input sizes. Drafts and guide files given to `build` and `check` have no size limit; page files have 5 MB. A kept passage can be a little longer than 420 characters when a short closing piece is joined to it.
  - Proposed answer: a correctness-only disclaimer `local-input-bounds`; passage length is a target, not a limit.
  - Lands in: §1.7, §1.12, matrix rows citing Q9.
- **Q10** — `check` on someone else's file. We believe `check` is meant for your own builds; for a crafted file from someone else, the only defence is opening it read-only, and parser defects go to `sqlite3` (as the app's `native-parser-safety`, lychnion/lychnion#115).
  - Proposed answer: disclaim it, security-critical; `trusted_schema` and `query_only` settings in `lychnion_guide` are an app-side follow-up of #115.
  - Lands in: §1.7, §1.10, §1.12 `check-crafted-files`, §1.13.

Wave 3: network and outputs.

- **Q11** — Hosts and certificates. `draft` contacts any address given and any http(s) host a redirect names, private and loopback ones included. https certificates are checked by `dart:io`'s default, which the studio never turns off.
  - Proposed answer: the addresses are trusted configuration that is also a URL; disclaim reach as correctness-only `outbound-request-reach`; claim certificate checks as a property of `fetch` that relies on `dart:io` (§1.9).
  - Lands in: §1.7 redirect row, §1.9, §1.12, the `fetch` `x-outbound-requests` row.
- **Q12** — Query strings. A token in an address's query string or fragment is kept and published with every answer; only a user name and password are removed.
  - Proposed answer: disclaim it, security-critical, with the responsibility `r-no-secrets-in-addresses`; stripping known session parameters is not planned.
  - Lands in: §1.7, §1.12 `url-query-published`, §1.13.
- **Q13** — Terminal output. Messages repeat addresses and paths as typed, a user name and password included.
  - Proposed answer: disclaim masking as correctness-only; it is the publisher's own terminal.
  - Lands in: §1.5, §1.8, §1.12 `terminal-output-redaction`.
- **Q14** — Copies of the app's rules. The studio's id rule is a copy of the app's older record rule; the app now also refuses a trailing dot and Windows device names (issue #8 asks to share the rules).
  - Proposed answer: keep `record-rule-parity` disclaimed, correctness-only; a difference that only makes the desktop app refuse a guide is a normal bug.
  - Lands in: §1.12.

Wave 4: supply path, keys and meta.

- **Q15** — `main` is publication. Publishers clone or download `main`; `main` has no branch protection or ruleset, and one account can write.
  - Proposed answer: maintainers are trusted; review before merge is a project rule, not enforced; disclaim enforcement, security-critical; a ruleset requiring CI is a follow-up.
  - Lands in: §1.2, §1.10, §1.12 `main-review-enforcement`, §1.13.
- **Q16** — Pull requests in CI. CI runs on `pull_request` with a read-only token, no secrets and `persist-credentials: false`, and stops after 10 minutes.
  - Proposed answer: a report that needs CI secrets or a merge to `main` needs a capability §1.10 excludes from the contributor, and routes to `OUT-OF-MODEL: adversary-not-in-scope`.
  - Lands in: §1.7, §1.10, supply-path matrix rows.
- **Q17** — Dependencies. A defect in `lychnion_guide` at the pin, `html`, `sqlite3` or `dart:io`, reached by conformant use, goes upstream (the app repository for `lychnion_guide`); the studio's misuse of one is in model. Packages come from pub.dev pinned by hash in `pubspec.lock`; the `sqlite3` build hook fetches or compiles the native library; no code is vendored; Dependabot does not move the git pin. `writeGuide` creates the output folder and a `.building` file; SQLite may write temporary files.
  - Proposed answer: yes to all; such reports are `OUT-OF-MODEL: dependency-contract` here.
  - Lands in: §1.5, §1.9, build matrix rows.
- **Q18** — The key guide. We believe `docs/publishing.md` must match what the desktop app does, and a step that would expose the key or leave phones trusting a revoked key is a bug in this repository.
  - Proposed answer: claim `key-guidance-matches-app`, security-critical once ratified; gaps like issue #11 are bugs against it.
  - Lands in: §1.11, publisher-guide matrix rows.
- **Q19** — Policy and binding. We believe the triage policy is `strict`, the model is re-bound at each merge that touches `lib/`, `bin/`, the pin or `docs/publishing.md`, and at the §1.16 triggers.
  - Proposed answer: yes; the plugin version and commit stay recorded in §1.1.
  - Lands in: §1.1, §1.16.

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
