# Threat-model questions

The questions the first version of [threat-model.md](../threat-model.md)
asked the maintainer, and the rulings. The model was drafted first, from
the code and the documents; every point that needed the maintainer became
a question with a proposed answer. Some questions came from a
project-specific question bank for command-line tools, published files
and text that language models read.

## How to use this file

1. When the model is revised, pick the questions below that the change
   touches. Wave 1 is always scope, intended use, configuration support
   and host side effects.
2. Frame each question as a proposed answer ("we believe X — confirm or
   correct").
3. Record an answer as *(maintainer, YYYY-MM)* in the model, empty §1.18
   once all are answered, and regenerate `threat-model.yaml` and
   `threat-model.json`.
4. Keep the ruling here, so the next revision does not ask again.

## Ruling record (2026-12-16)

The draft asked Q1 to Q19 in four waves against commit `a0760a4`. The
maintainer answered all of them in one batch: "Yes, all as listed", with
the picks below where a question offered a choice. The model is accepted.

### Wave 1: Scope, intended use, configuration support, side effects and reporting

| Q | Question | Ruling | Lands in |
| --- | --- | --- | --- |
| Q1 | Scope. We believe one model covers the six families of §1.2; `test/`, `.serena/` and `.claude/` are out; the Dart library under `lib/` is not a supported interface apart from the command line, so calls with other parameters are unsupported (§1.6). | As proposed: yes to all three. | §1.2, §1.3, §1.6, and the N/A matrix rows that cite Q1. |
| Q2 | Who is trusted. We believe the person running the studio is trusted on their own computer: the addresses, files, options and drafts they give are their choice, and only the content of the pages is untrusted. | As proposed: yes; a draft from someone else is the publisher's choice to build. | §1.2, §1.7 trusted rows, §1.10. |
| Q3 | `http://` addresses. The usage text accepts any http(s) address, and the studio follows a redirect from https to http (issue #8). We believe `http://` is a supported setup, with the publisher's review as the control, and that publishers should prefer `https://` addresses of their own pages. | As proposed: supported; the integrity gap stays the documented disclaimer `fetched-page-integrity`; refusing the downgrade stays an enhancement. | §1.6, §1.13 `r-https-own-pages`. |
| Q4 | Side effects. §1.5 lists them: one GET per address plus redirects; no request for anything a page links or embeds; nothing from a page runs; reads and writes only of the files named; no child processes or sockets; no telemetry; pages read one after another. One item is not an absence: `HttpClient` keeps its default proxy choice, so `http_proxy`, `https_proxy` and `no_proxy` decide whether requests go through a proxy. | Keep the proxy behaviour: the environment proxy variables are honoured, a deliberate side effect, now said in `docs/publishing.md` step 1 and in §1.5, §1.8 and §1.9; a proxy changing an `http://` page falls under `fetched-page-integrity` (Q3). The rest of the list as proposed. Pages run nothing and nothing they link is requested: claimed as `pages-are-data`. | §1.5, §1.8 requests row, §1.9, the `callback execution` rows of `fetch` and `extract`, matrix rows citing Q4. |
| Q5 | Reporting. There is no `SECURITY.md` here; private vulnerability reporting is on for this repository. | Yes: `SECURITY.md` added, with private vulnerability reporting on this repository or hello@lychnion.com. | §1.1 reporting line. |
| Q6 | Licence checks. The app's docs/distribution.md "Publishing your own packages" plans licence checks in the studio; the README and `docs/publishing.md` "Not yet" list the other plans (translation, a desktop window, publishing to a node) but not this one. | As proposed: licence checks are not built and not promised; the source licence is the publisher's to set in the draft. | §1.3. |

### Wave 2: What a page can put into a guide

| Q | Question | Ruling | Lands in |
| --- | --- | --- | --- |
| Q7 | Hidden text. Only text marked hidden is dropped; text hidden by CSS, off screen, in form fields, or by zero-width and direction-changing characters is kept. The `pageText` doc comment says "without ... hidden text". | Disclaimed as `visible-text-only`, a security-critical false friend. The `pageText` doc comment is corrected (comment only; no behaviour change). | §1.12, §1.7 row. |
| Q8 | Page text is not vetted by the studio. The app model already disclaims vetting of a publisher's guides, steering text included (`publisher-content`). On the studio side, we believe nothing filters page text, the publisher's review is the only control, and the disclaimer is security-critical. | Yes. `docs/publishing.md` "Review" now says that a page may hold text you cannot see and text that steers an AI, that the studio filters nothing, and that the publisher's review is the only check. `page-content-vetting` and `instructions-in-page-text` close reports. | §1.2, §1.4, §1.7, §1.8, §1.10, §1.12 `page-content-vetting`, §1.13, §1.14, §1.15 `instructions-in-page-text`. |
| Q9 | Local input sizes. Drafts and guide files given to `build` and `check` have no size limit; page files have 5 MB. A kept passage can be a little longer than 420 characters when a short closing piece is joined to it. | As proposed: a correctness-only disclaimer `local-input-bounds`; passage length is a target, not a limit. | §1.7, §1.12, matrix rows citing Q9. |
| Q10 | `check` on someone else's file. We believe `check` is meant for your own builds; for a crafted file from someone else, the only defence is opening it read-only, and parser defects go to `sqlite3` (as the app's `native-parser-safety`, lychnion/lychnion#115). | As proposed: disclaim it, security-critical; `trusted_schema` and `query_only` settings in `lychnion_guide` are an app-side follow-up of #115. | §1.7, §1.10, §1.12 `check-crafted-files`, §1.13. |

### Wave 3: Network and outputs

| Q | Question | Ruling | Lands in |
| --- | --- | --- | --- |
| Q11 | Hosts and certificates. `draft` contacts any address given and any http(s) host a redirect names, private and loopback ones included. https certificates are checked by `dart:io`'s default, which the studio never turns off. | As proposed: reach disclaimed as `outbound-request-reach`; certificate checks claimed as `https-certificates-checked`. | §1.7 redirect row, §1.9, §1.12, the `fetch` `x-outbound-requests` row. |
| Q12 | Query strings. A token in an address's query string or fragment is kept and published with every answer; only a user name and password are removed. | As proposed: disclaim it, security-critical, with the responsibility `r-no-secrets-in-addresses`; stripping known session parameters is not planned. | §1.7, §1.12 `url-query-published`, §1.13. |
| Q13 | Terminal output. Messages repeat addresses and paths as typed, a user name and password included. | As proposed: disclaim masking as correctness-only; it is the publisher's own terminal. | §1.5, §1.8, §1.12 `terminal-output-redaction`. |
| Q14 | Copies of the app's rules. The studio's id rule is a copy of the app's older record rule; the app now also refuses a trailing dot and Windows device names (issue #8 asks to share the rules). | As proposed: keep `record-rule-parity` disclaimed, correctness-only; a difference that only makes the desktop app refuse a guide is a normal bug. | §1.12. |

### Wave 4: Supply path, keys and meta

| Q | Question | Ruling | Lands in |
| --- | --- | --- | --- |
| Q15 | `main` is publication. Publishers clone or download `main`; `main` had no branch protection or ruleset at the time (one was made on 2026-12-16, see the update below), and one account can write. | Maintainers are trusted; review before merge is a project rule, not enforced. Enforcement is disclaimed, security-critical. A ruleset requiring CI is a follow-up and has not been made: `main` has no branch protection today. | §1.2, §1.10, §1.12 `main-review-enforcement`, §1.13. |
| Q16 | Pull requests in CI. CI runs on `pull_request` with a read-only token, no secrets and `persist-credentials: false`, and stops after 10 minutes. | As proposed: a report that needs CI secrets or a merge to `main` routes to `OUT-OF-MODEL: adversary-not-in-scope`. | §1.7, §1.10, supply-path matrix rows. |
| Q17 | Dependencies. A defect in `lychnion_guide` at the pin, `html`, `sqlite3` or `dart:io`, reached by conformant use, goes upstream (the app repository for `lychnion_guide`); the studio's misuse of one is in model. Packages come from pub.dev pinned by hash in `pubspec.lock`; the `sqlite3` build hook fetches or compiles the native library; no code is vendored; Dependabot does not move the git pin. `writeGuide` creates the output folder and a `.building` file; SQLite may write temporary files. | As proposed: yes to all; such reports are `OUT-OF-MODEL: dependency-contract` here. | §1.5, §1.9, build matrix rows. |
| Q18 | The key guide. We believe `docs/publishing.md` must match what the desktop app does, and a step that would expose the key or leave phones trusting a revoked key is a bug in this repository. | Claimed `key-guidance-matches-app`, security-critical. Issue #11 is a bug against it (candidate issue 19 in the notes). | §1.11, publisher-guide matrix rows. |
| Q19 | Policy and binding. We believe the triage policy is `strict`, the model is re-bound at each merge that touches `lib/`, `bin/`, the pin or `docs/publishing.md`, and at the §1.16 triggers. | As proposed: yes; the plugin version and commit stay recorded in §1.1. | §1.1, §1.16. |

Update, 2026-12-16: the follow-up named in Q15 was made after the
ruling. Ruleset 29688763 "main: pull request and CI" now requires a pull
request and green CI on `main`, with an admin bypass; the model claims it
as `main-needs-green-ci`. The Q15 ruling still holds for review: no second
person's approval is required.

## Revision: the admin bypass (2026-12-16)

After ruleset 29688763 was made, one more question was asked and answered
on 2026-12-16. It mirrors lychnion-data's Q20.

| Q | Question | Ruling | Lands in |
| --- | --- | --- | --- |
| Q20 | When may an admin use the bypass on ruleset 29688763 to merge a pull request past CI? | Emergencies only, and never to merge a change to `docs/publishing.md` (the key guide) without CI. A key-guide change merged past CI is a `VALID` report against `key-guidance-matches-app` and `main-needs-green-ci`. | §1.6, §1.10, §1.11 `main-needs-green-ci` and `key-guidance-matches-app`, §1.13. |

## Revision: PDFs (2026-12-24)

`draft` reads PDFs since `5513e21`. The revision asked four questions, and
the maintainer accepted all four proposed answers on 2026-12-24. Q1 (calls
with other parameters are unsupported) is taken to cover the new parameters
`pdfLimits` and `limits`. The next revision continues at Q25.

| Q | Question | Ruling | Lands in |
| --- | --- | --- | --- |
| Q21 | Text a PDF does not show. A PDF names its characters itself, so it can show "open" and hand over "closed"; fully transparent or tiny text, zero-width characters, the title in its properties, and text covered or cut off in a way the tool does not notice (a turned box, a polygon) also reach the draft, and no page is named. The guide says more than that: it calls text "cut off, or under a box or picture" left out. | As proposed: disclaimed as `pdf-text-as-drawn`, security-critical, like `visible-text-only` (Q7); the publisher's review is the control. The sentence in `docs/publishing.md` is to be narrowed (candidate issue 24 in the notes; not done yet). Warning about transparent text stays a possible hardening. | §1.12. |
| Q22 | `pdf_cos`. Do its defects go upstream? | As proposed: a defect in it goes upstream like the other dependencies (Q17), but a PDF that gets past `pdf-limits` is a bug here. | §1.9. |
| Q23 | Nothing in a PDF runs or is requested. At `5513e21` neither the studio nor `pdf_cos` 16.6.0 could do it. Is it a promise? | As proposed: yes, `pdf` is added to `pages-are-data`, security-critical. | §1.5, §1.7 matrix, §1.11. |
| Q24 | Tiers of the PDF claims. | As proposed: `pdf-limits`, `pdf-hidden-dropped` and `pdf-no-silent-loss` are correctness-only, like `fetch-limits` and `marked-hidden-dropped` for web pages, because the publisher reviews every draft; the disclaimer `pdf-visible-text-only` is security-critical, like `visible-text-only`. | §1.11, §1.12. |
