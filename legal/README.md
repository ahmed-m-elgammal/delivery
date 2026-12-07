# The Marketak site

Static site published to Cloudflare Pages project `marketakapp` by
`.github/workflows/legal-pages.yml` on any push that touches `legal/`.
Live at https://marketakapp.pages.dev.

No build step, no JavaScript, no functions: every page answers cold on its own.

| Path | What it is |
| --- | --- |
| `index.html` | landing page, English |
| `ar/index.html` | landing page, Arabic, `dir="rtl"` |
| `privacy-en.html`, `privacy-ar.html` | privacy policy |
| `terms-en.html`, `terms-ar.html` | terms of use |
| `account-deletion-en.html`, `account-deletion-ar.html` | how to delete an account and data |
| `contact-en.html`, `contact-ar.html` | contact |
| `site.css` | the only stylesheet |
| `img/` | icon and app screenshots used on the landing pages |

Pages serves extensionless URLs and 308-redirects `*.html`, so cite
`/privacy-en`, not `/privacy-en.html`.

## The contact address is a placeholder

`hello@marketak.invalid` stands in for a real mailbox and `.invalid` cannot
receive mail. It appears in `privacy-en.html`, `privacy-ar.html`,
`account-deletion-en.html`, `account-deletion-ar.html`, `contact-en.html` and
`contact-ar.html`. Replace it in those six files before the address goes into
the Play listing.

## What the site claims

Only what the app does: cash on delivery, no wallet or card data, Google
sign-in, rider accounts created by staff, cancellation free before the shop
accepts an order, complaints within 24 hours. The terms name Egyptian law and
the courts of North Sinai. No numbers, ratings, user counts or testimonials.

## The screenshots are cropped fixture captures

The app screenshots in `img/` come from the fixture-seeded test build. The promo
card ("20% off delivery, code JAYLAK20") and the fixture vendor names (Abu Tarek
Restaurant, Zaghloul Market) are cropped out, not redrawn, so no false offer or
invented shop appears on the site. Retake them from a device build with real
data when one exists.
