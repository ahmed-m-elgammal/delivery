# Legal pages (public site)

Plain static HTML for the two URLs Google Play requires on the store listing:

- `https://marketak-legal.pages.dev/privacy` - the privacy policy, English and Arabic on one page
- `https://marketak-legal.pages.dev/delete-account` - how to delete an account, from inside the app and by email

No build step, no JavaScript, no external assets: three HTML files and inline CSS.

## Source of truth

The policy text is the app's own copy, `packages/legal/assets/legal/privacy.en.md`
and `privacy.ar.md`, which the app bundles and shows under Profile. `privacy.html`
here is that same text rendered, so **change both together** or the page and the
in-app copy drift apart. `delete-account.html` is written here and mirrors
sections 9, 10 and 11 of the policy.

Contact address on both pages: `ahmedmelgammal6@gmail.com`.

## Deploy

`.github/workflows/legal-site.yml` publishes this directory to the Cloudflare
Pages project `marketak-legal` on any push to `main` that touches `legal-site/`,
or by hand from the Actions tab. The workflow fails if a page is missing or if
either page has lost the contact address, and it checks both URLs answer 200
after the deploy.

The project is separate from `marketak-dashboard-prod` on purpose: that site's
SPA fallback rewrites unknown paths to the admin app, which would swallow these
routes.
