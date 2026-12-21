# uklive-banners

The live advert banners for uklotterylive.com and euromillionslive.com.

| File | Slot | Size |
|---|---|---|
| `uk/main.jpg`, `euro/main.jpg` | main banner (images/mainads) | 620×200 |
| `uk/Ad2.jpg`, `euro/Ad2.jpg` | sidebar 2 (images/ads2) | 180×300 |
| `uk/Ad3.jpg`, `euro/Ad3.jpg` | sidebar 3 (images/ads3) | 180×300 |

How it works:
1. Replace a file here.
2. Run `python3 make-manifest.py`, which checks the sizes and writes the fingerprints.
3. Commit and push to `main`.

Within 5 minutes, `server/Sync-Banners.ps1` on the live server copies the changed files into place. It backs up the old file outside the web root first. It only ever writes those three file names, and only if the size and fingerprint are right. The image folders are set to no-cache, so visitors see the new banner straight away.
