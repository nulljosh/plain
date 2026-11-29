# Plain loop handoff (2026-11-29, afternoon)

## What the loop is

Claude works Plain's open GitHub issues, pull requests and branches one at a time until each is fixed, handled or merged into main, and stops to report anything it cannot prove safe. The restart prompt is at the bottom. Store submissions also wait on App Review's one-submission-a-week gate, so the loop cannot finish the store side on its own.

## Where things stand

- Main is at 2.4.0. Tags v1.0.0, v1.1.0 and v2.0.0 exist, and v2.0.0 has a GitHub release.
- The app shows as Plain. The store name is still Plaintxt (ASC 6809841903). The repo folder is plain, with the remote at nulljosh/plain.
- The docs page is live at plain.jaybulb.com/docs: start, shortcuts, AI providers, plain.json settings, CLI and how it is built. Both Docs links on the landing point there. The old plaintxt.jaybulb.com route is gone from wrangler.toml.
- App Store Connect, checked 2026-11-29: iOS and Mac 1.1.0 are READY_FOR_SALE. Builds 202611291140 (the 2.0.0 work) are uploaded for both platforms, but no version is in App Review because the weekly gate is blocked.
- License is Apache 2.0 (LICENSE and NOTICE). The privacy policy is at docs/PRIVACY.md and linked from the README and the landing.
- QA is done on this Mac and the iOS simulator. Samantha, served by Turing on port 8127, wrote a Fibonacci function through Cmd-K and the sidebar.
- Open issues: #32 (submit iOS and Mac for App Review), #33 (windowed large-file mode), #35 (the iOS resolution note). Closed this afternoon: #30, #31, #34 and #36.
- No open pull requests. No branches are unmerged into main.
- Mobbin gap matrix: 4 of 10 rows done.

## Next, in order

1. Watch CI on main (latest push 82dd4ac, the landing footer and the docs page). If it goes red, reopen #28 or #29, or let tripwire file new ones.
2. Submit iOS and Mac for App Review (#32) once the weekly gate opens. Send the newest build first, since the repo is already at 2.4.0.
3. Finish #35, the iOS resolution note.
4. Mobbin rows still open, daily-touch first: auto-close brackets and quotes (M), highlight the current line on the Mac (S), themes with a few named colour sets (M), regex in Find in Folder and on iPad (M), show invisibles and a page guide (S), open-file tabs on iPad (L).
5. Roadmap items with no issue yet: the TUI and the landing hero background.

## Restart prompt

```
/loop until all issues fixed, all prs handled safely, all branches merged into main, safely.
```
