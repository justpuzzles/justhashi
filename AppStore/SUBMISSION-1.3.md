# Just Hashi 1.3 (9): iOS, Mac, Apple TV, Vision Pro

Branch `release-1.3` = `duo` + `keyboard-ipad` (committed 2026-12-02) +
`multiplatform` + trial mode, marks and the review prompt. Local, not pushed.
Staged 2026-12-02 with `AppStore/stage-1.3.py` (steps create, text, attach,
shots, gate, status). Nothing submitted.

| Platform | Version id | Build | Draft review submission | Gate |
|---|---|---|---|---|
| IOS | d86b3451-8733-4d5d-baf8-59235c118163 | 1.3 (9) bbdeaad9-8b35-46f3-8edb-1c3d03b2058d | 9386a1fc-c193-40d2-b6aa-6e8c0525c204 | passed |
| MAC_OS | 9d2e0e02-d811-491c-a422-4e5b3b6e3a18 | 1.3 (9) aec749f9-5423-4bfc-90c4-97efc108c1e1 | 1b3765bb-a5a0-4f1a-8471-32f301b10421 | passed |
| TV_OS | 8787e8f0-8bb2-4684-9d3b-3fc81209af54 | 1.3 (9) 7fe4fb80-b7f9-46d3-b00a-0ae25c8691c1 | 3666088b-bbaa-4612-8e9e-d0801dad9487 | passed |
| VISION_OS | b2040c38-0a72-4df6-9404-ceb2d87b50fa | 1.3 (9) 91050593-ccec-4825-909c-5f9d2b38a4e9 | 3354571a-2c46-4e8a-90d3-d6cb41db9d31 | passed |

Before 1.3: iOS 1.1 (5), Mac/TV/Vision 1.2 (8), all READY_FOR_SALE.

## In the release

- Trial mode (paid), "no bridge here" marks (free, not on Apple TV), review
  prompt (not on Apple TV), iPhone Duo layout, iPad hardware keyboard, and on
  iOS everything from 1.2 that iOS never got (PuzzleKit daily/streak/save
  slots, the purchase-refresh fix).

## Done

- Versions created (release after approval), description (trial mode and
  marks; Apple TV without marks), keywords (title/subtitle words dropped:
  `hashiwokakero,bridge,logic puzzle,brain training,number,island,japanese,daily,offline,tutorial,relax`),
  What's New per platform (`metadata/whatsnew-1.3-*.txt`), review notes =
  the previous version's per-platform notes without "NEW IN 1.1" plus
  `metadata/review-notes-1.3-addendum.txt` (the flask is the purchase path).
- Screenshots: Duo set (5) via `duo_record.py hashi`; trial shot second in the
  iPhone 6.5" set (`screenshots/iphone-65/light-02b-trial.png`). The rest
  carried over.
- Builds archived with `build/archive-1.3-9.sh` (ignored), uploaded, VALID,
  attached. URLs stay on kaikunze.de/justhashi/ (justpuzzles.app/hashi/privacy/ 404).

## Tests

202 unit tests (iPhone and iPad 18.5), 184 on the Mac, 8 accessibility audits
and the keyboard UI test on iPad, tvOS and visionOS build. Seen in the
simulator: trial (light, dark), marks, the free-tier flask opening the paywall.

## Left for Kai

1. Real iPad with a keyboard: arrows, Space, Esc, ⌘Z, ⇧⌘H, and Shift+arrow
   marks (simulators can't sign keyboards off).
2. Look at trial mode on the Mac (Game menu) and Apple TV (sidebar button);
   not driven by hand here.
3. Say "submit Hashi" to send all four drafts.
4. After release: merge `release-1.3` into main, push to origin.

## Submitted 2026-12-02

All four drafts submitted (WAITING_FOR_REVIEW), release AFTER_APPROVAL. After release: merge release-1.3 into main and push.
