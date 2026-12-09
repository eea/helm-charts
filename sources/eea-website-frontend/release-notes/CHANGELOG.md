# Changelog - 3.45.2-demo

## Backend: eea-website-backend (6.1.6-2 → next)
- ac3f118 eea.banner: Plone only gates the release banner - refs #310310
- 81358c7 eea.banner: drop the release banner dismiss days setting
- fecb12d eea.banner: show the release banner to authenticated users only
- 702004e eea.banner: add release banner settings to @banner

## Frontend: eea-website-frontend (7.6.2-beta.6 → next)
- b83e452 volto-banner: serve the release notes from the Volto server - refs #310310
- 999d67b volto-banner: render generated release notes as text and refetch on login
- 8099c9b volto-banner: use a fixed 365-day lifetime for the release banner cookie
- e6d628f volto-banner: add a separate ReleaseBanner with a dismiss cookie
