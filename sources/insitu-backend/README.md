# COPERNICUS IN-SITU COMPONENT website backend - Plone 6

This chart deployes the COPERNICUS IN-SITU COMPONENT website backend app

## Values

| Key           | Type | Default | Description                       |
| ------------- | ---- | ------- | --------------------------------- |
| debug.enabled | bool | false   | Activate the Plone debug instance |

## Releases

### Version 6.89.0 - 25 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-9](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`8c9bd0a5d`](https://github.com/eea/helm-charts/commit/8c9bd0a5dc0a362242e99763af2851cdc227262c)]

### Version 6.88.0 - 23 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-8](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`c88d89498`](https://github.com/eea/helm-charts/commit/c88d89498fc9adf9e42a1f4da5aaeb1f57aedd3a)]

### Version 6.87.0 - 23 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-7](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`d28cb594c`](https://github.com/eea/helm-charts/commit/d28cb594c45b5dac75466d29bd4a969ab24322c7)]

### Version 6.86.0 - 22 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-6](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`0b0e6e8dd`](https://github.com/eea/helm-charts/commit/0b0e6e8dd6feb9c6fc14c2335fff3a3640023494)]

### Version 6.85.0 - 18 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-5](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3a6b15021`](https://github.com/eea/helm-charts/commit/3a6b150217716ee5b6ebdd95bdde9b062afd350b)]

### Version 6.84.0 - 17 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-4](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`5885ab8e7`](https://github.com/eea/helm-charts/commit/5885ab8e72ee715fc735593a57484a84bf7fb21b)]

### Version 6.83.0 - 17 December 2026
- Security: also refuse classic control panels without a separator (e.g. @@overview-controlpanel); Volto's /controlpanel route stays open

### Version 6.82.0 - 17 December 2026
- Security: refuse the common Plone/Zope admin paths (portal_modifier, portal_purgepolicy, portal_diff, portal_setup, acl_users, manage_*, control panels, maintenance, manage-* views, sentry, /admin) case-insensitively from a single server-snippet, before URI rewriting; serve only the exact Google verification file; refuse XML-RPC (ingress.blockXmlRpc, on by default)

### Version 6.81.0 - 17 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-3](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`83defd17c`](https://github.com/eea/helm-charts/commit/83defd17c34aa0db571e64483b5c8b3bc08f58e7)]

### Version 6.80.0 - 16 December 2026
- Security: deny /admin (classic Plone UI and ZMI) and, like eea-website, portal_setup, acl_users, manage_* and sentry views; refuse POST to @login, @users, reset-password and classic login forms through ++api++ (ingress.blockLocalLogin, on by default) so only Entra ID login is possible

### Version 6.79.0 - 16 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-2](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`e0a65f0f4`](https://github.com/eea/helm-charts/commit/e0a65f0f431c3393d6fdf93b4f508eb974133637)]

### Version 6.78.0 - 15 December 2026
- Automated release of [eeacms/insitu-backend:6.1.7-1](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`14706b15e`](https://github.com/eea/helm-charts/commit/14706b15e3b24e7371c03e6af5e0bcd2acc83c8f)]

### Version 6.77.0 - 15 December 2026
- Automated release of [eeacms/insitu-backend:6.1.6-4](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`8367924a7`](https://github.com/eea/helm-charts/commit/8367924a7af88a3b416b585e261dcd0c0051e063)]

### Version 6.76.1 - 15 December 2026
- Automated release of [eeacms/plone-varnish:9.1-2.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`fb1093844`](https://github.com/eea/helm-charts/commit/fb109384451ca58b2d0ead97b8d3bffde06ca855)]

### Version 6.76.0 - 14 December 2026
- chore(insitu-backend): harden pods (non-root, read-only root, no SA token), move credentials to a Secret (optional existingSecret), non-root Varnish with chart VCL, Ingress security headers, opt-in NetworkPolicy and /admin whitelist, /admin basic auth always on (fail closed), block anonymous @email-send and @email-notification, postfix 3.3.2, harden cis2import cron (calls Plone inside the cluster, token in the POST body, not in the URL), fix HPA target

### Version 6.75.0 - 14 December 2026
- Automated release of [eeacms/insitu-backend:6.1.6-3](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`4ea78b755`](https://github.com/eea/helm-charts/commit/4ea78b755362902d3efae0e55977b3f9f7c5100b)]

### Version 6.74.1 - 12 November 2026
- Automated release of [eeacms/plone-varnish:9.1-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`0bc263516`](https://github.com/eea/helm-charts/commit/0bc263516f5a72a9c46dddf19423c3e591957a41)]

### Version 6.74.0 - 12 November 2026
- Automated release of [eeacms/insitu-backend:6.1.6-2](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`d943a3cbe`](https://github.com/eea/helm-charts/commit/d943a3cbea7c637ad89e14ca74a6494dc8477ee5)]

### Version 6.73.1 - 11 November 2026
- Automated release of [eeacms/plone-varnish:8.0-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`2f47797d4`](https://github.com/eea/helm-charts/commit/2f47797d4b7ef7863792684c49fb6b6ea364ea29)]

### Version 6.73.0 - 10 November 2026
- Automated release of [eeacms/insitu-backend:6.1.6-1](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`73e75c31f`](https://github.com/eea/helm-charts/commit/73e75c31f633545c7903eceadbcb0db77b939e0c)]

### Version 6.72.1 - 10 November 2026
- fix(insitu-backend): block portal_modifier [Teodor Voicu - [`6d4099446`](https://github.com/eea/helm-charts/commit/6d40994462abb364b341ef96f68a848302001f49)]

### Version 6.72.0 - 30 October 2026
- Automated release of [eeacms/insitu-backend:6.1.5-1](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`6759dd8b7`](https://github.com/eea/helm-charts/commit/6759dd8b7512aaabedba14e22fba6f7fdf860ad6)]

### Version 6.71.0 - 30 October 2026
- Automated release of [eeacms/insitu-backend:6.1.4-27](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`db9b89070`](https://github.com/eea/helm-charts/commit/db9b890708a9562022d7bb40de5f1a0267cbdf51)]

### Version 6.70.0 - 02 October 2026
- Automated release of [eeacms/insitu-backend:6.1.4-26](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`e9f9e6a9`](https://github.com/eea/helm-charts/commit/e9f9e6a9c0df704334d71753c7bff9fe68ea401b)]

### Version 6.69.0 - 01 October 2026
- Automated release of [eeacms/insitu-backend:6.1.4-25](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`9699dc3e`](https://github.com/eea/helm-charts/commit/9699dc3e5dc9df5819a5c49df1b0c5572cf8d5d7)]

### Version 6.68.0 - 29 September 2026
- Automated release of [eeacms/insitu-backend:6.1.4-24](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`74e00e0c`](https://github.com/eea/helm-charts/commit/74e00e0c04e337a3f7a992dbdd3ad00444576b16)]

### Version 6.67.0 - 26 September 2026
- Automated release of [eeacms/insitu-backend:6.1.4-23](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3099b859`](https://github.com/eea/helm-charts/commit/3099b8597774823f57318d765f0e79328681605b)]

### Version 6.66.0 - 18 September 2026
- Automated release of [eeacms/insitu-backend:6.1.4-22](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`c0584aaf`](https://github.com/eea/helm-charts/commit/c0584aafd74335526ef44cb32aa74c67c05bc279)]

### Version 6.65.0 - 20 August 2026
- Automated release of [eeacms/insitu-backend:6.1.4-21](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`a6b0c3f6`](https://github.com/eea/helm-charts/commit/a6b0c3f6b66d134b83aea5662ba8174f4d63373e)]

### Version 6.64.0 - 19 August 2026
- Automated release of [eeacms/insitu-backend:6.1.4-20](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`da91fc4d`](https://github.com/eea/helm-charts/commit/da91fc4de17aaf0d2e6fc9fa3dac5cd4b99b4455)]

### Version 6.63.0 - 18 August 2026
- Added basic auth to admin [Teodor Voicu - [`0037ed08`](https://github.com/eea/helm-charts/commit/0037ed08928c676e8c28c5c67b263723d8791fcb)]

### Version 6.62.0 - 08 August 2026
- Automated release of [eeacms/insitu-backend:6.1.4-19](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`8cbd19b9`](https://github.com/eea/helm-charts/commit/8cbd19b9bb8f962ec1557e1715a22c3a8ef507aa)]

### Version 6.61.0 - 07 August 2026
- Automated release of [eeacms/insitu-backend:6.1.4-18](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`e0eec44b`](https://github.com/eea/helm-charts/commit/e0eec44b6d36bd2e89b37b6f7ab0cb18cc39436e)]

### Version 6.60.0 - 06 August 2026
- Automated release of [eeacms/insitu-backend:6.1.4-17](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`297dafb0`](https://github.com/eea/helm-charts/commit/297dafb06ed428963bdff85cd3f81ef0ec24006f)]

### Version 6.59.0 - 29 July 2026
- Automated release of [eeacms/insitu-backend:6.1.4-16](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`cda27edc`](https://github.com/eea/helm-charts/commit/cda27edc00945ebfcfb456e6bbb7aa4e58dc4bfd)]

### Version 6.58.0 - 14 July 2026
- Automated release of [eeacms/insitu-backend:6.1.4-15](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`1e0fa38f`](https://github.com/eea/helm-charts/commit/1e0fa38fe02b7591c71e349df7da7c6b9679517a)]

### Version 6.57.0 - 14 July 2026
- Automated release of [eeacms/insitu-backend:6.1.4-14](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3c989237`](https://github.com/eea/helm-charts/commit/3c989237c9c2b877c96f9e609f3c9601d18f0d1d)]

### Version 6.56.0 - 11 July 2026
- Automated release of [eeacms/insitu-backend:6.1.4-13](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`9a6acebe`](https://github.com/eea/helm-charts/commit/9a6acebe37282125cc9d66aaba3571f611403e07)]

### Version 6.55.0 - 07 July 2026
- Automated release of [eeacms/insitu-backend:6.1.4-12](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`b608e022`](https://github.com/eea/helm-charts/commit/b608e022e956c767dcd3404143349bc79cbb3b52)]

### Version 6.54.0 - 05 July 2026
- Automated release of [eeacms/insitu-backend:6.1.4-11](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`9b9d62c4`](https://github.com/eea/helm-charts/commit/9b9d62c4967e2edc1deba9be635b3705d09c4929)]

### Version 6.53.0 - 25 June 2026
- Automated release of [eeacms/insitu-backend:6.1.4-10](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`66f8ef6d`](https://github.com/eea/helm-charts/commit/66f8ef6ddffefe32f0eb48e49424b77887f844ce)]

### Version 6.52.0 - 24 June 2026
- Automated release of [eeacms/insitu-backend:6.1.4-9](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`21df1da0`](https://github.com/eea/helm-charts/commit/21df1da0aa2d7b5e8dfc3c74002a7ebd5c5cec1b)]

### Version 6.51.1 - 16 June 2026
- fix cronjobs [Dobricean Ioan Dorian - [`12776faa`](https://github.com/eea/helm-charts/commit/12776faa68a1ee7f0638cd580f297edc1c4f5dba)]

### Version 6.51.0 - 09 June 2026
- Automated release of [eeacms/insitu-backend:6.1.4-7](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`46533af4`](https://github.com/eea/helm-charts/commit/46533af41e0db485eb11bbafb5bcb09de86fff91)]

### Version 6.50.0 - 04 June 2026
- Automated release of [eeacms/insitu-backend:6.1.4-6](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`004df996`](https://github.com/eea/helm-charts/commit/004df996b9d402f77d739134be753c55b86eb4fe)]

### Version 6.49.0 - 27 May 2026
- Automated release of [eeacms/insitu-backend:6.1.4-5](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`7a544428`](https://github.com/eea/helm-charts/commit/7a54442893a3c5bc2ac71a66b59a8be75b6159ca)]

### Version 6.48.0 - 22 May 2026
- Automated release of [eeacms/insitu-backend:6.1.4-4](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`f5743d97`](https://github.com/eea/helm-charts/commit/f5743d97365d152314147c3442a2b5e98e0333a1)]

### Version 6.47.0 - 08 May 2026
- Automated release of [eeacms/insitu-backend:6.1.4-3](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3d31b4d7`](https://github.com/eea/helm-charts/commit/3d31b4d790bf299ff9deb6ff23fbaf8650acad38)]

### Version 6.46.0 - 29 April 2026
- Automated release of [eeacms/insitu-backend:6.1.4-2](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`fe334aaf`](https://github.com/eea/helm-charts/commit/fe334aaf075a9ad809c3720ead0fbc010e13d99b)]

### Version 6.45.0 - 29 April 2026
- Automated release of [eeacms/insitu-backend:6.1.4-1](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`771992cf`](https://github.com/eea/helm-charts/commit/771992cfebf937f47d7627543a23b9643159a77f)]

### Version 6.44.0 - 22 April 2026
- Automated release of [eeacms/insitu-backend:6.1.3-17](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`34798521`](https://github.com/eea/helm-charts/commit/347985213f7264ac22a147917ff804570a1e25d6)]

### Version 6.43.0 - 18 April 2026
- Automated release of [eeacms/insitu-backend:6.1.3-16](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3b8acca6`](https://github.com/eea/helm-charts/commit/3b8acca653485a2fadc2860e708e304b93771985)]

### Version 6.42.0 - 17 April 2026
- Automated release of [eeacms/insitu-backend:6.1.3-15](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3bff6a6b`](https://github.com/eea/helm-charts/commit/3bff6a6b2d2854030bcfc2eb58618a632b79e778)]

### Version 6.41.0 - 16 April 2026
- Automated release of [eeacms/insitu-backend:6.1.3-14](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`1ec40c80`](https://github.com/eea/helm-charts/commit/1ec40c80a4fb0549af8c7452ff45484ba25f9175)]

### Version 6.40.0 - 15 April 2026
- Automated release of [eeacms/insitu-backend:6.1.3-13](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`040b4537`](https://github.com/eea/helm-charts/commit/040b4537b510d3f252466514e69571f8e0281d73)]

### Version 6.39.0 - 26 March 2026
- Automated release of [eeacms/insitu-backend:6.1.3-12](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`a0b331cd`](https://github.com/eea/helm-charts/commit/a0b331cdc0f5597bdd0d6a67e91a888fa6ac7175)]

### Version 6.38.0 - 07 March 2026
- Automated release of [eeacms/insitu-backend:6.1.3-11](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`55cad729`](https://github.com/eea/helm-charts/commit/55cad729e0170d21830acc3b0e7a569f016f8f5b)]

### Version 6.37.0 - 26 February 2026
- Automated release of [eeacms/insitu-backend:6.1.3-9](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`724428e6`](https://github.com/eea/helm-charts/commit/724428e6e405848cfffd5620b12b2ef9112bf11f)]

### Version 6.36.0 - 06 February 2026
- Automated release of [eeacms/insitu-backend:6.1.3-8](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`359ba36e`](https://github.com/eea/helm-charts/commit/359ba36e08873038f0cecc90596ac5fc167b7e70)]

### Version 6.35.0 - 04 February 2026
- Automated release of [eeacms/insitu-backend:6.1.3-7](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`e11d17ea`](https://github.com/eea/helm-charts/commit/e11d17eac8df2555f98b2dc011a2a7a34ce2a361)]

### Version 6.33.0 - 28 January 2026
- Automated release of [eeacms/insitu-backend:6.1.3-6](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`b2841f39`](https://github.com/eea/helm-charts/commit/b2841f3950fd7f3463ee8f8afadc4d2f206dfd89)]

### Version 6.32.0 - 28 January 2026
- Automated release of [eeacms/insitu-backend:6.1.3-5](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`9dc591e2`](https://github.com/eea/helm-charts/commit/9dc591e2c15eee99b71db408c6fb2ab1d4369767)]

### Version 6.31.1 - 19 January 2026
- Automated release of [eeacms/plone-varnish:7.7-1.2](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`e1f4203e`](https://github.com/eea/helm-charts/commit/e1f4203e23e536bdf752bd5b916d46a0900db5b1)]

### Version 6.31.0 - 23 December 2025
- Automated release of [eeacms/insitu-backend:6.1.3-4](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`35e86034`](https://github.com/eea/helm-charts/commit/35e86034d01ed99f77c47d0cdb85329babfe81f7)]

### Version 6.30.0 - 22 December 2025
- Automated release of [eeacms/insitu-backend:6.1.3-3](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`d6d0542a`](https://github.com/eea/helm-charts/commit/d6d0542a8aaf70dc52b5952f81181b5d4cda9fe3)]

### Version 6.29.0 - 22 December 2025
- Automated release of [eeacms/insitu-backend:6.1.3-2](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`26279599`](https://github.com/eea/helm-charts/commit/26279599aaa399a8685b0c19271ed29a12898afe)]

### Version 6.28.0 - 20 December 2025
- Automated release of [eeacms/insitu-backend:6.1.3-1](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`d4b77e02`](https://github.com/eea/helm-charts/commit/d4b77e024f5ff3d013db5b1e2b02de552f58fe53)]

### Version 6.27.1 - 18 December 2025
- Release of dependent chart postfix:3.2.0 [EEA Jenkins - [`2c6421ec`](https://github.com/eea/helm-charts/commit/2c6421ec6e0c6c90710b4d5ed0aa9aa896f6e68a)]

### Version 6.27.0 - 25 October 2025
- Automated release of [eeacms/insitu-backend:6.0.15-36](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`a365b4ca`](https://github.com/eea/helm-charts/commit/a365b4cab6b1cd25b976423d4993c985733ccc07)]

### Version 6.26.0 - 24 October 2025
- Automated release of [eeacms/insitu-backend:6.0.15-35](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3a1b2352`](https://github.com/eea/helm-charts/commit/3a1b2352ff304dee0216608393a05c9ecb750391)]

### Version 6.25.0 - 08 October 2025
- Automated release of [eeacms/insitu-backend:6.0.15-34](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`1b504148`](https://github.com/eea/helm-charts/commit/1b5041486fcb2fa8e4687271bdea54cf6f4b9089)]

### Version 6.24.0 - 28 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-33](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`20734e14`](https://github.com/eea/helm-charts/commit/20734e14af04e5ca4cf857aede4589826e7432bb)]

### Version 6.23.0 - 27 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-32](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`a5ade721`](https://github.com/eea/helm-charts/commit/a5ade72196dfb20872b9560f18cf289fbc60e849)]

### Version 6.22.0 - 27 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-31](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`b9eef54a`](https://github.com/eea/helm-charts/commit/b9eef54a23b144c7206aa51edefbd77bafcc8d15)]

### Version 6.21.1 - 25 August 2025
- Release of dependent chart postfix:3.1.0 [EEA Jenkins - [`cf107d47`](https://github.com/eea/helm-charts/commit/cf107d47a0ba2009d8d6c1bb3fabd4f742dc6889)]

### Version 6.21.0 - 20 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-30](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`b94d9a85`](https://github.com/eea/helm-charts/commit/b94d9a85dc41038838e2bd396ff959a8578ca82d)]

### Version 6.20.0 - 20 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-29](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`2090311c`](https://github.com/eea/helm-charts/commit/2090311c326caa2679d327f9dad0a029b6a7830c)]

### Version 6.19.0 - 13 August 2025
- Automated release of [eeacms/insitu-backend:6.0.16-beta.3](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`611adc46`](https://github.com/eea/helm-charts/commit/611adc465187fe69cb9388707c4295a9c47b7b19)]

### Version 6.18.0 - 11 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-28](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`553f2f2d`](https://github.com/eea/helm-charts/commit/553f2f2d1a86e3216e6cbd78a7a6ec9b54fa8855)]

### Version 6.17.0 - 11 August 2025
- Automated release of [eeacms/insitu-backend:6.0.16-beta.1](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`8067058e`](https://github.com/eea/helm-charts/commit/8067058ec8e30e277b764e6e61e92963b9f7b1c6)]

### Version 6.16.0 - 05 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-27](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`634ec35d`](https://github.com/eea/helm-charts/commit/634ec35d7b11daf10ede3c1cf0c0bdcf6ec4fc7c)]

### Version 6.15.0 - 05 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-26](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`8dcbd183`](https://github.com/eea/helm-charts/commit/8dcbd183d2b338b9257bcc40e552c449b3a67954)]

### Version 6.14.0 - 01 August 2025
- Automated release of [eeacms/insitu-backend:6.0.15-25](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`7799f933`](https://github.com/eea/helm-charts/commit/7799f933e0bae7ecbf623a822f5988d5d698cb2a)]

### Version 6.13.1 - 01 August 2025
- Automated release of [eeacms/plone-varnish:7.7-1.1](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`7df7fdbb`](https://github.com/eea/helm-charts/commit/7df7fdbbfba6ad201bc837c193abe474093de2f6)]

### Version 6.13.0 - 28 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-24](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`4d207fa2`](https://github.com/eea/helm-charts/commit/4d207fa202c602ae0a9f28244c2ed57ab50ac940)]

### Version 6.12.0 - 28 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-23](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`c68f2907`](https://github.com/eea/helm-charts/commit/c68f2907c15a4e2713519dd87a9ec6e116ee1432)]

### Version 6.11.0 - 28 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-22](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`133f6bd5`](https://github.com/eea/helm-charts/commit/133f6bd5b5064554c60bd07f26883e200c63a2a4)]

### Version 6.10.0 - 24 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-21](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`3352088c`](https://github.com/eea/helm-charts/commit/3352088c0c01505b217a1ed417cae53ee46e36d3)]

### Version 6.9.0 - 24 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-20](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`ccc00e81`](https://github.com/eea/helm-charts/commit/ccc00e814d8e7c28a8ffc3fbdbdb77c40ddc7b7b)]

### Version 6.8.0 - 23 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-19](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`f2bdb5d8`](https://github.com/eea/helm-charts/commit/f2bdb5d8c26ce1ca24fc1f4859b829742b2df02e)]

### Version 6.7.0 - 23 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-18](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`c2d56813`](https://github.com/eea/helm-charts/commit/c2d56813cfea3c066a62a41defd4c8f2499d718a)]

### Version 6.6.0 - 23 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-17](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`4e22ecc0`](https://github.com/eea/helm-charts/commit/4e22ecc0ffa1b8f0d7f035ad0c0c31ad8d4c0f87)]

### Version 6.5.0 - 23 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-16](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`eb878f67`](https://github.com/eea/helm-charts/commit/eb878f67976dfe45ddb3ffd21f566a8b3d33a741)]

### Version 6.4.0 - 23 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-15](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`2edf2859`](https://github.com/eea/helm-charts/commit/2edf285967bd98cc3f8269165f0235e5f478567b)]

### Version 6.3.0 - 23 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-14](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`93cc03dd`](https://github.com/eea/helm-charts/commit/93cc03dd1827576bc5d31876e879b1a2b8e0d2b9)]

### Version 6.2.0 - 22 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-13](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`2e289cfa`](https://github.com/eea/helm-charts/commit/2e289cfa38c777b3fbd297df8ee05ee65ae5b3e0)]

### Version 6.1.0 - 15 July 2025
- Automated release of [eeacms/insitu-backend:6.0.15-12](https://github.com/eea/insitu-backend/releases) [EEA Jenkins - [`f77ca804`](https://github.com/eea/helm-charts/commit/f77ca80485a9dd7056d00d8219df82d0e567c309)]

### Version 6.0.15

- Initial release.