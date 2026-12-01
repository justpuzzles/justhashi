# Next release: move the web addresses

On 2026-11-10 the code moved to **github.com/justpuzzles/justhashi**. The old
repo **kkai/justhashi** stays, only to serve the pages the live app and its App
Store listing point at. Don't delete it: that would take
kaikunze.de/justhashi/ offline.

Not done in 1.3 (justpuzzles.app/hashi/privacy/ was 404 on 2026-12-02). In the next release, once the app's page exists at justpuzzles.app/hashi/
(see "Websites" in the workspace README):

- [ ] ASC version: Support URL and Marketing URL
      kaikunze.de/justhashi/ → https://justpuzzles.app/hashi/
- [ ] ASC App Information: Privacy Policy URL
      kaikunze.de/justhashi/justhashi-privacy.html → https://justpuzzles.app/hashi/privacy/
- [ ] In-app links (Settings / About) that still say kaikunze.de/justhashi/
- [ ] After that release is live: turn kkai/justhashi's gh-pages into
      redirects to the new pages (old binaries keep their links), then
      archive kkai/justhashi.

Local clones have two remotes: `origin` (justpuzzles, code) and `kaikunze`
(kkai, the old pages). Push code to `origin` only.

# 1.3: iPhone Duo (branch `duo`, draft 2026-11-21) — shipped in 1.3 (9), see SUBMISSION-1.3.md

Version 1.3 (build 9) on iPhone and iPad. Not uploaded.
Screenshots: `AppStore/screenshots/duo-upload/`, numbered in display order (inner light portrait + landscape, outer light, inner dark, outer dark; Medium · Hard, seeded records). Upload: `studio/appstoreconnect/tools/duo_record.py hashi` (see `studio/appstoreconnect/screenshots/DUO-MANIFEST.md`).

What's New (draft):

> Made for iPhone Duo. Open it and the sea gets room: the board fills the screen, Undo and Hint move to two big buttons along the bottom edge, and a card counts your bridges. Turned sideways, your best time, streak and next lesson sit in a column beside the board. Fold it and the board stays clear of the fold; close it mid-puzzle and keep going on the outside screen. On iPad, Undo and Hint now sit at the bottom too.

