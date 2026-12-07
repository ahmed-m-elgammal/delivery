# Legal pages

Four standalone pages, ready to host at a public URL and link from Play Console.

| File | Language | Use |
| --- | --- | --- |
| `privacy-en.html` | English | Privacy policy URL |
| `privacy-ar.html` | Arabic | Privacy policy URL, Arabic listing |
| `account-deletion-en.html` | English | Account deletion URL |
| `account-deletion-ar.html` | Arabic | Account deletion URL |

Each page is self-contained: no fonts, scripts or styles are loaded from anywhere else, so any static host works (GitHub Pages, Netlify, Cloudflare Pages, an S3 bucket).

Two things to change before they go up:

1. `privacy@marketak.com` appears in both languages. It must be an address that receives mail.
2. The "last updated" date is 7 December 2026. Update it if the pages change.

Play requires the deletion page to be reachable without signing in, and to name the app or developer. Both are already true.
