# Plain loop handoff (2026-11-29, early morning)

## What the loop is

Claude works Plain's open GitHub issues, pull requests and branches one at a time until each is fixed, handled or merged into main, and stops to report anything it cannot prove safe. The restart prompt is at the bottom. Store submissions also wait on App Review's one-submission-a-week gate, so the loop cannot finish the store side on its own.

## Where things stand

- Main is at 2.4.0. Tags v1.0.0, v1.1.0 and v2.0.0 exist, and v2.0.0 has a GitHub release.
- The app shows as Plain. The store name is still Plaintxt (ASC 6809841903).
- App Store Connect, checked 2026-11-29: iOS and Mac 1.1.0 are READY_FOR_SALE. Builds 202611291140 (the 2.0.0 work) are uploaded for both platforms, but no version is in App Review because the weekly gate is blocked.
- License is Apache 2.0 (LICENSE and NOTICE). The privacy policy is at docs/PRIVACY.md and linked from the README and the landing.
- QA is done on this Mac and the iOS simulator. Samantha, served by Turing on port 8127, wrote a Fibonacci function through Cmd-K and the sidebar.
- Issues closed tonight: #13, #17, #18, #19, #24 and #26. #20 to #23, #25 and #27 closed earlier.
- Open issues: #16 (store support and marketing URLs for the next App Store version), plus the six mirrored from the roadmap today (#30 to #35). Tripwire closed #28 and #29 (CI failures for QA and Tests) at 11:55Z.
- Mirrored from the roadmap today: the App Review submission, the landing footer animation, the TUI, windowed large-file mode, the landing hero background and the iOS resolution note.
- No open pull requests. No branches are unmerged into main.
- Mobbin gap matrix: 4 of 10 rows done.

## Next, in order

1. Watch the Tests run on main (afa7ea2). If it goes red, reopen #28 or #29, or let tripwire file new ones.
2. Finish #16: store support and marketing URLs, filled in before the next App Store version goes in.
3. Submit iOS and Mac for App Review once the weekly gate opens. Send the newest build first, since the repo is already at 2.4.0.
4. Mobbin rows still open, daily-touch first: auto-close brackets and quotes (M), highlight the current line on the Mac (S), themes with a few named colour sets (M), regex in Find in Folder and on iPad (M), show invisibles and a page guide (S), open-file tabs on iPad (L).
5. Roadmap items with no issue work yet: windowed large-file mode, the TUI, and the landing footer animation.

## Restart prompt

```
/loop until all issues fixed, all prs handled safely, all branches merged into main, safely.
```
