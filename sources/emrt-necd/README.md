# Emission Review Tool - NEC Directive

The EMRT (EEA Emission Review Tool) is a web-based tool hosted by the EEA to facilitate quality checks and reviews of national emission inventories reported by EU Member States.

## Releases

### Version 2.2.1 - 18 December 2026
- Plone 6 image `eeacms/plone-emrt-necd:6.2.4-3.1.4` (emrt.necd.content 3.1.4:
  fixes `tableau-snapshot.json` on Python 3).
- Varnish keeps Plone's `Cache-Control` (`private`) on responses it does not
  cache instead of replacing it with `no-cache, max-age=0, must-revalidate`.

### Version 2.2.0 - 17 December 2026
- Plone 6 image `eeacms/plone-emrt-necd:6.2-3.1.3.1` (Plone 6.2.4,
  emrt.necd.content 3.1.3). After rollout run `@@plone-upgrade` and the
  emrt.necd.content upgrade steps.
- Route the ingress through Varnish to Plone 6. Varnish caches CSS, JS and
  images unless Plone marks them private; everything else is passed.
- Use the upstream `varnish:9.1.1` image with the VCL from
  eea.docker.varnish-emrt-necd, ported to Varnish 9, in a ConfigMap.
- Hide Varnish and plone.app.caching debug headers at the ingress.
- Add a NetworkPolicy allowing Varnish to reach Plone 6.
- The main ingress reads its backend from `ingress.serviceName`/`servicePort`
  (`varnish:6081`) instead of `ingress6.*`. The Varnish service is configured
  in `varnish.service`.
- Security headers, enforced CSP, `X-Forwarded-Host` removal and an HTTP
  method allowlist in the ingress snippet.
- The Tableau snapshot cron job builds its URLs from `proxyBaseUrl`,
  `cron.folders` and `tableauTokenSnapshot`; `cron.args` is no longer used and
  no token is stored in the chart.
- The cron job uses a pinned `curlimages/curl` image (was `alpine:3.8`),
  checks TLS, requests each folder separately and logs ok/FAILED per folder.
  The token is passed in the environment, not the command line.
- Fewer retries (`cron.backoffLimit: 1`), a run deadline
  (`cron.activeDeadlineSeconds`) and only the last job kept.

### Version 2.1.6 - 06 May 2026
- Use eeacms/plone-emrt-necd:6.1-3.0.8

### Version 2.1.5 - 05 May 2026
- Use eeacms/plone-emrt-necd:6.1-3.0.7

### Version 2.1.4 - 04 May 2026
- Use HTTP probes for Varnish health checks.

### Version 2.1.3 - 24 April 2026
- Use eeacms/plone-emrt-necd:6.1-3.0.6

### Version 2.1.2 - 18 December 2025
- Release of dependent chart postfix:3.2.0 [EEA Jenkins - [`20a86bb4`](https://github.com/eea/helm-charts/commit/20a86bb48335b810a2bbc8122d58e5634840ae28)]

### Version 2.1.1 - 12 November 2025
- User-scalable memcached

### Version 2.1.0 - 12 November 2025
- Replaced the Bitnami memcached subchart

### Version 2.0.6 - 25 August 2025
- Release of dependent chart postfix:3.1.0 [EEA Jenkins - [`469a928f`](https://github.com/eea/helm-charts/commit/469a928fc6e24f101429dd6bd169c50af8c9a461)]

### Version 2.0.5 - 05/05-2025
- Ingress: move default ingress to plone6 service.

### Version 2.0.4 - 23/04-2025
- Ingress: rewrite-target -> configuration-snippet.

### Version 2.0.3 - 16/04-2025
- Fix typo.

### Version 2.0.2 - 16/04-2025
- Attempt fixing Plone 6 ingress.

### Version 2.0.1 - 16/04-2025
- Add ingress for Plone 6.

### Version 2.0.0 - 14/04-2025
- Upgrade to plone-2.6.3. Prepare for migration.
- Add Plone 6 deployments: zeo6 (+ storage) and plone6.

### Version 1.0.2 - 25/11-2024
- Made probe timeout changeable.

### Version 1.0.1 - 25/11-2024
- Removed default targetMemoryUtilizationPercentage as it would be added when not needed.

### Version 1.0.0 - 14/11-2024
- Zeoserver is no longer on a separate host. Took out the flag.
- Upgraded postfix subchart to 3.0.2.

### Version 0.4.0 - 30/9-2024
- Added zeoserver.enabled flag to create zeoserver in the application.

### Version 0.3.9 - 05/9-2024
- Upgraded memcached to 7.4.13, upgraded postfix to 2.0.1.

### Version 0.3.8 - 20/6-2024
- Upgraded memcached to 7.4.7, upgraded postfix to 1.1.0.

### Version 0.3.7
- Upgrade to plone-2.5.51

### Version 0.3.6
- Upgrade to plone-2.5.50

### Version 0.3.5
- Upgrade to plone-2.5.49

### Version 0.3.4
- Upgrade to plone-2.5.48

### Version 0.3.3
- Change to rolling upgrades for Plone.

### Version 0.3.2
- Set a variable path to probe. Increase timeout to 2 seconds.

### Version 0.3.1
- Fix crontab job. Refs #260926.

### Version 0.3.0
- Upgraded to plone-2.5.46, added 2024 snapshot. Refs #260926 .
