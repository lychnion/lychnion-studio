# Threat-model notes

Working notes for [threat-model.md](../threat-model.md): how it was made,
and the candidate issues found on the way. The model describes the
contract; this file lists defects and follow-ups. The questions and the
maintainer's rulings are in
[threat-model-questions.md](threat-model-questions.md). The two that break
a claimed property were filed as #17 and #11, both fixed; the rest are
not filed. Issues 23, 28 and 37 break one too and are still open. File and
line numbers are those of commit `297aec6`.

## How the first version was made (2026-12-16)

- Bound on 2026-12-16 to commit `a0760a4` on `main` (committed
  2026-11-20). `f6aa71a` landed after it and only bumps `setup-dart` in
  CI, so no claim changes.
- Alpha-Omega `threat-model` plugin 1.2.1 at commit `192fd60`, full flow:
  recon, surface pass, authoring, backtest, sidecar, interview. The
  interview ran draft-first: the draft asked 19 questions in four waves,
  with proposed answers, and the maintainer answered all of them in one
  batch on 2026-12-16. The model is accepted (policy `strict`, no
  inferred or assumption tag left).
- Before the answers, claims rested on public sources of this repository
  (README, `docs/publishing.md`, the command-line help, contract comments
  in `lib/`), issues #8 and #11, or the app repository's accepted model
  and docs. Where they were silent, the claim was an assumption or
  inferred and only escalated; two review rounds by fresh sub-agents
  caught tags that claimed more than their source said. The answers turned
  every such tag into *(maintainer, 2026-12)*.
- The answers changed three documents in the same pull request, with no
  change in behaviour: `docs/publishing.md` "Review" now says that a page
  may hold text you cannot see and text that steers an AI, and that the
  publisher's review is the only check (Q8); step 1 says pages are read
  through a proxy named in the environment (Q4); the `pageText` doc
  comment no longer suggests all hidden text is dropped (Q7). A short
  `SECURITY.md` was added (Q5).
- New from the answers: the properties `pages-are-data` and
  `https-certificates-checked`; the proxy picked from the environment is a
  deliberate side effect in §1.5, §1.8 and §1.9.
  `key-guidance-matches-app` became security-critical. Two claimed
  properties were not fully kept by the code or docs of that day:
  `draft-shape-before-build` (issue 1 below) and `key-guidance-matches-app`
  (issue 19). Both are fixed since.
- The app model (`lychnion/lychnion`, bound to `be565e8`) is the sibling:
  signing, the desktop app, the publisher key in use, key statements,
  attestations and phones stay there. This model takes the part its §1.3
  left out ("Lychnion Studio"). The `lychnion-data` model is accepted and
  merged (lychnion/lychnion-data#46); nothing here depends on it.
- Three project dimensions were added to the contract matrix:
  `x-outbound-requests` (fetch), `x-untrusted-html` (extract, draft) and
  `x-publisher-key-handling` (draft, build, publisher-guide).
- Checks run: `dart pub get --offline --enforce-lockfile`, `dart analyze`
  and `dart test` (25 tests pass), also after the doc comment edit. The
  command line was run offline on a crafted saved page (see the candidate
  issues). No publisher key was touched. Branch rules were read with
  `gh api`, read-only: at first `main` had no ruleset; since
  2026-12-16 ruleset 29688763 "main: pull request and CI" requires a pull
  request and the check "Studio (analyze, test)", with an admin bypass
  (`main-needs-green-ci`). Private vulnerability reporting, secret
  scanning and push protection are on.
- Validator (`tests/harness/validate_model.py` of the plugin): 90 checks
  passed, with 1 warning that the prose (about 9,700 words) is longer than
  the 7,000-word guideline. The validator does not check the confidence
  counts against the tags. The Dart `file:line` citations and the quoted
  source strings were checked with a separate script: every citation
  points at the line it names.
- Backtest, re-run after the answers: 46 items in 22 clusters, 25 with a
  real history (17 fixes in this repository's history, 4 open items of #8
  and #11, 4 issues of the app repository), 21 synthesized. Every fixed
  item routes `VALID`; 23 close, none escalates, no `MODEL-GAP`. The
  routing table is producer-side and not committed (`.threat-model/` is
  ignored).

## The PDF revision (2026-12-24)

- Bound to `5513e21`, the merge of PR #24 (issue #3: `draft` reads PDFs).
  This was one of the changes listed in §1.16. The whole difference since
  `a0760a4` was looked at: also the Japanese encodings (#2), the id rule
  (#17), lost characters and the key guide (#11). The model already had
  these; only line numbers and small wording changed for them.
- The PDF reader is a family of its own, `pdf`, with three properties
  (`pdf-limits`, `pdf-hidden-dropped`, `pdf-no-silent-loss`), four
  disclaimers and one known non-finding. The rulings of 2026-12-16 are
  unchanged.
- The claims rest on the README ("PDFs are untrusted input"),
  `docs/publishing.md` (step 1, "PDFs") and comments in `lib/src/pdf*.dart`.
  What none of them says became Q21 to Q24. The maintainer accepted all
  four proposed answers on 2026-12-24, so the model is accepted again, with
  no inferred or assumption tag left.
- Tried with small PDFs made for it: white, fully transparent and tiny
  text, zero-width and direction-changing characters, a font table that
  names other characters than the page shows, and a title only in the
  properties all reach the draft, and `draft` names no page (issues 20 and
  21). A part of 3 GB packed twice (a file of 6 KB) was stopped by the
  memory limit after about 2 s. An action with a script did nothing.
- `pdf_cos` 16.6.0: its source imports no `dart:io`, so it cannot open files
  or connections itself. It unpacks through the package `archive`
  4.8.0, whose source can open files by a path its caller gives. `pdf_cos`
  gives it only bytes in memory (`filters/zlib_inflate_io.dart`,
  `builder.dart` and `compactor.dart` were read for this; the rest of
  `archive` was only searched for such calls).
- Checks run: `dart analyze` and `dart test` (87 tests pass) on macOS. The
  validator passes with the same warning about length (about 12,700 words).
  Each file and line number was compared by a script with the line it
  named at `a0760a4`.
- Ruleset 29688763 was read again with `gh api`: not changed since
  2026-12-16.
- Update of 2026-12-25: bound to `fa25f05`, the merge of PR #28, which also
  holds PR #25. Lines of a cell stay apart; a word written downwards is
  joined and named; letters that only cut out a shape are left out and named
  unless something is painted there (only the box around it is looked at);
  rows between thin ruled lines are not joined. Each was tried with small
  PDFs, also at `5513e21` for issue 22. Issue 22 is fixed, issues 26 to 28
  are new, and no question was added. PR #28 made issue 26 rare: its rule was
  read in the code and tried with small PDFs (lists with and without `、`,
  `。`, brackets, thin lines, a frame and coloured rows, and tables with only
  horizontal lines). `dart analyze` is clean and all 93 tests pass on macOS.
- Second update of 2026-12-25: bound to `3405c27`, the merge of PR #29. Its
  rules for lines in table cells, brackets and named pages were read in the
  code and run on small PDFs made for it, before and after. 31 official PDF
  files (28 different ones) gave no lost text. Issues 26 to 28 are rewritten.
  No property is new, and no question was added. All 101 tests pass on macOS.
- Third update of 2026-12-25: bound to `0cda88e`, the merge of PR #30, which
  also holds PR #32. Both were read in full. The table rules were run on the
  same small PDFs as before; redirects and passwords in addresses were tried
  against a local server. Issues 3 and 6 are fixed, issue 28 is rewritten,
  issues 29 to 31 are new. The redirect rule was added to
  `https-certificates-checked`; no property is new, and no question was added.
  The 31 official PDF files lost no text; small boxes in three of them now
  stand in their rows. All 130 tests pass on macOS. Not tried on Windows.
- Fourth update of 2026-12-25: bound to `9eb2df2`, the merge of PR #34. Its
  code was read and tried with small pages and with deep nesting. Issue 30 is
  fixed; issues 32 and 33 are new but older than this PR. No property is new, and no
  question was added. All 135 tests pass on macOS. Not tried on Windows.
- Fifth update of 2026-12-25: bound to `3b13927`, the merge of PR #36. Its
  code was read, and its limits were tried with pages of nested blocks and
  of tags left open, and with large ordinary pages. Issues 32 and 33 are
  fixed, issues 34 and 35 are new but older than this PR; the reviewer of
  this update found issue 35, and that issue 15 is larger than was written.
  `deep-pages-no-crash` now names the limits, `marked-hidden-dropped` the
  one exception, and the disclaimer `page-hard-memory-limit` is new, like
  the one for PDFs. The YAML holds one kind of provenance for each entry, so
  a documented part of a maintainer entry stands only in the prose; so do
  open defects and the rule for pages that get past the limits in `html`. No
  question was added. All 140 tests pass on macOS. Not tried on Windows.
- Sixth update of 2026-12-25: bound to `297aec6`, the merge of PR #39, which
  also holds PR #38 (wording of the publishing guide). The code was read and
  tried with crafted pages, 22 real web pages and 31 official PDF files.
  Issues 34 and 35 are fixed, issue 15 now has a limit, issue 36 is new and
  comes from PR #39, and issue 37 is new but older than it (found by the
  reviewer of this update). No property is new, and no question was added.
  All 144 tests pass on macOS. Not tried on Windows.

To regenerate the companions after editing the prose: rebuild
`threat-model.yaml` from the prose tables, run the plugin's `export_json.py`,
complete `description` and `trust_boundaries` in the JSON from §1.4, then
run the validator with `--json-report`. The small scripts that do this are
not in this repository yet (a follow-up).

## Candidate issues

"Confirmed" means the code path was read and, where marked, run; "suspected"
means it was not proven. The property is the §1.11 claim each one breaks,
or the §1.12 disclaimer it sits under. Severity is a first guess.

### Break a claimed property

1. **Ids `NUL`, `CON` and ids ending in a dot were accepted** (confirmed by
   running `draft --id NUL` and `--id x.`; low; `draft-shape-before-build`;
   filed as #17).
   The studio's id rule (now `lib/src/draft.dart:20`) was the app's older
   record rule. On Windows, `build` writes `NUL.sqlite`, a device name, and
   an id ending in a dot loses the dot in the file name. The app's record
   rule now refuses both, so the desktop app would refuse to sign; the harm
   is a confusing build on Windows. Fixed: the studio refuses them too, and
   ids too long for `<id>.sqlite` in a record. Sharing the rule stays in #8
   ("Share id, version and format rules with the app").

### Under a disclaimer, worth fixing

2. **Text hidden other than by markup reaches the draft** (confirmed by
   running; medium; `visible-text-only`, a false friend). Text in elements
   hidden with `style="display:none"`, by a CSS class or off screen, text
   in `textarea`, and zero-width (U+200B) and direction-changing characters
   (U+202E, U+202C) all reach a passage. Only the `hidden` attribute and
   `aria-hidden="true"` are honoured (`lib/src/extract.dart:279`). The
   `pageText` doc comment said "without menus, scripts and hidden text",
   which read as more than that; it is corrected in this pull request
   (Q7, comment only), and `docs/publishing.md` "Review" now warns about
   such text (Q8). A reviewer reading the draft sees the text, but
   invisible characters and direction changes are easy to miss in an
   editor. Possible hardening: drop `style` with `display:none` or
   `visibility:hidden`, and `textarea`; strip or flag invisible and bidi
   control characters.
3. **A redirect from https to http was followed** (medium). Fixed by PR #32:
   the studio follows redirects itself, at most 5, and stops before it asks
   an `http` address after an `https` one (`lib/src/fetch.dart:173`). Now part of
   `https-certificates-checked`. The test uses a local server without
   TLS; the reviewer of this update also tried it with a real TLS connection.
4. **Redirects and addresses may reach private hosts** (confirmed by
   reading; low; `outbound-request-reach`). A page can redirect `draft` to
   `localhost`, a router or a cloud metadata address, and the text of the
   reply lands in the draft, then in a published guide if not reviewed. The
   publisher runs the tool on their own computer, so the reach is theirs.
   Fix, if wanted: refuse redirects to private and loopback addresses.
5. **Query strings and fragments are published** (confirmed by reading;
   medium; `url-query-published`). `publicUrl` removes only a user name
   and password (`lib/src/fetch.dart:24`). A session token in the query
   goes into the guide and is shown to every reader. Fix: warn in `draft`
   when an address has a query string, and say it in `docs/publishing.md`.
6. **Credentials were printed in error lines** (low;
   `terminal-output-redaction`). Fixed by PR #32 for addresses: messages use
   `publicUrl` (`lib/src/fetch.dart:24`). A query string is still printed
   as typed, and so is a password in an address the tool cannot read as one,
   such as one with letters for the port (it is taken for a file name), or
   reads differently because the password holds a `/` (both confirmed by
   running).
7. **The source address is the one typed, not the one read** (confirmed by
   reading; low; `fetched-page-integrity`). `readPage`
   returns `url: source` (`lib/src/fetch.dart:80`), so after a redirect the guide
   links to the first address while its text came from another. Fix: say
   so in the draft, or keep the final address for review.
8. **`check` does not check source addresses** (confirmed by reading the
   pinned `lychnion_guide`; low; `check-means-safe`). A guide with a
   `javascript:` or `file:` source address passes `check`; `build` refuses
   it only because `draftProblems` checks drafts
   (`lib/src/draft.dart:609`). The app's `source-label-destination`
   property covers what phones do with it. Fix belongs in
   `lychnion_guide` (app repository).
9. **`check` opens files without `trusted_schema=OFF`** (suspected; low;
   `check-crafted-files`). The pinned `lychnion_guide` opens guides
   read-only but sets no defensive SQLite options. Same as app #115; the
   fix belongs there.

10. **Requests go through a proxy named in the environment** (confirmed
    by reading and reproduced; was medium, now ruled deliberate;
    §1.5; a proxy changing `http://` pages is `fetched-page-integrity`).
    `HttpClient` is created without `findProxy` (`lib/src/fetch.dart:47`),
    so the default reads `http_proxy`, `https_proxy` and `no_proxy` (also
    in capitals). A proxy left set on the publisher's computer, or set by
    other software, sees every address read, and for `http://` pages can
    change the text. Ruling (Q4): keep the behaviour; it is now said in
    `docs/publishing.md` step 1 and in §1.5. No code change.

### Hardening and documentation

11. **`HTTPS://` in capitals gives an empty source address** (confirmed by
    reading; low; `draft-defaults`). `readPage` accepts the scheme in any
    case, but `makeDraft` checks with a case-sensitive `startsWith`
    (`lib/src/draft.dart:143`), so the address is left empty as for a saved
    file. `build` then refuses the draft until it is filled in.
12. **`readPage` doc comment has the order wrong** (confirmed; doc).
    It says a saved file is tried first (`lib/src/fetch.dart:31`); the code
    tries an http(s) address first (`lib/src/fetch.dart:43`).
13. **`draft.json.new` can be left behind** (confirmed by reading; low;
    `draft-not-replaced`). If the rename fails
    (`bin/lychnion_studio.dart:150`), the `.new` file stays and is not in
    `.gitignore`.
14. **A response without a `Content-Type` is read as HTML** (confirmed by
    running; low; `fetch-limits`). Partly solved with PR #24: a body that
    starts with `%PDF-` is now read as a PDF, whatever accepted type or no
    type comes with it (`lib/src/fetch.dart:70`). Anything else without a
    type is still taken for HTML (`lib/src/fetch.dart:89`). Most pictures
    and other files are refused, because they hold bytes that are not text,
    but a file of plain characters, or a PDF with something before its
    `%PDF-`, is read as text. The model says so.
15. **A kept passage can be longer than 420 characters** (confirmed by
    running; low). Short pieces are joined to the passage before them when
    the heading is the same (`lib/src/extract.dart:484`). Mostly this adds
    one short closing piece. Without a limit, a page that repeated one
    heading over 200,000 short pieces gave one passage of 400,030
    characters. Since PR #39 a new passage starts once the joined text has
    840 characters, so a joined passage has at most 864. The model now says
    so.
16. **No test for the 5 MB limit while reading** (confirmed; test gap;
    `fetch-limits`). Tests cover `Content-Length` but not the streaming cap
    (`lib/src/fetch.dart:215`) or a compressed body that grows past it.
17. **`main` had no branch protection or required checks** (confirmed with
    `gh api`; medium; `main-review-enforcement`). Resolved on 2026-12-16:
    ruleset 29688763 "main: pull request and CI" requires a pull request
    and the check "Studio (analyze, test)" on an up-to-date branch, and
    blocks deletion and force pushes; an admin can bypass it. The model
    claims this as `main-needs-green-ci`. Review by a second person is
    still not enforced (0 approvals), as ruled in Q15.
18. **No `SECURITY.md`** (confirmed; doc). Resolved in this pull
    request: `SECURITY.md` names private vulnerability reporting and
    hello@lychnion.com, and links the model (Q5).

### Break a claimed property (after the answers)

19. **The key guide missed recovery steps** (confirmed by reading; medium;
    `key-guidance-matches-app`, now security-critical, Q18; tracked in #11).
    Issue #11
    lists them: after a theft, republishing the catalog with the
    statements is not a numbered step, so phones can be left with only
    records of the revoked key; a forgotten passphrase; a file and
    passphrase leaked together; a revocation you did not make; and
    `publisher/keys.json` not being in the backup, so a restore loses
    earlier statements. Fixed: the guide now has these steps.

### PDFs

20. **Transparent and tiny text of a PDF reaches the draft without a note**
    (confirmed by running; medium; `pdf-text-as-drawn`, Q21). Only text
    drawn in the invisible mode is dropped (`lib/src/pdf_page.dart:602`).
    The strength a PDF sets for its drawing (`ca`) is used only to decide
    whether a box hides text. `docs/publishing.md` warns about white text
    on white, not about these. Possible hardening: name the pages with text
    that is fully transparent or far smaller than the rest.
21. **A PDF can show one text and hand over another** (confirmed by
    running; medium; `pdf-text-as-drawn`, Q21). The characters come from
    the font's own table in the PDF, and the shapes are never looked at.
    The title of a source can come from the PDF's properties, which no page
    shows (`lib/src/pdf.dart:434`). Zero-width and direction-changing
    characters stay, as for web pages (issue 2). Only comparing the draft
    with the PDF finds this; `docs/publishing.md` could say so.

22. **Lines of a table cell were joined silently in cells with sentences**
    (fixed by PR #25). At `5513e21` one `、` or `。` in a cell was enough to
    join a full line to the next, with no note. Now the lines stay
    apart with ` / ` (`lib/src/pdf_layout.dart:485`), and the page is named.
    The same PR stopped joining the rows of a ruled list with one column.
23. **A cut part packed in two ways is not noticed** (confirmed by running;
    low; `pdf-no-silent-loss`, not fully kept). The check for a part that
    ends too early looks only at parts packed once with Flate in files that
    are not encrypted (`lib/src/pdf_page.dart:283`). A page packed with
    ASCIIHex and Flate and cut at two thirds lost half of its lines and was
    not named. From reading: the same holds for encrypted files.
24. **Text covered in other ways than by one upright box stays without a
    note** (confirmed by running; low; `pdf-text-as-drawn`, Q21). Turned
    boxes and pictures, polygons, overlapping boxes, boxes drawn in
    one path with other straight-line shapes or inside a clip that is not a box, shadings, inline
    and masked pictures, almost opaque boxes and shapes, clips that are not
    a box, and layers with a visibility expression (`lib/src/pdf_page.dart:815`).
    The guide promised more than this; PR #25 narrowed the sentence (Q21).
    Possible hardening: name these pages.
25. **Small silent losses in PDFs** (confirmed by running; low; outside
    `pdf-no-silent-loss` as worded). The fixed lines of web sites (`印刷`,
    `関連リンク`) are dropped from PDFs too (`lib/src/draft.dart:448`); text in
    fill patterns is lost; a watermark note or a list field with several
    chosen values is not named (`lib/src/pdf_page.dart:850`); a table
    without ruled lines that is drawn column by column is not named; a font
    with one-byte codes that names no encoding is read as plain letters,
    unless it is in the file and marked as symbolic, is made of drawings
    (Type 3) or is a symbol font (`lib/src/pdf_font.dart:97`), while the README says "never a guess".
26. **Two entries of a list can become one line** (confirmed by running at
    `3405c27`; medium but rare since PR #28, a shelter name can be wrong;
    disclaimed in `pdf-tables-and-order`). At `d8bd5ab` every line more than
    12 kanji wide could be joined with the next one. Now only two cases are
    left (`lib/src/pdf_layout.dart:1097`). One is an entry more than 12 kanji
    wide, counting its spaces, that ends with `、`. The other is an entry
    about 30 kanji wide or more that looks like part of a sentence, when the
    next line does too and a `。` stands in that line or in the lines joined
    after it; the next line can be a short entry. Text in brackets is not
    counted, so three names with hiragana and long addresses in 【】 become
    one line. With round brackets they stay apart since PR #29
    (`lib/src/pdf_layout.dart:1120`). Coloured rows do not stop it, and no page
    is named. The guide tells the publisher to check lists with long entries
    and with entries that end with `、`. The price of the rule: many real
    sentences keep a line break, also inside a word, so a search can miss
    that word; the guide says to join such lines by hand.
27. **In a table with only horizontal lines a phone number can stand on a
    line of its own** (confirmed by running at `3405c27`; low; disclaimed in
    `pdf-tables-and-order`). It happens when a name has two lines and the
    number is centred beside it, or is drawn after the whole name. Since
    PR #29 the page is named when the table has three lines or more that go
    across all columns and the rows are not very high
    (`lib/src/pdf_layout.dart:230`). One row between two lines, or lines
    drawn separately in each column, are still not named.
28. **A name or number can leave its table row without a note** (medium;
    `pdf-no-silent-loss`, not fully kept). The text then stands alone before,
    after or between the rows. The guide tells publishers to look for this.
    Open at `0cda88e`:
    (a) confirmed by running: two columns, the lines between rows drawn
    separately in each column with a small gap, the numbers of the first and
    last row empty, and the PDF draws one column after the other. All names
    and numbers stand alone.
    (b) from the review of PR #30, not run again here: lines between rows
    drawn in each column at heights 2 points apart, with framed names; a
    number in a column whose lines close no cell; and a cell without lines of
    its own beside a table drawn cell by cell.
    (c) also from that review: with rows less than about 10 points high and
    many lines each 1 point from the next, a whole row can be lost. 5,500
    random tables made for this update lost none.
    Fixed: underlines in cells (PR #29); a small frame round a text, alone in
    a cell with lines on all sides, now stays in its row
    (`lib/src/pdf_layout.dart:664`); a column whose first and last cells are empty
    is named (`lib/src/pdf_layout.dart:163`); and rows whose lines are about 1 point
    apart in height no longer hide each other, which could lose whole rows
    without a note before PR #30.
    Related limits are disclaimed in `pdf-tables-and-order`. Lines
    between rows that are as long as the words look like underlines
    (`lib/src/pdf_layout.dart:264`): several rows can become one, or a name in
    one row can stand beside the number in the next; the page is named, in
    every case tried. When the lines between rows end more than 5 points
    before the sides and the table is drawn column by column, the columns come
    one after the other and no page is named. A number in a tall cell is
    repeated in every row beside it without a note, also when it stands at the
    height of one of them. Since PR #30 a small frame without text no longer
    gets a page named; texts at different heights with no line between them
    can then share a row without a note (found by the reviewer of this update
    in random tables).
29. **`dropped` keeps page text in the draft** (confirmed by reading; low). What
    `draft` leaves out stays in `draft.json` until the publisher deletes it.
    `build` does not read it, so it is not in the guide, but a draft sent to
    someone else holds it.
30. **Text outside the main part of a page was left out without a word**
    (medium). Fixed by PR #34: the text around the main part, or that of the
    headers and footers of a page without one, is listed under `dropped`,
    and `draft` shows its longest lines. Confirmed by running, also with
    hidden text (not listed) and with the same menu on two pages (listed
    once). Limit: a short notice may not be among the lines on screen, so
    the publisher has to look into `draft.json`.
31. **A refused content type is printed as the server sent it** (confirmed by
    running; low). A server can put control characters into it, which can
    change what a terminal shows (`lib/src/fetch.dart:207`). Fix: use
    `printable`, as for the dropped texts.
32. **A page with very deep nesting could keep the tool busy** (low). Fixed
    by PR #36: a web page is read in an isolate that is stopped after 30 s,
    or when the program's memory grows by more than 1 GB. The cause is in
    the `html` package: for each block it opens, it looks through all
    elements still open, so it needed four times as long when the depth
    doubled (12 s at 32,000 levels, a page of 384,000 characters). The review
    of the fix also found a page of about 0.4 MB, made of tags left open,
    that took more than 4 GB. Confirmed by running: a page of 5 MB with
    nested blocks is refused after 30 s; ordinary pages of about 5 MB took
    about 1 s and less than 450 MB, one made only of short list items 2.2 s
    and 709 MB.
33. **A hidden mark on the whole page was ignored** (low). Settled by PR
    #36: the text of a page with `hidden` or `aria-hidden="true"` on
    `<body>` or `<html>` still becomes passages, now on purpose, and `draft`
    names the page. Leaving the text out could lose a real notice, because
    some sites mark the page so while a dialog is open. The main part of
    such a page is found too, which it was not before.
34. **A hidden mark on a container dropped the page without saying why**
    (low). Fixed by PR #39. When the mark is not on the page itself but on a
    `<div>` or `<main>` inside it, that text is still left out, as
    `marked-hidden-dropped` says. `draft` now says how many characters it
    was, when no passage was found or when more hidden text, without links,
    was left out than text was read (from 25 characters on). Confirmed by
    running, also with a dialog that has text of its own; 22 real web pages
    gave no such message. Limit: on a page made mostly of links `draft` can
    stay silent when only the main part is marked, because links count in
    the text that was read but not in the hidden text.
35. **Headings that repeat could keep the tool busy** (low). Fixed by PR
    #39. Joining many short pieces under one heading took time that grew
    with the square of their number, 25 s for a page of 2.8 MB, after the
    limits of PR #36. The review of the fix found two more ways to the same
    problem, also fixed: one very long heading, which every passage carries,
    and the sorting of many long lines for the screen. A heading is now cut
    at 200 characters, and the rest is text under it. Confirmed by running:
    five crafted pages of 4 to 5 MB took 1 to 11 s on a busy computer, and
    22 real web pages and 31 official PDF files gave the same drafts as
    before. Limit: a short rest of a cut heading can end up under `dropped`.
    One related case is left, issue 37.
36. **A short text that repeats can give identical passages** (confirmed by
    running; low). When a page repeats the same short text hundreds of times
    under one heading, the joined passages can be equal, and `build` refuses
    the draft and names the ones to delete. Nothing wrong gets into a guide.
    Fix: leave out a joined passage that equals the one before.
37. **A long heading that repeats makes the list on the screen slow**
    (confirmed by running; low; `deep-pages-no-crash`, not fully kept).
    Headings of text outside the main part are not cut. When two page
    headers have the same very long heading and repeat the same short line,
    `draft` compares the whole heading again for each line
    (`lib/src/draft.dart:363`), so doubling the page takes about four times
    as long: 5.5 s for 2.5 MB and 24 to 39 s for almost 5 MB. The draft, if
    there is one, is already written by then, and the publisher can stop the
    tool. Fix: cut these headings too.

## What the app model may want to change

- §1.1 "Sibling models: none": name this model and the accepted
  `lychnion-data` model.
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
