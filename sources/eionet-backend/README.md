# Eionet backend - Plone 6

This chart deploys the [Eionet LDAP account tools](https://github.com/eea/eionet-backend)
(formerly `/eionet-account-tools` on the Eionet Portal): a Plone 6 Classic
site served at the domain root. All account data lives in LDAP; the Plone
database only holds the site and the tool settings.

## Components

- Plone backend, one instance, ZEO client. The Classic Plone site (id
  `plone.site`), the account tools and their settings are created through
  the web
- ZEO server (`plone/plone-zeo`) for `/data/filestorage/Data.fs` and
  `/data/blobstorage`, so that Plone and the Entra ID sync job use the
  database at the same time
- `<release>-data` volume (ReadWriteMany) at `/data`: filestorage, blobs, and
  `/data/ldapdump` (`config.yaml`, SQLite cache of LDAP users,
  `countries.json`), shared by the ZEO server, Plone and the jobs
- LDAP dump cron job, refreshing the SQLite cache
- Entra ID sync cron job (`entrasync.enabled`, off by default)
- `<release>-secrets` Secret with the `secretEnvKeys` (`SENTRY_DSN`,
  `PLONE_REGISTRY_YAML_CONTENT`), unless `existingSecret` is set
- Postfix relay ([postfix](../postfix) chart) for account emails

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| plone.hostname | string | eionet-backend.01dev.eea.europa.eu | Public domain |
| plone.site | string | Plone | Plone site id, mapped to the domain root |
| ingress.configuration.whitelist-source-range | string | "" | Comma separated CIDRs allowed to reach the site; empty for public |
| persistence.storageClass | string | "" | Storage class supporting ReadWriteMany |
| cronjobs.ldapdump.schedule | string | 41 8,13,16 * * 1-5 | LDAP dump schedule |
| plone.environment.PLONE_REGISTRY_YAML_CONTENT | string | "" | Entra ID settings of pas.plugins.eea (plone.registry YAML), stored in the Secret |
| existingSecret | string | "" | Existing Secret with the secretEnvKeys; the chart then creates none |
| entrasync.enabled | bool | false | Entra ID users and groups sync cron job |
| entrasync.schedule | string | 0 3 * * * | Entra ID sync schedule |
| zeo.image.tag | string | 6.2.0 | plone/plone-zeo image (ZEO 6.2, pinned by Plone 6.1) |
| ingress.blockedPaths | list | security fixes, portal_setup, sentry | Paths refused with 403 for the whole host |
| ingress.blockXmlRpc | bool | true | Refuse requests with an XML body (XML-RPC) |
| ingress.securityHeaders | bool | true | HSTS, nosniff, X-Frame-Options, Referrer-Policy, Permissions-Policy; removes Server, X-Powered-By |
| postfix.mtpPassExistingSecret | string | "" | Pre-created Secret with the SMTP relay password (key MTP_PASS), preferred over postfix.mtpPass |
| postfix.networkPolicy.relayEgressCidr | string | 0.0.0.0/0 | Destination range allowed for outbound SMTP |
| networkPolicy.enabled | bool | false | Plone only from the ingress controller, ZEO only from its clients |
| egress.enabled | bool | false | Outgoing connections limited to DNS, ZEO, postfix, LDAPS, Graylog and HTTPS, per workload |

## Notes

- The account tools and their LDAP settings are created in the ZMI
  (Configure tab, `manage_edit`, of each tool); the mail settings in Site
  Setup (host `postfix`, port 25).
- The LDAP dump reads `/data/ldapdump/config.yaml` (LDAP host, read-only bind
  DN and password). Create it on the volume, then restart the backend.
- The Zope `admin` user is created with the default password on the first
  start. Change it in the ZMI (`/acl_users`) right after the first deployment.
- The database only changes when tool settings change; pack it, if ever
  needed, from the ZMI (Control Panel, Database Management).
- Upgrading from 0.8.0 or older (Plone on filestorage) moves the database to
  the ZEO server on the same volume, without migration. The ZEO pod may
  restart a few times until the old Plone pod has released `Data.fs.lock`.
- All pods run as the plone user (500) with a read-only root filesystem;
  `/tmp` is an emptyDir. `/app/etc/package-includes` is not overlaid: it holds
  the image's eionet ZCML, and nothing is written there at runtime (no CORS_*
  variables).
- The ZMI, `acl_users` and the control panels stay reachable (this is a
  Classic UI site configured in the ZMI); only the paths of the Plone
  security fixes, `portal_setup`, the Sentry views and XML-RPC are refused.
- Plone login with LDAP accounts (`pas.plugins.ldap`) is configured through
  the web.

## Releases

### Version 0.15.0 - 25 December 2026
- Automated release of [eeacms/eionet-backend:6.1.7-4](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`e1dcd5b0e`](https://github.com/eea/helm-charts/commit/e1dcd5b0ea42d367526f86366148db677189f964)]

### Version 0.14.0 - 23 December 2026
- Automated release of [eeacms/eionet-backend:6.1.7-3](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`029fa57f4`](https://github.com/eea/helm-charts/commit/029fa57f4c79e87f7520f24577cf027e4decd1bd)]

### Version 0.13.0 - 23 December 2026
- Optional egress NetworkPolicies (egress.enabled, off by default): outgoing connections of Plone, ZEO and the cron jobs limited to DNS, ZEO, postfix, LDAPS, Graylog and HTTPS [Dobricean Ioan Dorian - [`88b07d38e`](https://github.com/eea/helm-charts/commit/88b07d38e287138e7c36ff77198c1a9074efb7ba)]

### Version 0.12.0 - 23 December 2026
- Automated release of [eeacms/eionet-backend:6.1.7-2](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`a31df4729`](https://github.com/eea/helm-charts/commit/a31df4729409a87e33b640b022d8aafb2975097f)]

### Version 0.11.0 - 22 December 2026
- Automated release of [eeacms/eionet-backend:6.1.7-1](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`e8d60cb0d`](https://github.com/eea/helm-charts/commit/e8d60cb0def43977699c0470c856b0110a3e8af3)]

### Version 0.10.1 - 21 December 2026
- Do not overlay /app/etc/package-includes with an emptyDir: it hid the image's eionet ZCML (900-eionet-backend-*.zcml) [Dobricean Ioan Dorian - [`9d942191e`](https://github.com/eea/helm-charts/commit/9d942191e26ffe04de068cc0ccf5a47ac99754cf)]

### Version 0.10.0 - 21 December 2026
- Security response headers on the ingress (HSTS, nosniff, X-Frame-Options, Referrer-Policy, Permissions-Policy; Server and X-Powered-By removed, ingress.securityHeaders); postfix 3.5.0 with its hardening (relay password in a Secret or mtpPassExistingSecret, NetworkPolicies, RuntimeDefault, no service account token) [Dobricean Ioan Dorian - [`688253709`](https://github.com/eea/helm-charts/commit/6882537093a0486b2eefe1b7f08daf83ef9729a2)]

### Version 0.9.0 - 21 December 2026
- Run the database on a ZEO server (plone/plone-zeo, same /data volume) so that the new Entra ID sync cron job (entrasync, off by default) can run next to Plone; Entra ID settings in PLONE_REGISTRY_YAML_CONTENT and SENTRY_DSN kept in a Secret (secretEnvKeys, existingSecret); hardening: non-root pods with read-only root filesystem, no service account token, refuse the Plone security fix paths (portal_modifier, portal_purgepolicy, portal_diff), portal_setup, sentry views and XML-RPC on the whole host, optional NetworkPolicies [Dobricean Ioan Dorian - [`c62933a47`](https://github.com/eea/helm-charts/commit/c62933a477947c2e5a91723829c291b7b279891d)]

### Version 0.8.0 - 11 November 2026
- Automated release of [eeacms/eionet-backend:6.1.6-1](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`154e1cfc7`](https://github.com/eea/helm-charts/commit/154e1cfc7228cab80fcf56b6be941992389b534d)]

### Version 0.7.0 - 09 November 2026
- Automated release of [eeacms/eionet-backend:6.1.4-5](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`a149bb9dd`](https://github.com/eea/helm-charts/commit/a149bb9ddfac435fa9f9c0b7592d617fcc4771b3)]

### Version 0.6.0 - 09 November 2026
- Automated release of [eeacms/eionet-backend:6.1.4-4](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`e682d97a4`](https://github.com/eea/helm-charts/commit/e682d97a483b0f72bd83b9a1933cbe99f29894c4)]

### Version 0.5.0 - 06 November 2026
- Automated release of [eeacms/eionet-backend:6.1.4-3](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`a9dab502b`](https://github.com/eea/helm-charts/commit/a9dab502b37679f10f74c91e30966196be501304)]

### Version 0.4.0 - 06 November 2026
- Automated release of [eeacms/eionet-backend:6.1.4-2](https://github.com/eea/eionet-backend/releases) [EEA Jenkins - [`2a874263b`](https://github.com/eea/helm-charts/commit/2a874263b32dd0d8947e4e5ebfc8df2f57a119b0)]

### Version 0.3.0 - 29 October 2026
- Remove the create-site init container: the Plone site is created through
  the web

### Version 0.2.0 - 29 October 2026
- Remove the LDAP and mail values, the Secret and the setup-tools init
  container: the account tools are configured in the ZMI

### Version 0.1.0 - 28 October 2026
- Initial release
