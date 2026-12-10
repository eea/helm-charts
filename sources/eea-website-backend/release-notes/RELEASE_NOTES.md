# Release notes - 1.98.1-demo

The Banner control panel has a new "Release banner" switch that lets administrators turn the release announcement for logged-in users on or off.

## What's new
### Added
- "Release banner" switch in the Banner control panel

## Technical detail
### Backend (eea-website-backend 6.1.6-2 → next)
- eea.banner: @banner tells the frontend whether the release banner may be shown (ac3f118)
- eea.banner: upgrade step 1.0 → 1.1 adds the "Release banner" switch
