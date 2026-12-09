# Release notes - 3.45.1-demo

Logged-in users now see a short note about each new release of the website. Close it with the X and it stays hidden until the next release.

## What's new
### Added
- Release banner for logged-in users, filled automatically from the release notes
- "Release banner" switch in the Banner control panel

## Technical detail
### Backend (eea-website-backend 6.1.6-2 → next)
- eea.banner: @banner tells the frontend whether the release banner may be shown (ac3f118)
- eea.banner: upgrade step 1.0 → 1.1 adds the "Release banner" switch
### Frontend (eea-website-frontend 7.6.2-beta.6 → next)
- volto-banner: the Volto server serves the release summary at /@@release-notes (b83e452)
- volto-banner: ReleaseBanner shows it to logged-in users, closable with X (e6d628f)
