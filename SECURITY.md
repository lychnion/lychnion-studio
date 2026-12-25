# Security

Lychnion Studio turns a publisher's web pages into a guide for the
Lychnion app. The guide is signed later, in the Lychnion desktop app. If
you find a security problem in the studio, please tell us privately
first.

## Report a problem

Use GitHub's private reporting:
[Report a vulnerability](https://github.com/lychnion/lychnion-studio/security/advisories/new).
Please do not open a public issue.

No GitHub account? Write to
[hello@lychnion.com](mailto:hello@lychnion.com) instead. Email is not
end-to-end encrypted: describe the problem and how to reach you, and we
will arrange a safer way to send the full details.

Say what you found, how to reproduce it, and which commit you used. We
will answer as soon as we can and tell you before anything is made
public.

## In scope

- **Keys:** the studio reading, writing, asking for or storing a
  publisher key, a passphrase or a key backup, or signing anything.
- **Reading pages:** anything from a page that runs or makes the studio
  request other files; an `https` page read without a checked
  certificate, or a redirect from `https` to `http` that is followed; a
  user name or password from an address written into a draft.
- **Building:** `build` or `check` using other code than the pinned
  `lychnion_guide` commit.
- **The key guide:** a step in `docs/publishing.md` or its Japanese
  version, `docs/publishing.ja.md`, that would expose the
  key or leave phones trusting a key you meant to revoke.
- **Supply path:** a pull request whose CI run can reach a secret or
  write to the repository; a change that reaches `main` without a pull
  request, or through a pull request merged without the required CI
  passing on an up-to-date branch. The ruleset lets an admin merge past
  the checks; that bypass is how the rule is switched off, and the
  maintainers use it only in emergencies, never for a change to
  the key guide, `docs/publishing.md`.

Out of scope: what the pages say, including hidden text and text that
tries to steer an AI (the publisher's review is the only check); pages
read over `http://`; review by a second person before a merge to `main`,
which is not enforced; crafted guide files from others given to `check`
(parser defects belong to SQLite); problems in the app, the desktop app or signing
(report those to
[lychnion/lychnion](https://github.com/lychnion/lychnion/security/advisories/new));
and someone who already controls the publisher's computer.

## Threat model

The full contract is in [threat-model.md](threat-model.md): what the
studio protects, what it leaves to others, and how a report is triaged.
The lists above are a short summary; where they differ, the threat model
wins.
