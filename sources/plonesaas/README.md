# PloneSAAS

This chart deployes the PloneSaaS app together with several frontends as Ingress objects.


## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| externalBackend.enabled | bool | true | Use the external backend specified in externalBackend.name. If false then connect the clients to the ploneSaaS backend in same namespace |
| plonesaas.enabled | bool | false | Create the ploneSaaS backend |
| ldapdump.enabled | bool | false | Activate extraction of LDAP account on a periodic basis |
| circularity.enabled | bool | false | Activate the circularity Ingress |
| climateEnergy.enabled | bool | false | Activate the climateEnergy Ingress |
| debug.enabled | bool | false | Activate the Plone debug instance |
| epanet.enabled | bool | false | Activate the epanet Ingress |
| epanet.redirectTo | string | "" | When set, the epanet Ingress permanently redirects to this URL, keeping the path (e.g. `https://www.eea.europa.eu/en/epanet`) |

## Releases

### Version 2.19.0 - 18 December 2026
- Automated release of [eeacms/plonesaas:5.2.13-46](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`ffb74a170`](https://github.com/eea/helm-charts/commit/ffb74a17067915f5fc5c643cf2d2962dcb141c57)]

### Version 2.18.5 - 10 December 2026
- epanet.redirectTo: redirect with a rewrite rule, as the ingress webhook rejects variables in permanent-redirect [nileshgulia1 - [`80baf830a`](https://github.com/eea/helm-charts/commit/80baf830a46c108bb0cefb8f5e9922e6c140ab94)]

### Version 2.18.4 - 10 December 2026
- Add epanet.redirectTo to redirect epanet.eea.europa.eu, keeping the path [nileshgulia1 - [`aa21be990`](https://github.com/eea/helm-charts/commit/aa21be990960ec8d4c59f7f87c97c7a2cd7228f1)]

### Version 2.18.3 - 11 November 2026
- add climate energy api annotations [valentinab25 - [`a74d84176`](https://github.com/eea/helm-charts/commit/a74d84176cff37fdd34bd2709a166c87f3c816be)]

### Version 2.18.2 - 11 November 2026
- Upgrade varnish plonesaas [valentinab25 - [`f31e6ea05`](https://github.com/eea/helm-charts/commit/f31e6ea05db86f72cadbeff9c6c7bea7f33cf26b)]

### Version 2.18.1 - 03 October 2026
- Automated release of [eeacms/plonesaas:5.2.13-45-beta.1](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`6611bb7e`](https://github.com/eea/helm-charts/commit/6611bb7e2838506eeaf6516d23f2f80a87ebe44b)]

### Version 2.18.0 - 25 September 2026
- Automated release of [eeacms/plonesaas:5.2.13-44](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`dfe285bf`](https://github.com/eea/helm-charts/commit/dfe285bf779690541e1c242dfc39cec85e70bfe6)]

### Version 2.17.1 - 25 September 2026
- Use zeo.imageTag to pin the zeo version to an older release [valentinab25 - [`87438acc`](https://github.com/eea/helm-charts/commit/87438acc328b647aef573944c64952dae4c3b8dd)]

### Version 2.17.0 - 25 September 2026
- Automated release of [eeacms/plonesaas:5.2.13-43](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`5376085b`](https://github.com/eea/helm-charts/commit/5376085b19bdbeddec56148b7e4e4b40d3dc4562)]

### Version 2.16.1 - 02 September 2026
- update health check for climate energy [Claudia Ifrim - [`099a8c1e`](https://github.com/eea/helm-charts/commit/099a8c1e3945b150b23c3690c3ea9014eb39d369)]

### Version 2.16.0 - 02 September 2026
- Automated release of [eeacms/plonesaas:5.2.13-42](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`35ad0c12`](https://github.com/eea/helm-charts/commit/35ad0c125a0e7ec49bc3209e482a057ead14e717)]

### Version 2.15.1 - 19 August 2026
- Pin nginx to bitnamilegacy/nginx:1.27.5 [Claudia Ifrim - [`73359049`](https://github.com/eea/helm-charts/commit/7335904945a6f2c864927b67cd101331961b8d17)]

### Version 2.14.0 - 10 July 2026
- Automated release of [eeacms/plonesaas:5.2.13-41](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`33b71eed`](https://github.com/eea/helm-charts/commit/33b71eedf635752b20e661b6c363fef56fe5de2a)]

### Version 2.13.0 - 07 July 2026
- Automated release of [eeacms/plonesaas:5.2.13-40](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`7892ee1e`](https://github.com/eea/helm-charts/commit/7892ee1e55d38b7ec9e9d44d019ea878f59fc636)]

### Version 2.12.0 - 25 June 2026
- Automated release of [eeacms/plonesaas:5.2.13-39](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`5f361c9a`](https://github.com/eea/helm-charts/commit/5f361c9a7efac5862786eb1dbb45a4b4d490dcb2)]

### Version 2.11.0 - 17 June 2026
- Automated release of [eeacms/plonesaas:5.2.13-38](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`74762f94`](https://github.com/eea/helm-charts/commit/74762f9491d201567196988717a3cd6e166e7cea)]

### Version 2.10.0 - 09 June 2026
- Automated release of [eeacms/plonesaas:5.2.13-37](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`93457850`](https://github.com/eea/helm-charts/commit/934578503aa8cef2f84ef39628d0721c8a32cfe4)]

### Version 2.9.0 - 27 May 2026
- Automated release of [eeacms/plonesaas:5.2.13-36](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`203759f8`](https://github.com/eea/helm-charts/commit/203759f84479dd8d561fe44d9bcae01c4ace8ddd)]

### Version 2.8.0 - 21 May 2026
- Automated release of [eeacms/plonesaas:5.2.13-35](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`2713f259`](https://github.com/eea/helm-charts/commit/2713f2593d753334565a38476048db2742107c1f)]

### Version 2.7.0 - 19 May 2026
- Automated release of [eeacms/plonesaas:5.2.13-34](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`bd7fe5c2`](https://github.com/eea/helm-charts/commit/bd7fe5c2d662f7834fd94556e8b77d54eb75324b)]

### Version 2.6.4 - 04 May 2026
- Use HTTP probes for Varnish and climate-energy frontend health checks.

### Version 2.6.3 - 18 December 2025
- Release of dependent chart postfix:3.2.0 [EEA Jenkins - [`7bbb52a3`](https://github.com/eea/helm-charts/commit/7bbb52a37b36858206b0e83e0be340c4efed1f40)]

### Version 2.6.2 - 12 December 2025
- Remove industry from plonesaas [Dobricean Ioan Dorian - [`939e48ef`](https://github.com/eea/helm-charts/commit/939e48efb8aebe4f1d3f7f5a97d3cc23620602b8)]

### Version 2.6.1 - 25 August 2025
- Release of dependent chart postfix:3.1.0 [EEA Jenkins - [`aaeed463`](https://github.com/eea/helm-charts/commit/aaeed4631223442f3d8e28377cdfc3d81b639b8c)]

### Version 2.6.0 - 03 June 2025
- Automated release of [eeacms/plonesaas:5.2.13-33](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`18e8147`](https://github.com/eea/helm-charts/commit/18e814700272c7102507b150fdb316e7bf865857)]

### Version 2.5.0 - 28 May 2025
- Automated release of [eeacms/plonesaas:5.2.13-32](https://github.com/eea/eea.docker.plonesaas/releases) [EEA Jenkins - [`38ae67f`](https://github.com/eea/helm-charts/commit/38ae67fe5778fd91d9dea985fb666c1e7bdec542)]

### Version 2.4.7 - 14 April 2025
- Fixed redirect on circularity [valentinab25 - [`89378da`](https://github.com/eea/helm-charts/commit/89378da922adbea1e5dbaa729bb729510308274f)]

### Version 2.4.6 - 11 April 2025


### Version 2.4.5 - 29 August 2024
- Added `nginx.ingress.kubernetes.io/proxy-body-size: 100m` to `climate-energy-api-ingress.yaml`, refs #279315

### Version 2.4.4 - 29 August 2024
- Added "forests" redirection. Activated with forest.enabled.

### Version 2.4.3 - 29 August 2024
- Added the forest frontend. Made it possible to deactivate the debug instance. Both disabled by default.

### Version 2.4.2 - 16 August 2024
  <dd>Implement autoscaling for plone pods.
  Increase the timeout for plone startup to 900 seconds.
  Remove the default `nginx.ingress.kubernetes.io/proxy-body-size: 100m` from Ingress annotations.</dd>

### Version 2.4.1 - 15 August 2024
- Fix issue with /++api++/ path. The pluses were parsed with regex.

### Version 2.4.0
- Initial release. Version matching Rancher 1 catalog version.
