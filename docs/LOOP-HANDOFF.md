# Plain loop handoff (2026-11-29, afternoon)

## What the loop is

Claude takes Plain's roadmap one shippable minor at a time, from 3.4 to 5.0 and then to 10.0. Each minor is one row in docs/roadmap.md: built for Mac and iOS where it applies, tested, QA'd in the cloud on GitHub Actions, tagged and pushed. Store submissions also wait on App Review's one-submission-a-week gate, so the loop cannot finish the store side on its own.

## Where things stand

- Main is at 3.3.0 (commit 7aebdb9). Tags v2.5.0 and v3.3.0 have GitHub releases.
- Shipped since 2.4: regex in Find in Folder (2.6), themes (2.7), auto-closing brackets (2.8), a Mac editor on a native text view (2.9), a macOS 14 and iOS 17 floor (3.0), current line highlight (3.1), invisibles and a page guide (3.2), and big files that keep their colour (3.3, closes #33).
- Fixed: typing in new windows went nowhere because the folder-tree list had taken focus.
- CI: every push gets its own run. Cloud QA checks typing, saving, the folder tree and bracket pairing. It runs on macOS 15 because GitHub has retired its macOS 14 runners.
- Landing and docs are refreshed, and the footer animation is redone (closes #30).
- App Store Connect, checked 2026-11-29: iOS and Mac 1.1.0 are READY_FOR_SALE. Builds 202611291140 (the 2.0.0 work) are uploaded, but no version is in App Review because the weekly gate is blocked.
- Open issues: #32 (submit iOS and Mac for App Review) and #35 (the iOS resolution note). Closed: #16, #30, #31, #33, #34 and #36.
- No open pull requests. No branches are unmerged into main.
- Mobbin gap matrix: all rows but open-file tabs on iPad are done (that one is 3.9).

## Next, in order

1. 3.4 Replace in Folder: preview every change, then apply as one undoable step per file.
2. 3.5 to 3.9 in docs/roadmap.md (Go to Definition, git status in the tree, the diff view, iPad folder, tabs and split panes), then the 4.x Agent rows and 5.0.
3. #32: submit iOS and Mac for App Review once the weekly gate opens. Send the newest build first, since the repo is at 3.3.0.
4. #35: finish the iOS resolution note.

## Restart prompt

```
/loop to version 5 then 10. Build out docs/roadmap.md and clean it up first: organize it into a versioned plan (3.x to 5.0, then to 10.0), each minor one shippable row.
```
