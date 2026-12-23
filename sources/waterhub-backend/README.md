# WaterHub backend - Plone 6

This chart deploys the Copernicus Thematic Water Hub backend (eeacms/waterhub-backend).

Deploy in the same namespace as `plone-postgres`, `waterhub-backend` and `waterhub-frontend`.

## Releases

### Version 0.11.0 - 23 December 2026
- Automated release of [eeacms/waterhub-backend:6.1.7-6](https://github.com/eea/waterhub-backend/releases) [EEA Jenkins - [`53e73215b`](https://github.com/eea/helm-charts/commit/53e73215b53652a448bc082388cfdb987927744a)]

### Version 0.10.0 - 22 December 2026
- Automated release of [eeacms/waterhub-backend:6.1.7-5](https://github.com/eea/waterhub-backend/releases) [EEA Jenkins - [`ee51d14cc`](https://github.com/eea/helm-charts/commit/ee51d14cc49f477687a93d48fec47faf35e4fe88)]

### Version 0.9.0 - 18 December 2026
- Security: remove the /admin Ingress (classic Plone UI and ZMI) and its basic auth Secret, with the nginx.basicAuth, ingress.adminSourceRange and ingress.rateLimit.admin values; /admin stays refused with 403 through ingress.blockedPaths

### Version 0.8.0 - 18 December 2026
- Automated release of [eeacms/waterhub-backend:6.1.7-4](https://github.com/eea/waterhub-backend/releases) [EEA Jenkins - [`4f377006f`](https://github.com/eea/helm-charts/commit/4f377006f66cd9b04e7f5e93f303c4581bb072dd)]

### Version 0.7.0 - 18 December 2026
- Security: refuse the common Plone/Zope admin paths (portal_modifier, portal_purgepolicy, portal_diff, portal_setup, acl_users, manage_*, control panels with or without a separator, maintenance, manage-* views, sentry, /admin) case-insensitively from a single server-snippet, before URI rewriting; Volto's /controlpanel route stays open; serve only the exact Google verification file; refuse XML-RPC (ingress.blockXmlRpc, on by default)

### Version 0.6.0 - 17 December 2026
- Security: deny /admin (classic Plone UI and ZMI) and, like eea-website, portal_modifier, portal_setup, acl_users, manage_* and sentry views (ingress.blockedPaths); refuse POST to @login, @users, reset-password and classic login forms through ++api++ (ingress.blockLocalLogin, on by default) so only Entra ID login is possible; hide internal Zope/Varnish headers and add HSTS preload and Permissions-Policy on the backend ingresses

### Version 0.5.0 - 17 December 2026
- Automated release of [eeacms/waterhub-backend:6.1.7-3](https://github.com/eea/waterhub-backend/releases) [EEA Jenkins - [`ac14fe0d0`](https://github.com/eea/helm-charts/commit/ac14fe0d09eb2d1b40a52c87ed1778b89df512cf)]

### Version 0.4.0 - 16 December 2026
- Automated release of [eeacms/waterhub-backend:6.1.7-2](https://github.com/eea/waterhub-backend/releases) [EEA Jenkins - [`6a042d780`](https://github.com/eea/helm-charts/commit/6a042d7805bb22828071ec35a366327015de947f)]

### Version 0.3.0 - 15 December 2026
- Automated release of [eeacms/waterhub-backend:6.1.7-1](https://github.com/eea/waterhub-backend/releases) [EEA Jenkins - [`43065d381`](https://github.com/eea/helm-charts/commit/43065d3813e39915ba9cf36eca0ec72f8a49d487)]

### Version 0.2.2 - 15 December 2026
- Automated release of [eeacms/plone-varnish:9.1-2.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`b0dcffce2`](https://github.com/eea/helm-charts/commit/b0dcffce2ca1516e93866a56147f12a9f09f3282)]

### Version 0.2.1 - 19 November 2026
- Keep credentials out of the pod spec: chart-managed Secret from values, existingSecret overrides it [Mihai Dobrescu - [`7f59df36f`](https://github.com/eea/helm-charts/commit/7f59df36f9be50f77a29ebd00efca7683cc34e0c)]

### Version 0.2.0 - 19 November 2026
- Automated release of [eeacms/waterhub-backend:6.1.4-4](https://github.com/eea/waterhub-backend/releases) [EEA Jenkins - [`a931c5561`](https://github.com/eea/helm-charts/commit/a931c556108dc60c1360b0f1a6562d8f3ca6a70c)]

### Version 0.1.7 - 18 November 2026
- Ingress hardening: security headers on backend ingresses, fix frontend header quoting, CSP report-only, rate limiting [Mihai Dobrescu - [`fc4ea4787`](https://github.com/eea/helm-charts/commit/fc4ea478768e94fc0d6d522c5dd15ba0f0c5e75c)]

### Version 0.1.6 - 18 November 2026
- Add NetworkPolicies restricting traffic between ingress, varnish, plone and volto [Mihai Dobrescu - [`4128d2591`](https://github.com/eea/helm-charts/commit/4128d25910d33151bd959627f803759e6bd347ad)]

### Version 0.1.5 - 18 November 2026
- Pod hardening: disable service account token automount, add non-root securityContext [Mihai Dobrescu - [`542300d76`](https://github.com/eea/helm-charts/commit/542300d760aa48e69bf1a2d39827c170c003d100)]

### Version 0.1.4 - 18 November 2026
- Make links.database and links.memcached optional for same-namespace plone-postgres [Mihai Dobrescu - [`ca7ecd6b5`](https://github.com/eea/helm-charts/commit/ca7ecd6b58fe6fd0e533312fc8d0054f873191ce)]

### Version 0.1.3 - 18 November 2026
- Release eeacms/waterhub-backend:6.1.4-3; use waterhub as Plone site id, restore STATIC_BANNER_ENABLED_waterhub [Mihai Dobrescu - [`e3f1ba8e9`](https://github.com/eea/helm-charts/commit/e3f1ba8e986c81a9c854d74530c47cb84427eb18)]

### Version 0.1.2 - 16 November 2026
- Security hardening: ClusterIP-only services, /admin exposed only behind Basic Auth, remove advisory-board Google verification and Sentry Expect-CT defaults [Mihai Dobrescu - [`10daa5e4b`](https://github.com/eea/helm-charts/commit/10daa5e4be52446f9ce9fbac88ace0dedd98ea21)]

### Version 0.1.1 - 16 November 2026
- Load credentials from an existing Secret [Mihai Dobrescu - [`26d3133b4`](https://github.com/eea/helm-charts/commit/26d3133b47d5304bb58d5dae00e769e93eb7fbff)]

### Version 0.1.0 - 16 November 2026
- initial helm chart configuration [Mihai Dobrescu - [`e11a9ea39`](https://github.com/eea/helm-charts/commit/e11a9ea39b039f7c94569c27e270861dbcbcdc5f)]

