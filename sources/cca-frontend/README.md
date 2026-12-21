# CCA Frontend

Helm chart for the Climate-ADAPT frontend stack.

The chart follows the Volto/Varnish pattern already present in this repository
and adds the Apache routing layer used by the existing Rancher stack. Secrets
and tokens are intentionally left empty in `values.yaml`.

## Releasing

`release.py` is the non-interactive equivalent of `release.sh` (which needs a
TTY). Dry run is the default - nothing is committed, packaged or pushed without
`--publish`:

```bash
cd sources/cca-frontend
python3 release.py -m "block portal_modifier at the edge" --bump PATCH          # dry run
python3 release.py -m "block portal_modifier at the edge" --bump PATCH --publish
```

`Chart.yaml` `appVersion` is the `eeacms/cca-frontend` image tag that gets
deployed (`values.yaml` keeps `image.tag` empty). Production tags are sometimes
bumped in Rancher without a chart release, so check the running tag before
releasing or the upgrade silently reverts it:

```bash
kubectl -n cca get deploy volto -o jsonpath='{.spec.template.spec.containers[0].image}'
```

**`appVersion` must stay a stable release.** The published index is shared by
every environment and the Rancher upgrade form offers the newest chart, so a
pre-release here becomes production the moment someone upgrades without
pinning. `0.103.1` set it to `4.0.0-alpha.49` while the stable line was
`4.56.0` - semantically *lower*, and a pre-release. Environments that want the
alpha train should set `image.tag: 4.0.0-alpha.49` in their own values, where
it is explicit and reversible, not in the chart default.

This chart releases configuration only - the image itself is built by the
[cca-frontend](https://github.com/eea/cca-frontend) Jenkins pipeline, which
then bumps `appVersion` and releases through `release.sh`.

## Releases

### Version 0.105.0 - 21 December 2026
- Automated release of [eeacms/cca-frontend:4.58.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`5dfc7add1`](https://github.com/eea/helm-charts/commit/5dfc7add1f4e08001d937184bd197231d4f1e604)]

### Version 0.104.1 - 18 December 2026
- add the 2026-12-15 Plone hotfix edge guards to the cca ingress and the front nginx, and merge rather than clobber the values-level configuration-snippet [Tiberiu Ichim - [`4974f6001`](https://github.com/eea/helm-charts/commit/4974f60012a1c900e3ee46d499b82cc96030d150)]

### Version 0.104.0 - 17 December 2026
- Automated release of [eeacms/cca-frontend:4.57.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ffefc8af2`](https://github.com/eea/helm-charts/commit/ffefc8af286579da7d05a14f01e07f8acf56966a)]

### Version 0.103.3 - 17 December 2026
- hash checksum/config over the ConfigMap data, not the rendered manifest. the old form hashed every byte nginx-configmap.yaml emits, including the helm.sh/chart label from appl.labels, so the annotation changed on every chart release and nginx and varnish restarted each time even when the configuration was byte-identical - it cost a restart on 0.102.1, 0.103.0 and 0.103.2 for no reason. new appl.configChecksum helper parses the rendered ConfigMap and hashes .data, so comments in the data block no longer cause restarts either. measured: rendering the same chart at 0.103.2 and 0.103.99 now yields identical checksums; nginx.port=8081 still moves the nginx checksum and leaves the VCL one alone; varnish.environment.VARNISH_STATIC_TTL=7d still moves the VCL checksum; ConfigMap data is byte-identical to published 0.103.2, so nothing that ships changes. the checksum value itself does differ from the published one, so landing this costs one final restart of nginx and varnish [Tiberiu Ichim - [`a387660e3`](https://github.com/eea/helm-charts/commit/a387660e38d795258b9e79de868405bf72230009)]

### Version 0.103.2 - 17 December 2026
- appVersion back to 4.56.0. 0.103.1 set it to 4.0.0-alpha.49, a pre-release on a separate version line and semantically lower than the stable 4.56.0. values.yaml keeps image.tag empty, so appVersion is what the deployment actually pulls, and the published index is shared by every environment - the Rancher upgrade form offers the newest chart, so the next unattended upgrade would have shipped an alpha Volto to production. production was deployed from 0.103.0 (4.56.0) and is unaffected; this makes the newest chart safe again. environments that want the alpha train should set image.tag in their own values, where it is explicit and reversible. README now states that appVersion must stay a stable release [Tiberiu Ichim - [`4a149f462`](https://github.com/eea/helm-charts/commit/4a149f462c234fd608acba4139dca948ee4a5d72)]

### Version 0.103.0 - 16 December 2026
- Automated release of [eeacms/cca-frontend:4.56.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`43a543654`](https://github.com/eea/helm-charts/commit/43a54365402ca34bb58c4d12635929dca2ea4965)]

### Version 0.102.1 - 12 December 2026
- Automated release of nginx:1.31.11 [EEA Jenkins - [`e4b7b5ab2`](https://github.com/eea/helm-charts/commit/e4b7b5ab2a6d150f4230573d8ab46d0746b4373f)]

### Version 0.102.0 - 11 December 2026
- drop the Expect-CT header and set X-XSS-Protection to 0. Expect-CT has done nothing since Chrome 94 removed it in October 2021 and Firefox/Safari never implemented it; what it did do was publish an internal Sentry endpoint and its key on every response. X-XSS-Protection: 1 enabled the legacy reflective-XSS auditor, which is gone from modern browsers and was itself an attack surface in the ones that still have it - omitting the header leaves that auditor on, so 0 is the safer value. The CSP report-uri in values.yaml is the reporting path that still works and is kept. Verified by running the rendered config in nginx 1.31.10 as uid 101 with a read-only root: no Expect-CT, X-XSS-Protection 0, the rest of the header set unchanged including the embed-chart X-Frame-Options exemption [Tiberiu Ichim - [`b7d231c67`](https://github.com/eea/helm-charts/commit/b7d231c6791a3149230ab7d999b1da1ddc783323)]

### Version 0.101.0 - 11 December 2026
- add ingress and egress NetworkPolicies. without them any pod in the cluster can open frontend-volto:3000 or frontend-varnish:3000 directly and bypass everything nginx enforces - the /_admin 404, the _vh__admin guard, header sanitising, the admin source-range. the rules are the measured chain: ingress controller -> nginx:8080 -> varnish:3000 -> volto:3000, plus volto -> rag-facts-check:8000. verified in production on 2026-12-11 with this exact render: the public site kept serving (200, varnish HIT, /_admin still 404) while a scratch pod in the namespace went from OPEN to blocked against all three. egress ships disabled on purpose - it cannot express sentry.eea.europa.eu, which resolves to this cluster's own ingress LB and is evaluated post-DNAT, and a missing egress entry hangs until timeout rather than failing cleanly. questions.yaml gains a Network policy group [Tiberiu Ichim - [`a41b60f2b`](https://github.com/eea/helm-charts/commit/a41b60f2b9a7247b56f01f07b2d718f476ad95d6)]

### Version 0.100.1 - 11 December 2026
- questions.yaml: label the credential fields. ONYX_API_KEY and ragFactsCheck LLM_API_KEY are supplied by cca-frontend-volto-secrets / cca-frontend-rag-secrets via envFrom, and a value typed into the form emits a plain env var that beats envFrom in Kubernetes - silently overriding the Secret. The DSN and API-key fields that no Secret supplies now say so, and warn that anything typed lands in the release values and in every past revision. No chart behaviour changed [Tiberiu Ichim - [`90cab8669`](https://github.com/eea/helm-charts/commit/90cab8669e1e717dc95bd71f55b43a2a825a623c)]

### Version 0.100.0 - 11 December 2026
- varnish runs non-root (uid 1000) with a read-only root: VCL rendered by the chart into a ConfigMap, varnishd started directly instead of the image entrypoint, /var/lib/varnish as disk-backed emptyDir. Rendered VCL verified byte-identical to production's effective VCL [Tiberiu Ichim - [`0ed7d64fb`](https://github.com/eea/helm-charts/commit/0ed7d64fbd6082579793c55a97880b767f1dd84d)]

### Version 0.99.0 - 11 December 2026
- pod hardening: nginx moved to containerPort 8080 with a chart-owned nginx.conf (pid/temp paths off the read-only root), non-root + read-only root for nginx (uid 101), Volto (uid 1000, image entrypoint bypassed because gosu needs root) and rag-facts-check (uid 1000), automountServiceAccountToken false everywhere, plone-varnish pinned by digest (varnishd 9.1.0), probes added to nginx [Tiberiu Ichim - [`8659e028e`](https://github.com/eea/helm-charts/commit/8659e028e9f29dc001a10bb6ca9f403ae3729a43)]

### Version 0.97.1 - 9 December 2026
- make the nginx image tag a values field so it can be pinned without a chart release [Tiberiu Ichim - [`174a7b0a0`](https://github.com/eea/helm-charts/commit/174a7b0a07ad87fd150a5cec4cf9c4d640f21fd8)]

### Version 0.97.0 - 9 December 2026
- remove the debug workload [Tiberiu Ichim - [`cfc047ef3`](https://github.com/eea/helm-charts/commit/cfc047ef343f5a655134f8842e2344699625743e)]

### Version 0.96.0 - 9 December 2026
- close /_admin at the edge; move sitemap utils to /sitemap-utils; drop nginx basic auth [Tiberiu Ichim - [`595cdb8d6`](https://github.com/eea/helm-charts/commit/595cdb8d6f0f23fc7ae0393e7661ae2919a2b4a5)]

### Version 0.95.2 - 26 November 2026
- Automated release of nginx:1.31.10 [Valentina Balan - [`42d38ed38`](https://github.com/eea/helm-charts/commit/42d38ed38a60c55e800962d1b5ace926b1be5f7a)]

### Version 0.95.1 - 20 November 2026
- Automated release of nginx:1.31.9 [EEA Jenkins - [`b9690645f`](https://github.com/eea/helm-charts/commit/b9690645f2ec86cd72f01b56c82cc75700a52704)]

### Version 0.95.0 - 19 November 2026
- Automated release of [eeacms/cca-frontend:4.55.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`f0717967f`](https://github.com/eea/helm-charts/commit/f0717967fb1948195d963f6ae3a679866d456d27)]

### Version 0.94.0 - 11 November 2026
- Automated release of [eeacms/cca-frontend:4.54.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`8164892c2`](https://github.com/eea/helm-charts/commit/8164892c2a8ee4df14dfc729dc7510d04e121cc9)]

### Version 0.93.0 - 10 noiembrie 2026
- Add rag-facts-check claim-verification service for chatbot fact-checking [Tiberiu Ichim - [`ec6251940`](https://github.com/eea/helm-charts/commit/ec6251940cb9b3f69694428ce90587784c17b4ed)]

### Version 0.92.0 - 09 November 2026
- Automated release of [eeacms/cca-frontend:4.53.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`3a507b568`](https://github.com/eea/helm-charts/commit/3a507b5684da1f3aa34010075c6c709e71e86bd3)]

### Version 0.91.0 - 06 November 2026
- Automated release of [eeacms/cca-frontend:4.52.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`924293172`](https://github.com/eea/helm-charts/commit/92429317236230dc15a9ed2a3247e422fdb0efe6)]

### Version 0.90.0 - 06 November 2026
- Automated release of [eeacms/cca-frontend:4.51.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`a36d0e004`](https://github.com/eea/helm-charts/commit/a36d0e00479c43ca8fd8552f308adb66937fedb3)]

### Version 0.89.1 - 6 November 2026
- Block portal_modifier at the edge in the frontend nginx [Tiberiu Ichim - [`236d9da23`](https://github.com/eea/helm-charts/commit/236d9da2356c4d5e119cf8545213eeb8055dc1ca)]

### Version 0.89.0 - 03 November 2026
- Automated release of [eeacms/cca-frontend:4.50.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`a96e34f99`](https://github.com/eea/helm-charts/commit/a96e34f99ba97c05407ef36cc23820164acf9704)]

### Version 0.88.2 - 03 November 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.47](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`16820c2f0`](https://github.com/eea/helm-charts/commit/16820c2f0a1caaa39e5c8828d2d6789ffa0ccc0d)]

### Version 0.88.0 - 30 October 2026
- Automated release of [eeacms/cca-frontend:4.49.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`a1c52cde4`](https://github.com/eea/helm-charts/commit/a1c52cde423143139daf56742adb71ee7675b2a9)]

### Version 0.87.0 - 29 October 2026
- Automated release of [eeacms/cca-frontend:4.48.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`9d7a78e25`](https://github.com/eea/helm-charts/commit/9d7a78e252d426cfe4cfb9ad3cfd31f8c4eaec25)]

### Version 0.86.0 - 28 October 2026
- Automated release of [eeacms/cca-frontend:4.47.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`821e4a8b5`](https://github.com/eea/helm-charts/commit/821e4a8b5ecd41c5168a260ab77d763a4462ffc5)]

### Version 0.85.0 - 26 October 2026
- Automated release of [eeacms/cca-frontend:4.46.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`6fff7c351`](https://github.com/eea/helm-charts/commit/6fff7c351ec0e669f36be3f74bbf01a45465aebc)]

### Version 0.84.0 - 26 October 2026
- Automated release of [eeacms/cca-frontend:4.45.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`c79f5e73c`](https://github.com/eea/helm-charts/commit/c79f5e73c9c4ddc4bdcd23ceb1d5e7483a71d7b9)]

### Version 0.83.0 - 23 October 2026
- Automated release of [eeacms/cca-frontend:4.44.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`486146744`](https://github.com/eea/helm-charts/commit/486146744a1e5245d26ceee8d3d3946393fa9c3b)]

### Version 0.82.1 - 22 October 2026
- 4.43.0 [GhitaB - [`2b289516b`](https://github.com/eea/helm-charts/commit/2b289516b622fcdb83b5e5c326adf52332031f50)]

### Version 0.82.0 - 22 October 2026
- Automated release of [eeacms/cca-frontend:4.43.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`e961c0e81`](https://github.com/eea/helm-charts/commit/e961c0e81b3e60c6384e644e7ebd5e6074684703)]

### Version 0.81.0 - 21 October 2026
- Automated release of [eeacms/cca-frontend:4.42.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`476074ded`](https://github.com/eea/helm-charts/commit/476074ded897fa6c7ef2ec81ee6d3835990133ba)]

### Version 0.80.0 - 20 October 2026
- Automated release of [eeacms/cca-frontend:4.41.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`a4eb15c04`](https://github.com/eea/helm-charts/commit/a4eb15c0457ed869c827c29c869758820e72dada)]

### Version 0.79.0 - 19 October 2026
- Automated release of [eeacms/cca-frontend:4.40.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ee6f7e9e5`](https://github.com/eea/helm-charts/commit/ee6f7e9e5bf21e5d2135e3978a70a7c81c09ed38)]

### Version 0.78.0 - 16 October 2026
- Automated release of [eeacms/cca-frontend:4.39.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`4a14ae6ef`](https://github.com/eea/helm-charts/commit/4a14ae6efbcace0800751e1bbf01ec5b4db50d94)]

### Version 0.77.0 - 15 October 2026
- Automated release of [eeacms/cca-frontend:4.38.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`fa7ae9466`](https://github.com/eea/helm-charts/commit/fa7ae9466b1f9d5b8a9c2f72069dd82ff5d665be)]

### Version 0.76.0 - 12 October 2026
- Automated release of [eeacms/cca-frontend:4.37.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`4d99bad9`](https://github.com/eea/helm-charts/commit/4d99bad9e967a6798018c8a0bdac31c7310fa199)]

### Version 0.75.0 - 12 October 2026
- Automated release of [eeacms/cca-frontend:4.36.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`fc247a0a`](https://github.com/eea/helm-charts/commit/fc247a0ac09f7c1e4b024389e24c5f48bcac6d85)]

### Version 0.74.2 - 09 October 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.44](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`38ab59ec`](https://github.com/eea/helm-charts/commit/38ab59ec191633eeb24c96a19f329f96e2698599)]

### Version 0.74.0 - 08 October 2026
- Automated release of [eeacms/cca-frontend:4.35.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`57ec140d`](https://github.com/eea/helm-charts/commit/57ec140da380c8cdb5541374b7ec10c28e794836)]

### Version 0.73.3 - 08 October 2026
- 4.34.0 [GhitaB - [`bea486e2`](https://github.com/eea/helm-charts/commit/bea486e2144b9af84d60488c0637a949ac950a1f)]

### Version 0.73.1 - 08 October 2026
- 4.0.0-alpha.42 [GhitaB - [`2831fabe`](https://github.com/eea/helm-charts/commit/2831fabe62a5efc0435f917d284a7e04723ac604)]

### Version 0.73.0 - 08 October 2026
- Automated release of [eeacms/cca-frontend:4.34.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`a4c65992`](https://github.com/eea/helm-charts/commit/a4c65992ca342f9c6e27a5f198f5c8d84efb2d82)]

### Version 0.72.0 - 06 October 2026
- Automated release of [eeacms/cca-frontend:4.33.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`0ece0864`](https://github.com/eea/helm-charts/commit/0ece0864d72240f32ca05986ca5caf4b7bd04516)]

### Version 0.71.0 - 06 October 2026
- Automated release of [eeacms/cca-frontend:4.32.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`c06e9cc9`](https://github.com/eea/helm-charts/commit/c06e9cc9e5f0800540c1783bb866a74562dbabdc)]

### Version 0.70.0 - 05 October 2026
- Automated release of [eeacms/cca-frontend:4.31.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`36b1873b`](https://github.com/eea/helm-charts/commit/36b1873b946376c900e9b5177c8fa408eb24b943)]

### Version 0.69.2 - 05 October 2026
- 4.0.0-alpha.40 [GhitaB - [`070d959a`](https://github.com/eea/helm-charts/commit/070d959a15292e814498022c8a483906619de74c)]

### Version 0.69.0 - 01 October 2026
- Automated release of [eeacms/cca-frontend:4.30.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`fc501595`](https://github.com/eea/helm-charts/commit/fc5015956a9661eb42b7d6abbc932e03ddeea8cb)]

### Version 0.68.0 - 29 September 2026
- Automated release of [eeacms/cca-frontend:4.29.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ca67366c`](https://github.com/eea/helm-charts/commit/ca67366ccf18d9eae6a00f948273939ea2b93e75)]

### Version 0.67.0 - 29 septembrie 2026
- Link to varnish_frontend for images and download paths [Tiberiu Ichim - [`a28bc86b`](https://github.com/eea/helm-charts/commit/a28bc86be85f7c955baa2de934cfaccd048dfc28)]

### Version 0.66.0 - 25 September 2026
- Automated release of [eeacms/cca-frontend:4.28.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`fe5cf6bf`](https://github.com/eea/helm-charts/commit/fe5cf6bfd43cf7fb6eb48a6fa4e2d41f9a6efc44)]

### Version 0.65.0 - 23 September 2026
- Automated release of [eeacms/cca-frontend:4.27.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`8f511aa5`](https://github.com/eea/helm-charts/commit/8f511aa5795df4b59739405059a853566aac9a41)]

### Version 0.64.2 - 23 September 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.39](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`c1e6fd1a`](https://github.com/eea/helm-charts/commit/c1e6fd1a547bbe579e81e0c982b294b1bfaa8c8d)]

### Version 0.64.0 - 21 September 2026
- Automated release of [eeacms/cca-frontend:4.26.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`76dc0024`](https://github.com/eea/helm-charts/commit/76dc0024b6c79bdb267d9df5c63021df85a4d885)]

### Version 0.63.0 - 21 September 2026
- Automated release of [eeacms/cca-frontend:4.25.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`f1328f46`](https://github.com/eea/helm-charts/commit/f1328f4629276687c1b62c45a814b9f80028429c)]

### Version 0.62.0 - 17 September 2026
- Automated release of [eeacms/cca-frontend:4.24.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`fa9cac12`](https://github.com/eea/helm-charts/commit/fa9cac129e7e79cc0faeb1ceef91fec34bb5ced6)]

### Version 0.61.0 - 16 September 2026
- Automated release of [eeacms/cca-frontend:4.23.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`c5ccd57d`](https://github.com/eea/helm-charts/commit/c5ccd57ded950a4bffdb3e2b6b39f26cf74c7839)]

### Version 0.60.0 - 15 September 2026
- Automated release of [eeacms/cca-frontend:4.22.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`39db13fc`](https://github.com/eea/helm-charts/commit/39db13fcc900011ab62fb32dcd989e2e488bf8a6)]

### Version 0.59.0 - 14 September 2026
- Automated release of [eeacms/cca-frontend:4.21.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`5b3cb4e0`](https://github.com/eea/helm-charts/commit/5b3cb4e010c592f99f12432ac45c7530ae4bab18)]

### Version 0.58.1 - 14 septembrie 2026
- Upgrade to volto-cca-policy [Tiberiu Ichim - [`73fa17f0`](https://github.com/eea/helm-charts/commit/73fa17f05cbb29a446b3a023c1efe3af6f07ad30)]

### Version 0.58.0 - 10 September 2026
- Automated release of [eeacms/cca-frontend:4.19.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`c73d9813`](https://github.com/eea/helm-charts/commit/c73d98134bf918462f744379494f14577a7a3896)]

### Version 0.57.0 - 10 September 2026
- Automated release of [eeacms/cca-frontend:4.18.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`d478e677`](https://github.com/eea/helm-charts/commit/d478e67766501e6b4e46d360a51f2ef133d03758)]

### Version 0.56.0 - 08 September 2026
- Automated release of [eeacms/cca-frontend:4.17.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`e2f7ec42`](https://github.com/eea/helm-charts/commit/e2f7ec425f37b6c7213c47c2e118ed74c0e8b203)]

### Version 0.55.0 - 04 septembrie 2026
- Upgrade to latest volto-cca-policy which includes volto-eea-chatbot 4.x branch [Tiberiu Ichim - [`0cda8899`](https://github.com/eea/helm-charts/commit/0cda88995d2e93d6a68bcb01d43d01ee3ef878c7)]

### Version 0.54.0 - 01 September 2026
- Automated release of [eeacms/cca-frontend:4.15.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`577f0423`](https://github.com/eea/helm-charts/commit/577f0423c9eb668f54cda51a214ddce4becfb4ff)]

### Version 0.53.2 - 31 August 2026
- 4.0.0-alpha.36 [GhitaB - [`7861719c`](https://github.com/eea/helm-charts/commit/7861719c564a92b042c842db74c9f85fcfb5a7f1)]

### Version 0.53.0 - 31 August 2026
- Automated release of [eeacms/cca-frontend:4.14.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`5a711320`](https://github.com/eea/helm-charts/commit/5a711320662387ca68d7f51413af3c020bcc7b15)]

### Version 0.52.3 - 28 August 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.35](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`74ae1c21`](https://github.com/eea/helm-charts/commit/74ae1c21b3722d9a53eb48e1c0c25f70cf59f9f8)]

### Version 0.52.2 - 28 August 2026
- 4.0.0-alpha.34 [GhitaB - [`91cc9cc5`](https://github.com/eea/helm-charts/commit/91cc9cc5efb158939ff61a169f409c835b0bbb12)]

### Version 0.52.0 - 24 August 2026
- Automated release of [eeacms/cca-frontend:4.13.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`a7a1c37a`](https://github.com/eea/helm-charts/commit/a7a1c37a22bf267229d83e5fd6aa203f607f21ae)]

### Version 0.51.0 - 21 August 2026
- Automated release of [eeacms/cca-frontend:4.12.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`b2eed4c6`](https://github.com/eea/helm-charts/commit/b2eed4c610b1f89afc95352037cd3bde254f77cd)]

### Version 0.50.0 - 20 August 2026
- Automated release of [eeacms/cca-frontend:4.11.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`526b52bd`](https://github.com/eea/helm-charts/commit/526b52bd4595a7c7eb2ce0850f5dc9df0e827ee5)]

### Version 0.49.3 - 19 August 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.32](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`40ba0d31`](https://github.com/eea/helm-charts/commit/40ba0d31f4630204933bac1475ed947160886da3)]

### Version 0.49.2 - 19 August 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.31](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ca6a4372`](https://github.com/eea/helm-charts/commit/ca6a4372a2f0e10936e6b1d40386c38861095cf1)]

### Version 0.49.0 - 18 August 2026
- Automated release of [eeacms/cca-frontend:4.10.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ee6e65da`](https://github.com/eea/helm-charts/commit/ee6e65dacaf673faf645d222542ef9306ef3f45d)]

### Version 0.48.2 - 18 August 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.29](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`e5a10edb`](https://github.com/eea/helm-charts/commit/e5a10edb70c47f56549cb424ff758a0e16aeb896)]

### Version 0.48.0 - 17 August 2026
- Automated release of [eeacms/cca-frontend:4.9.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`f731aa5d`](https://github.com/eea/helm-charts/commit/f731aa5dcb40b52f5876fafa8f14ff0676f61531)]

### Version 0.47.0 - 17 August 2026
- Automated release of [eeacms/cca-frontend:4.8.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`c1c732d5`](https://github.com/eea/helm-charts/commit/c1c732d55790374114ed710d7bca9f5e3de49181)]

### Version 0.46.0 - 11 August 2026
- Automated release of [eeacms/cca-frontend:4.7.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`aea561a9`](https://github.com/eea/helm-charts/commit/aea561a9c48cfe5361c8a65b2803f9f8cf40e55d)]

### Version 0.45.4 - 04 August 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.26](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`b41e0d15`](https://github.com/eea/helm-charts/commit/b41e0d15985a7d29b9ff8c471913270268f45821)]

### Version 0.45.3 - 04 August 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.25](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`b983bc11`](https://github.com/eea/helm-charts/commit/b983bc11dd1877e3b6604fb4154eb5eb14b6a9bb)]

### Version 0.45.2 - 03 August 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.24](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ee13a87a`](https://github.com/eea/helm-charts/commit/ee13a87a48d51955384062bc71626b2a2c48da02)]

### Version 0.45.1 - 03 August 2026
- 4.0.0-alpha.23 [GhitaB - [`e24ecea2`](https://github.com/eea/helm-charts/commit/e24ecea2c5c852b4dfbf14a5131f66d1061254ac)]

### Version 0.44.0 - 30 July 2026
- Automated release of [eeacms/cca-frontend:4.6.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`839d2d98`](https://github.com/eea/helm-charts/commit/839d2d98709462097741289fab2b745272ab5657)]

### Version 0.43.0 - 29 July 2026
- Automated release of [eeacms/cca-frontend:4.5.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`3dfa7932`](https://github.com/eea/helm-charts/commit/3dfa7932b052408ebe544407362f09ea79437bdd)]

### Version 0.41.0 - 23 July 2026
- Automated release of [eeacms/cca-frontend:4.4.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`6208011c`](https://github.com/eea/helm-charts/commit/6208011ccf91efc9e51b33b8cdda1e0bf72e8f3e)]

### Version 0.40.0 - 21 July 2026
- Automated release of [eeacms/cca-frontend:4.3.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ff216a73`](https://github.com/eea/helm-charts/commit/ff216a7392fabc6dfeec57462262b4cc51ba386c)]

### Version 0.38.0 - 20 iulie 2026
- update nginx values [Tiberiu Ichim - [`347fd6c7`](https://github.com/eea/helm-charts/commit/347fd6c7437804007fd5a64d10350cf44bbd14ea)]

### Version 0.36.0 - 13 iulie 2026
- use cca-frontend 4.2.0 [Tiberiu Ichim - [`fb1ce23e`](https://github.com/eea/helm-charts/commit/fb1ce23e19fdafc8f19b520b109374f140635cc4)]

### Version 0.35.12 - 13 iulie 2026
- implement protection for _admin [Tiberiu Ichim - [`5be78f22`](https://github.com/eea/helm-charts/commit/5be78f2291dbd7472f451771aedf67b0480498ca)]

### Version 0.35.10 - 13 July 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.20](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`143a2460`](https://github.com/eea/helm-charts/commit/143a2460bf366a354795572eaa847641dbde9a79)]

### Version 0.35.9 - 10 July 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.19](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`7d9025e2`](https://github.com/eea/helm-charts/commit/7d9025e24919e3d43ee0e449d9070993f642d81c)]

### Version 0.35.8 - 10 July 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.18](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`f5b00727`](https://github.com/eea/helm-charts/commit/f5b00727f67a3174078782dc554bcf8957c7a6c9)]

### Version 0.35.7 - 08 July 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.17](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`1e8a2be4`](https://github.com/eea/helm-charts/commit/1e8a2be466bf91b22fccd339b2ec77671fe9af18)]

### Version 0.35.3 - 07 July 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.13](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`0aa9eeec`](https://github.com/eea/helm-charts/commit/0aa9eeec0a1ef6630792585424f7794afc029678)]

### Version 0.35.1 - 21 June 2026
- 4.2.0 [Tiberiu Ichim - [`bab42148`](https://github.com/eea/helm-charts/commit/bab42148eb3c5c4c3a6a2c95b0cacca9882c3152)]

### Version 0.35.0 - 19 June 2026
- Automated release of [eeacms/cca-frontend:4.1.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`512581b7`](https://github.com/eea/helm-charts/commit/512581b787f57828d0b5f3249172eec135f6550e)]

### Version 0.34.0 - 12 June 2026
- Automated release of [eeacms/cca-frontend:4.0.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`072ee033`](https://github.com/eea/helm-charts/commit/072ee0333ef1e4d96ad3292ec00a61566e07390e)]

### Version 0.33.6 - 08 June 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.11](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`0a846f65`](https://github.com/eea/helm-charts/commit/0a846f65446d5c02af3f1d1c9a8fac2344b76d9b)]

### Version 0.33.5 - 08 June 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.10](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`322411d6`](https://github.com/eea/helm-charts/commit/322411d66f88380396947622a120c03221ea1160)]

### Version 0.33.4 - 08 June 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.9](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`02d19013`](https://github.com/eea/helm-charts/commit/02d19013871fdc4adcd103fb8d51a792ad536741)]

### Version 0.33.3 - 04 June 2026
- fix __admin [Dobricean Ioan Dorian - [`70e2eb43`](https://github.com/eea/helm-charts/commit/70e2eb43d88ee1bf621135dccf03a15dd7723cd0)]

### Version 0.33.2 - 04 June 2026
- modify nginx configmap [Dobricean Ioan Dorian - [`cba65ccb`](https://github.com/eea/helm-charts/commit/cba65ccbc1b365da12a720aebdfd482791348b3f)]

### Version 0.33.0 - 03 June 2026
- Automated release of [eeacms/cca-frontend:3.62.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`59e6d96b`](https://github.com/eea/helm-charts/commit/59e6d96b8d1aa67ae9041e19b2470bcc0dedc8d4)]

### Version 0.32.1 - 03 June 2026
- Update nginx to latest - Refs [#304237](https://taskman.eionet.europa.eu/issues/304237) [valentinab25 - [`ead8e19b`](https://github.com/eea/helm-charts/commit/ead8e19b8058e4d56e74c225bb769466b0988389)]

### Version 0.32.0 - 27 May 2026
- Upgrade to 3.61.0 [Tiberiu Ichim - [`9f3a9d44`](https://github.com/eea/helm-charts/commit/9f3a9d44a2dffc49c908f3aa0040caf1a329a538)]

### Version 0.31.0 - 26 May 2026
- Release 3.36.0 frontend [Tiberiu Ichim - [`bb7776fe`](https://github.com/eea/helm-charts/commit/bb7776fe432f133993a85ab40d578b70b6006e4e)]

### Version 0.30.0 - 25 May 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.8](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`fd3a1532`](https://github.com/eea/helm-charts/commit/fd3a1532be022072ecab6aa21697e55706a37b17)]

### Version 0.29.0 - 25 May 2026
- Snapshot for upgrade to Rancher 2 [Tiberiu Ichim - [`1d8ab0d9`](https://github.com/eea/helm-charts/commit/1d8ab0d90007ad899655e6400164d3c04de74fe3)]

### Version 0.27.0 - 25 May 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.7](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`2c4a5bb3`](https://github.com/eea/helm-charts/commit/2c4a5bb3b751d9e2f242d5b173b65212572f18ce)]

### Version 0.26.0 - 20 May 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.5](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`5bc92fd8`](https://github.com/eea/helm-charts/commit/5bc92fd83445160c8f6cb8c4ffb8cc5b01c7750c)]

### Version 0.25.0 - 20 May 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.2](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`1cf2b27e`](https://github.com/eea/helm-charts/commit/1cf2b27e520c6cbbd1ac30d041c24624302be666)]

### Version 0.24.0 - 19 May 2026
- Automated release of [eeacms/cca-frontend:4.0.0-alpha.1](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`a1bb0887`](https://github.com/eea/helm-charts/commit/a1bb0887c60e0c32dc2bf89b6f6d285d0e058bb9)]

### Version 0.23.0 - 12 May 2026
- Automated release of [eeacms/cca-frontend:3.58.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`2fe3079c`](https://github.com/eea/helm-charts/commit/2fe3079c535fb08df1ab6715ceea9a300270d8ba)]

### Version 0.22.0 - 11 May 2026
- Automated release of [eeacms/cca-frontend:3.57.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`f10283b0`](https://github.com/eea/helm-charts/commit/f10283b0598ff03ee44b3f9c3b430b6911b3575a)]

### Version 0.21.0 - 08 May 2026
- Automated release of [eeacms/cca-frontend:3.56.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`0c36a630`](https://github.com/eea/helm-charts/commit/0c36a63040ef38cb3716d3550bf3fede427e0c05)]

### Version 0.20.0 - 07 May 2026
- Automated release of [eeacms/cca-frontend:3.55.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`988d64e9`](https://github.com/eea/helm-charts/commit/988d64e906de9b62de4cc1455e9f5a5fdf2380fc)]

### Version 0.19.0 - 30 April 2026
- Automated release of [eeacms/cca-frontend:3.54.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`3177db98`](https://github.com/eea/helm-charts/commit/3177db984eac90350b2ed35962e83cadcafd2b1e)]

### Version 0.18.0 - 30 April 2026
- Automated release of [eeacms/cca-frontend:3.53.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`56951015`](https://github.com/eea/helm-charts/commit/56951015951df90fdea0679939c329f9a2cb78be)]

### Version 0.17.0 - 29 April 2026
- Automated release of [eeacms/cca-frontend:3.52.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`7e45e9fd`](https://github.com/eea/helm-charts/commit/7e45e9fd9d643c1cd15e2916accbef53e09a3e53)]

### Version 0.16.0 - 28 April 2026
- Automated release of [eeacms/cca-frontend:3.51.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ecdea79e`](https://github.com/eea/helm-charts/commit/ecdea79ed8cee855be3c8ac27e9776c73dced910)]

### Version 0.15.0 - 27 April 2026
- Automated release of [eeacms/cca-frontend:3.50.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`3754bbb2`](https://github.com/eea/helm-charts/commit/3754bbb2f47a4791f2d5b7f62400c668fa38d7d3)]

### Version 0.14.0 - 27 April 2026
- Automated release of [eeacms/cca-frontend:3.49.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`05bcd0bc`](https://github.com/eea/helm-charts/commit/05bcd0bc8b223c199c990e59f522c9b60c02a2d8)]

### Version 0.13.0 - 21 April 2026
- Automated release of [eeacms/cca-frontend:3.48.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ebaa9fbd`](https://github.com/eea/helm-charts/commit/ebaa9fbd6c4e3938f14e3856aec03d52e590c1f4)]

### Version 0.12.0 - 20 April 2026
- Automated release of [eeacms/cca-frontend:3.47.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`b39a0870`](https://github.com/eea/helm-charts/commit/b39a08709f57d4080c06ef444e486a9424c9c675)]

### Version 0.11.0 - 16 April 2026
- Automated release of [eeacms/cca-frontend:3.46.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`ec3a6ae7`](https://github.com/eea/helm-charts/commit/ec3a6ae75e1cbb7e13bd6be63b7121ad3429318e)]

### Version 0.10.0 - 14 April 2026
- Automated release of [eeacms/cca-frontend:3.45.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`c4c39c12`](https://github.com/eea/helm-charts/commit/c4c39c12dbd68583e533348fa7de79e3e78be034)]

### Version 0.9.0 - 09 April 2026
- Automated release of [eeacms/cca-frontend:3.44.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`68d85117`](https://github.com/eea/helm-charts/commit/68d8511770b730c6eb7001c3609cfb27b46896f1)]

### Version 0.8.0 - 08 April 2026
- Automated release of [eeacms/cca-frontend:3.43.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`14bff176`](https://github.com/eea/helm-charts/commit/14bff1764df18cf664319a210631c1774ace377d)]

### Version 0.7.2 - 02 April 2026
- remove hardcoded image [Dobricean Ioan Dorian - [`b1e0a605`](https://github.com/eea/helm-charts/commit/b1e0a605b45f58eca43afc5ffb672cb4fcdbb7a5)]

### Version 0.7.1 - 02 April 2026
- remove _admin [Dobricean Ioan Dorian - [`20e32b37`](https://github.com/eea/helm-charts/commit/20e32b37f611d5e8bf660480646aacacce0cdbae)]

### Version 0.7.0 - 01 April 2026
- Automated release of [eeacms/cca-frontend:3.42.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`24347710`](https://github.com/eea/helm-charts/commit/243477103b87f649fa7a9a3d392583927ee67b94)]

### Version 0.6.0 - 31 March 2026
- Automated release of [eeacms/cca-frontend:3.41.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`66329cf0`](https://github.com/eea/helm-charts/commit/66329cf05f665969da6469a9e5c8e6a953e0b56d)]

### Version 0.5.0 - 30 March 2026
- Automated release of [eeacms/cca-frontend:3.40.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`f7b88243`](https://github.com/eea/helm-charts/commit/f7b8824322eef89305589ee8ea1b04e72f37328b)]

### Version 0.4.13 - 27 March 2026
- add nginx in front [Dobricean Ioan Dorian - [`c97fca08`](https://github.com/eea/helm-charts/commit/c97fca08d500b2bf6782093fcba50227d5dff72e)]

### Version 0.4.8 - 27 March 2026
- fi ingress [Dobricean Ioan Dorian - [`24cad991`](https://github.com/eea/helm-charts/commit/24cad991e9a9765ebcc2b46c3275b79575b75022)]

### Version 0.4.6 - 27 March 2026
- fix backend issue [Dobricean Ioan Dorian - [`97379b14`](https://github.com/eea/helm-charts/commit/97379b149083429e93cedb0f3449adee8bcf6314)]

### Version 0.4.4 - 27 March 2026
- remove apache [Dobricean Ioan Dorian - [`e3b599bb`](https://github.com/eea/helm-charts/commit/e3b599bb2f46146f84e073e75738783ebdf0ca02)]

### Version 0.4.2 - 26 March 2026
- fix varnish deployment [Dobricean Ioan Dorian - [`58eaf33d`](https://github.com/eea/helm-charts/commit/58eaf33dc3155e1bf551d6445319f15b08004384)]

### Version 0.4.0 - 20 March 2026
- Automated release of [eeacms/cca-frontend:3.39.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`1754e657`](https://github.com/eea/helm-charts/commit/1754e657753cff7535e01434fc84d0ea44bdbcfc)]

### Version 0.3.0 - 19 March 2026
- Automated release of [eeacms/cca-frontend:3.38.0](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`7a746be9`](https://github.com/eea/helm-charts/commit/7a746be9d2abc1c516a7b03230628d9d9a778e9a)]

### Version 0.2.0 - 17 March 2026
- Automated release of [eeacms/cca-frontend:3.28.1-alpha.15](https://github.com/eea/cca-frontend/releases) [EEA Jenkins - [`d2eab61f`](https://github.com/eea/helm-charts/commit/d2eab61f74fba8f15e58f1ea4ce863f702a7130c)]

### Version 0.1.1 - 13 March 2026
- add questions [Dobricean Ioan Dorian - [`43f14405`](https://github.com/eea/helm-charts/commit/43f144055b47dddc298a8b8a5d0a15eda0dbce22)]
