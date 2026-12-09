# Release notes - 3.45.1-demo

Logged-in users now see a short note about each new release of the website. Close it with the X and it stays hidden until the next release.

## What's new
### Added
- Release banner for logged-in users, filled automatically from the release notes
- "Release banner" switch in the Banner control panel

## Technical detail
- eea.banner: @banner tells the frontend whether the release banner may be shown (ac3f118)
- volto-banner: the Volto server serves the release summary at /@@release-notes (b83e452)
