# Plain loop handoff (2026-12-15, evening)

## What the loop is

Claude takes Plain's roadmap one shippable minor at a time, from 3.5 to 4.0. Each minor is one row in docs/roadmap.md: built for Mac and iOS where it applies, tested, QA'd in the cloud on GitHub Actions, tagged and pushed. The loop does not submit to the App Store. Every submission waits for Joshua's yes, and App Review allows one submission a week.

The loop is paused, not live. It is paused to save weekly usage. Nothing is in flight.

## Where things stand

- Main is at 3.4.0 (commit a237dee), with the landing redone at 550636a just before it.
- 3.3.0 is live on iPhone and Mac. Apple approved it on 2026-12-02.
- 3.4.0 Replace in Folder is in: Shift-Command-H on the Mac. It previews every changed line, skips any file that changed since the preview, and can be undone. 81 tests pass on this Mac.
- CI at the last check (2026-12-15, evening): the cloud QA run (manual dispatch, run 49721978827) failed. GitHub Tests for 3.4.0 (a237dee) still running. Not green.
- The landing at plain.jaybulb.com uses Joshua Tree's layout in Plain's own colours, with shorter copy and a new share image.
- The App Store listing still shows the old name, Plaintxt. "Plain" was taken there, so the next submission needs a new store name.
- Open issues: #35 (the iOS resolution note), #37 (the stale store name), #38 (Product Hunt refresh), #39 (more settings), #40 (native C or C++ port), #41 (test Apple Intelligence and all models), #42 (landing spacing), #43 (landing screenshots as GIFs). #32 is closed because 3.3.0 was approved.

## Next, in order

1. Find out why the cloud QA run 49721978827 failed, then confirm GitHub Tests and QA are green for a237dee. Run `gh run list -L 4` in the plain repo. Do not call it green unless the run says success.
2. 3.5 Go to Definition (see the plan below).
3. 3.6 to 3.9 in docs/roadmap.md (git status in the Files tree, the diff view, the iPad folder, tabs and split panes), then 4.0 (the Agent proposes edits to several files at once).
4. Pick a new App Store name before the next submission.

## The 3.5 plan (not built yet)

- Command-click, and Control-Command-J from the keyboard.
- No stored index. Search the folder's code files on demand, in the background.
- A local variable above the caret in the same file wins, unless the word follows a dot.
- Otherwise, functions and types across the folder, then variables.
- Several matches show a native menu.
- Reuse Workspace.files, FolderReplace.openTexts and Workspace.open(path, line:).
- Use a click gesture recogniser that only accepts Command-clicks on the existing text view. Do not add a new editor layer.
- Put the tests in a new file. The pre-commit hook rejects files over 5,000 tokens.
- Add a step to .github/workflows/qa.yml.

## Restart prompt

```
/loop Build Plain (~/Documents/Code/plain) toward 4.0: one docs/roadmap.md minor per pass, starting at 3.5 Go to Definition. Each pass: build, test, push, confirm GitHub Tests are green, tick the roadmap. No App Store submissions. Stop at 4.0.
```
