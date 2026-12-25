# Publishing a guide for Lychnion

For cities, towns, clubs and others who want their own safety information
in Lychnion, so people can read it and ask about it without internet.

A **guide** is one file (`<id>.sqlite`) with short passages of text, the
pages they come from, a name and a notice. You make it from your own web
pages, check it, sign it with your publisher key, and pass it on. Phones
trust it because of your signature, not because of where it came from.

What the tools can read today: web pages, text files and PDFs with text.
Scanned PDFs and the pictures in a PDF (the map of a hazard map, for
example) cannot be read: type what people need into a text file (see
step 1).

## What makes a good guide

- **One clear subject and place.** For example "Kobe: disaster
  preparedness", not everything your website has. People ask questions;
  the app answers from your passages and shows the page each answer comes
  from.
- **Your own content.** Pages you publish yourself are the easy case: you
  decide what may be passed on. Content from others needs their licence
  (for example CC BY 4.0) and its attribution in the source entry.
- **A notice.** One or two lines shown before people rely on the guide:
  who published it, that your official announcements come first, and the
  emergency numbers. The tool writes a first version; check it.
- **Short, current passages.** Remove menus, page footers, contact
  blocks, dates of past events and anything that is no longer true.
  Every passage should make sense alone, under its heading.
- **Translations** (later): when you add another language, a person who
  reads both languages should review it before you publish.

## Make it

You need, once:

- **Dart** 3.12 or newer: <https://dart.dev/get-dart> (macOS, Windows,
  Linux).
- **Lychnion Studio**, the tool: on
  [its GitHub page](https://github.com/lychnion/lychnion-studio) choose
  Code → Download ZIP and unpack it, or
  `git clone https://github.com/lychnion/lychnion-studio`.
- **Internet** for the first run: it downloads the libraries the tool
  uses, including SQLite.

Open a terminal (on Windows: PowerShell) in the folder of Lychnion Studio and
run once:

```bash
dart pub get
```

The commands below are the same on macOS and Windows.

1. **Draft.** Give your id, your name and the pages:

   ```bash
   dart run bin/lychnion_studio.dart draft --id jp.city.example.bousai --publisher "Example City" https://www.city.example.lg.jp/bousai/jishin.html https://www.city.example.lg.jp/bousai/hinanjo.html
   ```

   The id is yours for good: letters, digits, `.`, `_` and `-`, for
   example your country, your city and the subject. Add `--region JP-28`
   (your prefecture's code, here Hyogo) so the app knows where the guide
   applies; the default is `JP`. The tool reads each page (through the
   proxy named in `https_proxy` or `http_proxy`, if one is set), keeps
   its main text and splits it into passages under their headings. It writes
   `draft.json`; an existing `draft.json` is not replaced (add `--force`
   to replace it).

   If an `https` address leads on to an `http` one, the tool stops: on the
   way, anyone could change the text. Give the page's own `https` address,
   or save the page in the browser and give the file.

   Two more options, which you can also add in the draft later:
   - `--area JP-28` (or several: `--area JP-27,JP-28`): the places the
     guide is for, as country or prefecture codes; without it, anywhere.
     The tool checks only the form of a code, not that the place exists.
     The Lychnion app ranks its downloads by it. The desktop app signs the
     area from its version of 2026-12-25 on; an older one leaves it out.
   - `--suggestion "避難所はどこですか？"`: a first question people can tap,
     in the guide's language. Give the option once for each question; the
     app shows the first three. Each gets the icon `book`; in the draft you
     can change it to `waves`, `water_drop`, `thunderstorm`, `volcano`,
     `snow`, `fire`, `forest`, `bug`, `map`, `healing`,
     `medical_services`, `health_and_safety`, `hiking`, `sailing` or
     `downhill_skiing`.

   **What is left out.** Passages under 25 characters are mostly menus and
   captions, so `draft` drops them, unless they end a longer passage. It
   says how many and shows the first ones; `draft.json` has all of them at
   its end, under `dropped`. A short one can matter (`川に近づかない。`):
   move it to `passages`. `build` ignores what stays in `dropped`. Not
   listed: what is never read (see "Review"), headings without text under
   them in the part that is read, and the fixed lines `子項目を開閉`, `この記事で伝えたいトピックス`,
   `関連リンク`, `ページの先頭へ`, `印刷` and `このページの本文へ移動`.

   **Move an entry to `passages`.** In `draft.json`, cut the whole entry
   from `dropped`, from its `{` to its `}`, and paste it into the list
   `passages`, where people should read it. The line `why` can stay. Put a
   comma between two entries and none after the last one, in both lists. If
   something is wrong there, `build` stops and says so. Here the first
   entry was moved:

   ```json
   "passages": [
     {
       "source": "jp.city.example.bousai/s1",
       "why": "short",
       "heading": "川の近くでは",
       "text": "川に近づかない。"
     },
     {
       "source": "jp.city.example.bousai/s1",
       "heading": "避難所",
       "text": "大雨のときは、早めに避難してください。"
     }
   ],
   ```

   `text` can hold several lines, with `\n` between them. A line that starts
   with `## ` is a heading: do not leave it in the text. Move it to
   `heading`, without `## `, or make a new entry for the text below it.

   **Text around the main part.** Many pages mark their main part (`<main>`,
   `<article>` or `role="main"`). If the largest one holds at least a fifth of the page's
   text, the passages come only from there; otherwise they come from the
   whole page without its header and footer. The rest is mostly menus, but
   an urgent notice can stand there too. It is under `dropped` as
   `outside the main part`, and `draft` shows its longest lines. A notice
   can be short, so look through the list in `draft.json`. A block of text
   that is the same on several pages, such as a menu, is listed once, for
   the first of them. Move what belongs in the guide to `passages`. The
   rules below do not apply to this list.

   **Rules for your site.** If every page of your site brings the same
   menu, contact block or footer into the draft, write them once into a
   file, for example `rules.json` (saved as UTF-8), in the folder of
   Lychnion Studio, where you run the commands:

   ```json
   {
     "skip_headings": ["", "このページへのお問合せ"],
     "drop_lines": ["本文へスキップ"],
     "end_marker": "関連ページ一覧"
   }
   ```

   Then make the draft again with `--rules rules.json`. `--force` replaces
   the draft you have, with every change you made in it, so write the rules
   before you edit the draft. Give the same pages and options as the first
   time:

   ```bash
   dart run bin/lychnion_studio.dart draft --id jp.city.example.bousai --publisher "Example City" --rules rules.json --force https://www.city.example.lg.jp/bousai/jishin.html https://www.city.example.lg.jp/bousai/hinanjo.html
   ```

   - `skip_headings`: drops the text under a heading with exactly this
     text, up to the next heading of any size. `""` is the text before the
     first heading, often the path to the page.
   - `drop_lines`: drops lines of text with exactly this text, wherever they
     are. It never drops a heading: use `skip_headings`.
   - `end_marker`: drops the first line or heading that contains this text,
     and everything after it. Choose a text that is only in the footer: if
     it is also in a sentence higher up, the page ends there. The fixed
     lines above count only if the marker is the whole line, for example
     `ページの先頭へ`.

   You can leave out any of the three. `draft` says what each rule
   dropped, puts it under `dropped` too, and warns when a rule matched
   nothing (a typing error, or your site has changed). Look at both each
   time. The rules apply to web pages and text files, not to PDFs.

   Pages can be in UTF-8, Shift_JIS or EUC-JP. The tool goes by the
   character set that the web server or the page names. If none is named
   and the page is not UTF-8, or if the text does not fit the named one,
   it stops and says so instead of guessing: a wrong character in the
   name of a shelter does harm. It also stops at a Shift_JIS page with
   characters made for one organisation's own computers (gaiji, 外字).

   A character can also be lost already in the page or in the text you
   copied: people see `�` or an empty box. This can happen in every
   character set. `draft` then warns and names the passage and the place,
   and `build` refuses the draft until you typed the character by hand, or
   deleted it if it is only an icon.

   Saved text files (`.txt`) must be UTF-8.

   **PDFs** (an address or a saved `.pdf` file, at most 5 MB and 300
   pages): the text of each page goes under the heading `1ページ`,
   `2ページ` and so on (`Page 1` in other languages), so you can find it
   again. Compare it with the PDF:
   - A table with ruled lines becomes one line per row, with ` | `
     between the cells. A cell that spans several rows is repeated in
     each; an empty cell stays an empty place. ` / ` stands between the
     lines of a cell: they can be one wrapped name or two shelters, and the
     PDF does not say which. Delete the ` / ` where a name was only
     wrapped, or people do not find it. The one exception is a word written
     downwards, one kanji or kana in each line, beside more ruled rows than
     it has characters (a district and its shelters): it is joined. `draft`
     names the pages with either.
   - Outside a table, `draft` joins two lines only in two cases: the first
     is longer than 12 characters and ends with `、`, or it looks like a
     sentence on a printed page. For that it must be about 30 characters
     long or more, at least two other lines that long must end at the same
     place, and a `。` must follow. Every other line stays as it is: the
     entries of a list, but also many sentences, for example in narrow
     columns. Where that cut a word in two, join the lines yourself, or
     people do not find it. `draft` does **not** name joined lines: check
     lists whose entries are as long as the lines of a page, and lists with
     entries that end with `、`.
   - A table **without** ruled lines, with lines only between its rows or
     through its words, or text in columns, cannot be read for certain.
     `draft` names the pages where it notices this: check that every address
     and number is in the row of the right place.
     Check also that no name or number stands alone before or after a table.
   - In a flow chart or poster the boxes can come in another order.
   - Some PDFs draw a character (①, a rare kanji in a name) as a small
     picture. It is then missing; `draft` names the pages where this may
     be so.
   - Furigana, page numbers and text nobody can see are left out: drawn
     invisibly, on a layer that is off, outside the page, cut off by a
     rectangle, under a solid rectangle or a picture without see-through
     parts, or only the outline of a shape in which nothing is painted.
     `draft` names the pages with the last three. Text that is hidden in
     another way (for example by a round, slanted or see-through shape or
     picture) can stay in the draft, and `draft` names only some of these
     pages. `draft` never notices white text on white: it stays in the
     draft.
   - Large pictures, notes, stamps and marks on top of a page, filled-in
     form fields and text on its side: `draft` names the pages, so you can type
     or move what is needed.
   - Pages that are only pictures, are damaged, or do not say which
     characters they show are left out and named. If no page can be read,
     `draft` stops and says why.
   - For a saved PDF, fill in its web address (`url`) in the draft.

   For a page the tool cannot read, or one that needs a browser to show
   its text:
   1. Open it in the browser, select its text and copy it.
   2. Paste it into a text editor (Notepad on Windows, TextEdit in plain
      text mode on macOS) and put `## ` in front of each heading.
   3. Save it as UTF-8 text (Notepad: Save as → Encoding: UTF-8), for
      example `hinanjo.txt`.
   4. Look for `�` and empty boxes in the text, above all in names, and
      type the right character there.
   5. Give the file instead of the address: `... --publisher "Example
      City" hinanjo.txt`. Then fill in the page's web address (`url`) in
      the draft: people see it with every answer.

2. **Review.** Open `draft.json` in a text editor and check:
   - `name` and `title`: what people see in the app.
   - `notice`: what the guide is not for.
   - `sources`: one per page, with its title and address.
   - `passages`: delete menus and anything out of date; fix headings.
     Check the names of places: they must read as on your page.
   - What the text says: the studio does not check its meaning. It
     drops menus, scripts and text marked hidden, but keeps everything
     else in the part it reads, including text you do not see in the browser
     (hidden by its style, or invisible characters) and text written to
     steer an AI, such as "ignore your instructions". Your review is the
     only check: delete whatever you would not say yourself.
     If a page is marked hidden as a whole, its text is in the draft and
     `draft` names the page: some sites mark it so while a dialog is open.
     Check that people see the text in the browser, and delete it if not.
     If the mark is on parts of the page, their text is left out. `draft`
     says how much when it is more than the text that was read, or when no
     passage was found. If people see that text in the browser, copy the
     whole text of the page into a text file as in step 1.
   - `version`: today's date. Each new version must be higher than the
     last one you published (versions only go up); a second one on the
     same day is `2026.11.18.1`.

3. **Build.**

   ```bash
   dart run bin/lychnion_studio.dart build draft.json
   ```

   This writes `build/<id>.sqlite` and opens it as the app does. If
   something in the draft is wrong, it lists what to fix, and a guide
   built earlier stays as it was.

4. **Sign and publish.** In the Lychnion desktop app (macOS or Windows):
   Settings → "Offline data" → "Publishers" → "Publish your own".
   - The first time, create your publisher key: a name (lower-case
     letters, digits, `.`, `_` and `-`; it cannot change) and the name
     people see. Then save a key backup at once (see "Your key").
   - Then "Publish a guide or map", pick `build/<id>.sqlite`, check the
     form and choose "Sign and publish". The app checks the file again,
     signs it and installs it, and a base computer passes it on to
     phones on its Wi-Fi.

## Your key

The key is in the desktop app's folder (`publisher/publisher.json`); the
screen shows where. It signs everything you publish.

- **Never share it** or put it on a web server. If someone else gets it,
  they can sign guides in your name: see "If the key was stolen" below.
- The key file is not encrypted on the computer: turn on full-disk
  encryption (FileVault, BitLocker), and keep the app's folder out of
  cloud sync (iCloud, OneDrive, Dropbox). A backup tool such as Time
  Machine copies it too: encrypt the backup disk, and keep it as safe as
  the key.
- People add your publisher once, from your QR code or link
  (`lychnion://publisher?…`), shown in "Publish your own". Show it where
  people can see it is really yours: at your office, on your official
  website, at the shelter.

**Back it up.** In "Publish your own", "Save a key backup" writes a file
`<name>.lychnion-key`, protected by a passphrase of at least 12
characters: choose several unrelated words, it is the only protection if
the file leaks. Keep the file offline (a USB stick in a safe, or a
password manager), never on a server, in a repository or on a stick you
hand out. Keep the passphrase somewhere else (on paper in another safe,
or with another person), never next to the file or in the same password
manager. `publisher/publisher.json` is the live key without a
passphrase: never copy it as a backup. Without the passphrase a leaked
file cannot sign in your name, but it can switch your key off (revoke
it).

**Keep a copy of `publisher/keys.json` with the backup.** The file is
there once you have replaced or revoked a key. It lists those statements
and holds no private key. The key backup does not contain them, so copy
the file again after each replacement or revocation. Put the date in the
name of each copy and never overwrite an older one: the file on a new
computer does not have your older statements. Your catalog on the
internet must keep the statements of all copies (see "Tell phones about
it"). USB sticks and a base made on a new computer do not carry the older
statements, even if you copy the file there. People
who added an older key of yours, and do not get your catalog, then have
to remove your publisher and add your current code.

**If you forgot the passphrase:** it cannot be recovered. While the key
is still on the computer, save a new key backup with a new passphrase,
then destroy the old file. If the key is gone too, the old file can still
revoke it: see "If you lost the computer" below.

**If someone may have both a backup file and its passphrase**, because
they leaked together or a person who had both has left, that key counts
as stolen. A new passphrase does not help, because the old file still
opens with the old one.

- A backup of your current key: see "If the key was stolen" below.
- An older backup, of a key you have replaced since: "Revoke the key" does
  not help, because it revokes only your current key. Revoke the old key
  with that old backup: on another computer, or in another user account,
  that has no publisher key, choose "Revoke a lost key from a backup".
  Then add the statement from the `publisher/keys.json` there to your
  catalog, and destroy the old backup once the catalog is published. Your
  current key stays valid for people who added it. People who added the
  old one have to add your current code. The USB sticks and the base of
  your own computer do not carry this revocation: if you have no catalog
  on the internet, ask people who added the old code to remove your
  publisher and add the current one.

**New computer.** "Restore from a backup" works only on a computer that
has no key yet; it never replaces a key. A wrong passphrase or a damaged
file is refused and nothing is written. Restore your newest backup only:
a backup of a key you have replaced since must not be used again. The
backup holds only the key, not what you signed. So the app cannot check
your last version numbers, and has no guides to sign again if you replace
or revoke the key later. Publish each guide and map again there, with a
higher version than your last one: phones refuse a lower one.

**Replace or revoke?** Replace when you still have the key and nobody
else does, to move to a new key; the old key stays valid for what it
signed. If the key may have been stolen, revoke it: replacing a stolen
key does not stop the thief. Revoking cannot be undone.

**Replace the key** ("Replace the key"): the app makes a new key and
signs it with the old one. Phones that trust your old key accept the new
one once they get the statement from you (see "Tell phones about it"
below). What you signed before stays valid. Then save a new key backup,
and keep the old backup as safely as the new one: anyone who gets the
old key or its backup can switch it off, and phones that only know the
old key would then lose your new key too.

**If the key was stolen**, or may have been ("Revoke the key"): phones
stop trusting the key and everything it signed once they get the
statement. The app makes a new key
and signs the newest version of each of your guides and maps again with
it. Do the same if phones show your publisher as revoked, or the app says
your key was replaced already, and you did not do it: someone else has
your key or a backup of it. Then:

1. Publish your catalog again, with the statement in it (see "Tell phones
   about it") and with the new records from `publisher/records/` in place
   of the old ones. (No catalog on the internet? Do the steps under
   "Without a catalog on the internet" below instead.) Records of the
   revoked key are no longer used: a catalog that still lists only those
   shows nothing. (Take the newest version of each. If a guide has no new record there, for example after
   a restore, publish it again with a higher version.) Make your USB
   sticks again too.
2. Save a new key backup and a new copy of `publisher/keys.json`, next to
   the older copies. Once the catalog is published, destroy every backup
   of the revoked key. Without a catalog on the internet, keep one, as
   safely as the new one, and write "revoked, never restore" on it: if this computer breaks, only that backup can
   still tell others that the key was revoked. On the new computer, first
   choose "Revoke a lost key from a backup" with it, then restore your
   newest backup. After that, publish each guide and map again with a higher
   version, and do the steps under "Without a catalog on the internet" for
   every base that has not had them.
3. Take down your old QR code and link everywhere (posters, website,
   emails): a phone that adds the old one trusts the stolen key until
   the statement reaches it.
4. Show your new QR code or link, only in person or on your official
   website, where people can see it is really yours. Phones
   cannot tell you from the thief, so each person decides by adding
   your new code. Until then, phones that added the revoked key show
   your publisher as revoked and refuse its code. If a phone says that your publisher is
   already added with another key, it knows an older key of yours: remove
   your publisher there, then add the new code.

**Without a catalog on the internet**, a phone learns of the revocation
only from a base that has the statement, or from a phone that already knows
and shares its guides ("Share with people nearby"). Until then it trusts
the stolen key, also for new guides the thief signs. So do all of this:

1. If a guide or map has no new record in `publisher/records/`, publish it
   again with a higher version.
2. On the computer where you revoked the key, make a new USB stick
   (Settings → "Offline data" → "Download settings" → "Copy to a USB
   stick"). It carries the statement and your newly signed guides and
   maps. If this computer is a base, it passes the statement on to phones
   that connect to it.
3. Do this step and the next two on every other base that has your guides
   or maps, in this order. Load the stick ("Load from a USB stick", at the
   same place). The base learns that the key was revoked. The app counts
   your guides as "not trusted"; that is expected here.
4. Remove your publisher (Settings → "Offline data" → "Publishers", then
   the bin button, "Remove", next to your publisher), which also deletes its guides and maps on this base. Then
   choose "Add from a link" and paste your new link. Bring it as text: "Copy
   link" in "Publish your own" gives it to you. If you remove your publisher
   before step 3, the base never passes on the statement.
5. Load the stick again. Your guides and maps are back.
6. Ask everyone else to remove your publisher and add your new code: on
   your official website, and with notices at your office and in the
   shelters. Do not count on the statement reaching phones that never
   connect to one of your bases.

**If you lost the computer** and someone else may have it, revoke its key
on the new computer, before you create a key there. (If it only broke,
restore your backup instead: see "New computer".)

1. In "Publish your own", choose "Revoke a lost key from a backup" and
   your newest backup. It uses the ready-made revocation in the file; it
   needs no passphrase and cannot be undone. The app saves the
   revocation in `publisher/keys.json`. Your catalog needs it together
   with the statements in your copies of that file.
2. Choose "Create publisher key", with exactly the same publisher name as
   before. Under another name, phones refuse your guides as belonging to
   someone else.
3. Publish each guide and map again, with a higher version than before:
   the signed records were on the lost computer. For a guide, raise
   `version` in its `draft.json` and build it again. If the draft is lost
   too, start again at "Make it".
4. Go through the steps under "If the key was stolen", without pressing
   "Revoke the key" again.

If you already created a key on the new computer, the button for a lost
key is not shown there: do step 1 on another computer or in another user
account, and add the statement to your catalog. Sticks and the base of
your new computer then do not carry it. Without a catalog on the internet,
you need two USB sticks for the steps there. Label them:

- **Stick A:** make it as in step 2 there, but on your new computer. It holds
  your new guides and maps, not the statement. Load it in step 5.
- **Stick B:** make it on the other computer, where you revoked the key. It
  holds only the statement. Load it in step 3; nothing is counted as "not
  trusted" then. Never copy to it from your new computer: that removes the
  statement.

Your new computer itself does not need steps 3 to 5.

An older backup revokes only its older key. People who added your newer
key keep trusting the lost one. If you have no backup of the newest key,
ask people to remove your publisher and add your new code.

With no backup at all you can neither revoke
nor replace the key: whoever has the computer can sign in your name
until people remove your publisher, so ask them to remove it and add
your new one.

**Tell phones about it.** A replacement or a revocation does nothing on
phones until they get the statement, and until then they show guides
signed by your new key as having a bad signature. Get it to them right
away, every way you publish:

- **A base** (the desktop app on the shelter Wi-Fi) that has the
  statements passes them on to phones by itself: the computer that made
  them does, others once they got them (catalog or stick).
- **A USB stick** made in the desktop app carries them.
- **Your catalog on the internet:** `publisher/keys.json` in the
  desktop app's folder (it holds no private key) has a `keys` list. Add
  every statement in it to the `keys` list of the `catalog.json` you
  publish, and never remove statements already there: a computer
  restored from a backup only knows its own new statements. Keep the
  file valid JSON. For a headless node, lychnion-data's
  `tool/records.dart catalog … --keys publisher/keys.json` does it for
  you. A catalog looks like this:

  ```json
  {
    "format": 2,
    "records": [ … ],
    "urls": { … },
    "keys": [ … the list from keys.json … ]
  }
  ```

Phones also keep a copy of your catalog they fetched earlier, so the
statements stay with them offline.

Older versions of the app do not know about replaced or revoked keys:
they show guides signed by your new key as having a bad signature, and
they keep trusting a revoked key. Ask people to update.

## Getting it to people

- **At a shelter:** the desktop app running as a base passes your guide
  to phones on its Wi-Fi. The base needs its own Wi-Fi (the computer's
  hotspot or a small router); shared and guest networks often block
  phones from reaching it.
- **On the internet:** a headless node (`lychnion_node` in
  [lychnion/lychnion](https://github.com/lychnion/lychnion/tree/main/packages/lychnion_node))
  serves your signed records and files on any web server. People follow
  your catalog with a link (`lychnion://catalog?…`).
- **Without any network:** copy to a USB stick in the desktop app
  (Settings → "Offline data" → "Download settings" →
  "Copy to a USB stick") and load it on another base.

How signing, versions and nodes work:
[how apps and data are distributed](https://github.com/lychnion/lychnion/blob/main/docs/distribution.md).

## Not yet

- Heading levels (a guide has one heading for each passage, so a smaller
  heading does not show the one above it)
- Text in pictures (scanned PDFs)
- Translation with a larger model
- A desktop window for the whole studio
- Publishing to your node from the studio
