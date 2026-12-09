# Changelog - 3.45.1-demo

## eea.banner (develop..release-banner)
- ac3f118 refactor: Plone only gates the release banner - refs #310310
- 3385a61 feat: read the release banner from the release-notes agent files
- 81358c7 refactor: drop the release banner dismiss days setting
- fecb12d refactor: show the release banner to authenticated users only
- 702004e feat: add release banner settings to @banner

## @eeacms/volto-banner (develop..release-banner)
- b83e452 feat: serve the release notes from the Volto server - refs #310310
- 999d67b feat: render generated release notes as text and refetch on login
- 8099c9b refactor: use a fixed 365-day lifetime for the release banner cookie
- 699ce7c refactor: show the release banner to authenticated users only
- e6d628f feat: add a separate ReleaseBanner with a dismiss cookie
