# WISE MARINE frontend - Plone 6

This chart deployes the Wise Marine frontend app

## Values

| Key           | Type   | Default        | Description                                                               |
| ------------- | ------ | -------------- | ------------------------------------------------------------------------- |
| links.backend | string | NAME.NAMESPACE | Service name for varnish for backend instance, followed by the namespace. |

## Releases

### Version 1.53.2 - 28 December 2026
- fix Varnish VCL stamping Cache-Control=no-cache on every miss, defeating cache [Claudia Ifrim - [`2fe2782ff`](https://github.com/eea/helm-charts/commit/2fe2782ff5ec4fef484312d5e26b922f65094b9c)]

### Version 1.53.1 - 18 December 2026
- Automated release of nginx:1.31.11 [EEA Jenkins - [`e1b34cc57`](https://github.com/eea/helm-charts/commit/e1b34cc5750878da0c22bc6b107d1d396b21b3da)]

### Version 1.53.0 - 16 December 2026
- improve marine-frontend: harden pods, Secrets, per-workload NetworkPolicies, Varnish VCL, VPN-only /fallback_login

### Version 1.52.1 - 15 December 2026
- Automated release of [eeacms/plone-varnish:9.1-2.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`f0d962416`](https://github.com/eea/helm-charts/commit/f0d9624168d111058103e504e98cd94c46b7a73c)]

### Version 1.52.0 - 14 December 2026
- Automated release of [eeacms/marine-frontend:3.29.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`edce93e36`](https://github.com/eea/helm-charts/commit/edce93e36303a038c6d1c3e2c4a51f3454ca0558)]

### Version 1.51.6 - 10 December 2026
- release marine-frontend 3.28.0.beta.03 [laszlocseh - [`f38925380`](https://github.com/eea/helm-charts/commit/f38925380077485691f0133717fc7cc49a143f80)]

### Version 1.51.5 - 04 December 2026
- release marine-frontend 3.28.0.beta.02 [laszlocseh - [`b77c7f2b1`](https://github.com/eea/helm-charts/commit/b77c7f2b15487c61ecb149c57c1fda4bd84df11a)]

### Version 1.51.4 - 03 December 2026
- manual release marine-frontend:3.28.0.beta.01 [laszlocseh - [`52cc76862`](https://github.com/eea/helm-charts/commit/52cc76862710a1bbb93cacc4f9676e9519d97c47)]

### Version 1.51.2 - 26 November 2026
- Automated release of nginx:1.31.10 [Valentina Balan - [`d983c3d96`](https://github.com/eea/helm-charts/commit/d983c3d96270d7400eec81c96387f3c0e6d76583)]

### Version 1.51.1 - 20 November 2026
- Automated release of nginx:1.31.9 [EEA Jenkins - [`d88a256ad`](https://github.com/eea/helm-charts/commit/d88a256adbca4619f9b0cd733e75f52fe5498aec)]

### Version 1.51.0 - 19 November 2026
- Automated release of [eeacms/marine-frontend:3.28.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`edb1cbea7`](https://github.com/eea/helm-charts/commit/edb1cbea7a0860bfdb7d9a831876cecb108eb5cb)]

### Version 1.50.0 - 16 November 2026
- Automated release of [eeacms/marine-frontend:3.27.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`8893d5b25`](https://github.com/eea/helm-charts/commit/8893d5b258137cf081a9f0bfa6da8b59fc14583f)]

### Version 1.49.5 - 12 November 2026
- Automated release of [eeacms/plone-varnish:9.1-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`d96318486`](https://github.com/eea/helm-charts/commit/d96318486372f2358f7a45f6aa0f22d6751677f8)]

### Version 1.49.4 - 11 November 2026
- Automated release of [eeacms/plone-varnish:8.0-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`fd20b3bab`](https://github.com/eea/helm-charts/commit/fd20b3babdb62bff4ee32451c0df4f74618e318d)]

### Version 1.49.3 - 12 October 2026
- Automated release of [eeacms/marine-frontend:3.27.0.beta.03](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`23d50b25`](https://github.com/eea/helm-charts/commit/23d50b25743bad26ee911c016e82739410b19990)]

### Version 1.49.2 - 08 October 2026
- Automated release of [eeacms/marine-frontend:3.27.0.beta.02](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`a10dfa69`](https://github.com/eea/helm-charts/commit/a10dfa696827fd11d17df2e80490da7cbe634125)]

### Version 1.49.1 - 08 October 2026
- Automated release of [eeacms/marine-frontend:3.27.0.beta.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`b43c14fc`](https://github.com/eea/helm-charts/commit/b43c14fcdafff1469c014c660fc3150089775fcf)]

### Version 1.49.0 - 05 October 2026
- Automated release of [eeacms/marine-frontend:3.26.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`920d2d8e`](https://github.com/eea/helm-charts/commit/920d2d8e49f94a8f8a68ee17dacd18bef596408c)]

### Version 1.48.7 - 14 September 2026
- manual release 3.26.0-beta.06 [laszlocseh - [`e0e12379`](https://github.com/eea/helm-charts/commit/e0e123798cd02830e84bfcc72cc9a15b823d320e)]

### Version 1.48.6 - 28 August 2026
- release RAZZLE_PROXY_ES_DSN/QA_DSN env var changes [laszlocseh - [`5edf6318`](https://github.com/eea/helm-charts/commit/5edf631889953b9cd0af4ac623338c779a0a9cb2)]

### Version 1.48.5 - 21 August 2026
- Automated release of [eeacms/marine-frontend:3.26.0-beta.05](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`8ab9410d`](https://github.com/eea/helm-charts/commit/8ab9410d02f2aedf5e12ebe585e7391fa8d86d93)]

### Version 1.48.4 - 20 August 2026
- Automated release of [eeacms/marine-frontend:3.26.0-beta.04](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`e3d5c0c3`](https://github.com/eea/helm-charts/commit/e3d5c0c36e3ed130f7260c6274f6d585d3be2404)]

### Version 1.48.3 - 12 August 2026
- Automated release of [eeacms/marine-frontend:3.26.0-beta.03](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`d2fcbb8b`](https://github.com/eea/helm-charts/commit/d2fcbb8b3756fb801b041775a6561cd030869264)]

### Version 1.48.2 - 11 August 2026
- Automated release of [eeacms/marine-frontend:3.26.0-beta.02](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`68378526`](https://github.com/eea/helm-charts/commit/68378526f8f3ac923174d01428f4ee8c8b0a3a5c)]

### Version 1.48.1 - 10 August 2026
- Automated release of [eeacms/marine-frontend:3.26.0-beta.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`ec463898`](https://github.com/eea/helm-charts/commit/ec463898482e4c82da72bd85e81861a54d5095a9)]

### Version 1.48.0 - 30 June 2026
- Automated release of [eeacms/marine-frontend:3.25.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`22f4f9bb`](https://github.com/eea/helm-charts/commit/22f4f9bb089d5d5cdd91cb5fe2a48c927c50ffa9)]

### Version 1.47.1 - 29 June 2026
- Automated release of [eeacms/marine-frontend:3.25.0-beta.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`7afe9084`](https://github.com/eea/helm-charts/commit/7afe9084e3991e627b5a954050380c9edddc1b5f)]

### Version 1.47.0 - 21 June 2026
- Automated release of [eeacms/marine-frontend:3.24.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`07317379`](https://github.com/eea/helm-charts/commit/07317379ad5063fc4e604d7d985e0f6cbaad7da1)]

### Version 1.46.1 - 17 June 2026
- Automated release of [eeacms/marine-frontend:3.24.0-beta.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`d6fb8115`](https://github.com/eea/helm-charts/commit/d6fb8115c4e44aec70797db6c0d4e09c5921a178)]

### Version 1.46.0 - 15 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`aa330785`](https://github.com/eea/helm-charts/commit/aa330785df28cece99fbf8a797c811c845c0488c)]

### Version 1.45.8 - 15 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.08](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`9efd7c03`](https://github.com/eea/helm-charts/commit/9efd7c037598898be4504f81fbb9d2b633449785)]

### Version 1.45.7 - 12 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.07](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`78dc3cdf`](https://github.com/eea/helm-charts/commit/78dc3cdf9f11160679cd88d0de94cf07d5742f4f)]

### Version 1.45.6 - 12 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.06](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`5c60ff2c`](https://github.com/eea/helm-charts/commit/5c60ff2caddef36a9bcdc977819f5e1f0051d29d)]

### Version 1.45.5 - 12 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.05](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`b4a8a41b`](https://github.com/eea/helm-charts/commit/b4a8a41b25c49e75bb372cde934aa7a48afacfd2)]

### Version 1.45.4 - 11 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.04](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`b378e602`](https://github.com/eea/helm-charts/commit/b378e602efdbb1a1ff14166ed19ceaed37bb55f0)]

### Version 1.45.3 - 11 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.03](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`353724ee`](https://github.com/eea/helm-charts/commit/353724eefe6dbe76e3e35a02572969150550561d)]

### Version 1.45.2 - 11 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.02](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`9ad54d80`](https://github.com/eea/helm-charts/commit/9ad54d80677e2eea8c093df6c153c798bb4df849)]

### Version 1.45.1 - 10 June 2026
- Automated release of [eeacms/marine-frontend:3.23.0-beta.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`84cba3fb`](https://github.com/eea/helm-charts/commit/84cba3fbe89f3b8a0b3f9eaef197d3d236236a6b)]

### Version 1.45.0 - 03 June 2026
- Automated release of [eeacms/marine-frontend:3.22.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`0b51b512`](https://github.com/eea/helm-charts/commit/0b51b51262a6ad97c73e727c8c0664bd425f86bb)]

### Version 1.44.2 - 03 June 2026
- Update nginx to 1.31.1 - Refs [#304237](https://taskman.eionet.europa.eu/issues/304237) [valentinab25 - [`4bfc2397`](https://github.com/eea/helm-charts/commit/4bfc239771bf3f743c0be3a9344d7f4425cf6483)]

### Version 1.44.1 - 11 May 2026
- change ingress [Dobricean Ioan Dorian - [`b4fec459`](https://github.com/eea/helm-charts/commit/b4fec4599904401fa84589237f8ae3d0fa23ef2d)]

### Version 1.44.0 - 08 May 2026
- Automated release of [eeacms/marine-frontend:3.21.5](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`c6a70014`](https://github.com/eea/helm-charts/commit/c6a7001423754000e435de2f034f6187a5d87bf1)]

### Version 1.43.3 - 06 May 2026
- fix [Dobricean Ioan Dorian - [`2e42dda8`](https://github.com/eea/helm-charts/commit/2e42dda8b896077c7d68ddce60ef8cae155eed2b)]

### Version 1.43.2 - 06 May 2026
- add more exceptions [Dobricean Ioan Dorian - [`b314d1ec`](https://github.com/eea/helm-charts/commit/b314d1ec23ed27890393af68ca6aa7f5f7a9e7d3)]

### Version 1.43.1 - 06 May 2026
- fix msfd upgrade [Dobricean Ioan Dorian - [`45ceb144`](https://github.com/eea/helm-charts/commit/45ceb144454f7c32314bf4698d2a148571749a5e)]

### Version 1.43.0 - 30 April 2026
- Automated release of [eeacms/marine-frontend:3.21.4](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`6d205f6b`](https://github.com/eea/helm-charts/commit/6d205f6b4987cf871d96b0a297e110985e92fd20)]

### Version 1.42.0 - 28 April 2026
- Automated release of [eeacms/marine-frontend:3.21.3](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`5de2a318`](https://github.com/eea/helm-charts/commit/5de2a31836428f57e97f2915e68070b270919558)]

### Version 1.41.0 - 28 April 2026
- Automated release of [eeacms/marine-frontend:3.21.2-01.demo](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`0b201d5e`](https://github.com/eea/helm-charts/commit/0b201d5ef8301c7bf3a4e076f21cb695916f27dc)]

### Version 1.40.0 - 27 April 2026
- Automated release of [eeacms/marine-frontend:3.21.2](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`3c69064f`](https://github.com/eea/helm-charts/commit/3c69064feccced85018465e0da56ef4ff6f272a1)]

### Version 1.39.0 - 24 April 2026
- Automated release of [eeacms/marine-frontend:3.21.1](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`bfc033cd`](https://github.com/eea/helm-charts/commit/bfc033cdbaf89c825e0ffc65ad9db91ec55fcabd)]

### Version 1.38.3 - 02 April 2026
- Automated release of [eeacms/marine-frontend:3.21.1-beta.02](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`d82e48a7`](https://github.com/eea/helm-charts/commit/d82e48a7468994661facc0a01465b825f5608f84)]

### Version 1.38.2 - 06 March 2026
- add razzle_public_url [Dobricean Ioan Dorian - [`a2c17184`](https://github.com/eea/helm-charts/commit/a2c17184635c8c315404e7cf7e3ea72d9e28f796)]

### Version 1.38.1 - 23 February 2026
- Automated release of [eeacms/marine-frontend:3.21.1-beta.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`7247af18`](https://github.com/eea/helm-charts/commit/7247af18674c2e6419a61aac6e24acd0bf7a8ff6)]

### Version 1.38.0 - 18 February 2026
- bump marine-frontend version [laszlocseh - [`cd0c276a`](https://github.com/eea/helm-charts/commit/cd0c276a7b286a0aa8a4e121c063b7e55c8aee85)]

### Version 1.36.0 - 18 February 2026
- Automated release of [eeacms/marine-frontend:3.21.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`004a4f16`](https://github.com/eea/helm-charts/commit/004a4f16b7c1dbfd96257cf97349a284c3baa4c8)]

### Version 1.35.1 - 19 January 2026
- Automated release of [eeacms/plone-varnish:7.7-1.2](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`fbf52811`](https://github.com/eea/helm-charts/commit/fbf52811efab46418e9776536ec1870a90b24a69)]

### Version 1.35.0 - 15 January 2026
- Automated release of [eeacms/marine-frontend:3.20.0-demo.04](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`3d78ef53`](https://github.com/eea/helm-charts/commit/3d78ef53eff02a3cd3a0856950d1b5d3effcf7a5)]

### Version 1.34.1 - 14 January 2026
- fix ingress [Dobricean Ioan Dorian - [`bdc4904c`](https://github.com/eea/helm-charts/commit/bdc4904c69f565cfc417b91ae07fb43d21d0bed3)]

### Version 1.33.0 - 12 January 2026
- Automated release of [eeacms/marine-frontend:3.20.0-demo.03](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`20aae0bc`](https://github.com/eea/helm-charts/commit/20aae0bca458a801ce18cd631ba5233a1676e0c7)]

### Version 1.32.0 - 09 January 2026
- Automated release of [eeacms/marine-frontend:3.20.0-demo.02](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`fff556ae`](https://github.com/eea/helm-charts/commit/fff556ae21139280663245239ab90558884b3aa0)]

### Version 1.31.14 - 30 December 2025
- fix ingres [Dobricean Ioan Dorian - [`568ca1bd`](https://github.com/eea/helm-charts/commit/568ca1bde4b85121e44d88519266d686f1cb8a40)]

### Version 1.31.12 - 28 December 2025
- fix ingress [Dobricean Ioan Dorian - [`8e534780`](https://github.com/eea/helm-charts/commit/8e534780fbc112a0d6cf865f1b38e5cfbe1fd848)]

### Version 1.31.11 - 28 December 2025
- fix ingresses [Dobricean Ioan Dorian - [`f0dd4b10`](https://github.com/eea/helm-charts/commit/f0dd4b1049de13196411e89369cc605b57e9596f)]

### Version 1.31.10 - 28 December 2025
- add missing variabiles [Dobricean Ioan Dorian - [`4b95e415`](https://github.com/eea/helm-charts/commit/4b95e415cf435901e9bef4c3d5cfd076c513318c)]

### Version 1.31.9 - 28 December 2025
- variables missing [Dobricean Ioan Dorian - [`e1ac1367`](https://github.com/eea/helm-charts/commit/e1ac136769a84e113234512935cc8e06ac093c4e)]

### Version 1.31.8 - 28 December 2025
- fix ingress [Dobricean Ioan Dorian - [`cc9c4800`](https://github.com/eea/helm-charts/commit/cc9c48004c7f9532da4cf4eee50b6c2fc60139ce)]

### Version 1.31.6 - 28 December 2025
- fix ingress [Dobricean Ioan Dorian - [`bfce8512`](https://github.com/eea/helm-charts/commit/bfce8512d66445e939ed28b11d73fc8c8648d976)]

### Version 1.31.4 - 24 December 2025
- fix ingress [Dobricean Ioan Dorian - [`0baa76e5`](https://github.com/eea/helm-charts/commit/0baa76e54cf5bb38c5016b064802b4bb53ea8b8d)]

### Version 1.31.3 - 15 December 2025
- fix logo [Dobricean Ioan Dorian - [`728aab3b`](https://github.com/eea/helm-charts/commit/728aab3bfb02cb7c16f6bc56d996cd1b6373cf42)]

### Version 1.31.2 - 15 December 2025
- homepage [Dobricean Ioan Dorian - [`cef78d14`](https://github.com/eea/helm-charts/commit/cef78d140fd2a4b29b42110dbbf3d590c275e524)]

### Version 1.31.1 - 15 December 2025
- Add homapge ingress [Dobricean Ioan Dorian - [`5efb0a66`](https://github.com/eea/helm-charts/commit/5efb0a66dc528e706e8382ece1b9677ef4ef1df8)]

### Version 1.31.0 - 12 December 2025
- Automated release of [eeacms/marine-frontend:3.20.0-demo.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`e59395c6`](https://github.com/eea/helm-charts/commit/e59395c6d6ea8a38e3bb89d1ec5913a49dc13f06)]

### Version 1.30.0 - 27 November 2025
- Automated release of [eeacms/marine-frontend:3.19.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`891be4c5`](https://github.com/eea/helm-charts/commit/891be4c5dbfb7ea645e18c0a17b4024d567b9f7d)]

### Version 1.29.0 - 25 November 2025
- Automated release of [eeacms/marine-frontend:3.19.0-demo.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`a9facda4`](https://github.com/eea/helm-charts/commit/a9facda4fa8e028c2a0208805aadd83502f934d2)]

### Version 1.28.0 - 24 November 2025
- Automated release of [eeacms/marine-frontend:3.18.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`de18d42a`](https://github.com/eea/helm-charts/commit/de18d42aa2a9400b30c955bd46041f014a3dbeb8)]

### Version 1.27.0 - 21 November 2025
- Automated release of [eeacms/marine-frontend:3.18.0-demo.06](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`4b388fa7`](https://github.com/eea/helm-charts/commit/4b388fa73aba66d7770f62666a66c4d3fc5a0c26)]

### Version 1.26.0 - 17 November 2025
- Automated release of [eeacms/marine-frontend:3.18.0-demo.05](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`9a71fb43`](https://github.com/eea/helm-charts/commit/9a71fb43aecc519247da9ecc8fea975fdf9c1b1d)]

### Version 1.25.0 - 12 November 2025
- Automated release of [eeacms/marine-frontend:3.18.0-demo.03](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`2a74bad8`](https://github.com/eea/helm-charts/commit/2a74bad83c2e97ec534da9b52e0aa072a7b7b69d)]

### Version 1.24.0 - 10 November 2025
- Automated release of [eeacms/marine-frontend:3.18.0-demo.02](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`674f2d32`](https://github.com/eea/helm-charts/commit/674f2d32b3812e1de0465ac7334a4bc01a2b0558)]

### Version 1.23.0 - 04 November 2025
- Automated release of [eeacms/marine-frontend:3.18.0-demo.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`3a5e5c64`](https://github.com/eea/helm-charts/commit/3a5e5c64e477dbd016025b3998610deeb3a61281)]

### Version 1.22.0 - 31 October 2025
- Automated release of [eeacms/marine-frontend:3.18.0.demo.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`2b842b33`](https://github.com/eea/helm-charts/commit/2b842b334b1b8df5c88ad729af081c69882e38c6)]

### Version 1.21.0 - 29 October 2025
- Automated release of [eeacms/marine-frontend:3.17.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`8c940a0c`](https://github.com/eea/helm-charts/commit/8c940a0cc6002d3f8bb3cdd4a2f221ef3b99c1f9)]

### Version 1.20.0 - 24 October 2025
- Automated release of [eeacms/marine-frontend:3.16.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`cc036f6a`](https://github.com/eea/helm-charts/commit/cc036f6afca43455e21d2f500dc2ef2cd0d08463)]

### Version 1.19.0 - 22 October 2025
- Automated release of [eeacms/marine-frontend:3.16.0.demo.03](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`dc194dbc`](https://github.com/eea/helm-charts/commit/dc194dbc0354c4a3a09dcde46ad220625ad29270)]

### Version 1.18.0 - 21 October 2025
- Automated release of [eeacms/marine-frontend:3.16.0.demo.02](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`2e4e48e0`](https://github.com/eea/helm-charts/commit/2e4e48e07b046558c5cbe67df16a3d5bead9d7ee)]

### Version 1.17.0 - 10 October 2025
- Automated release of [eeacms/marine-frontend:3.16.0.demo.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`d698b5ec`](https://github.com/eea/helm-charts/commit/d698b5ecd5483c81807f5c0aba19d5b2da363f8f)]

### Version 1.16.0 - 10 October 2025
- Automated release of [eeacms/marine-frontend:3.14.0.prod.01](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`0215e937`](https://github.com/eea/helm-charts/commit/0215e9373d4c3bdfc47769cd1868212001e3bd2b)]

### Version 1.15.0 - 07 October 2025
- Automated release of [eeacms/marine-frontend:3.15.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`6c0b556a`](https://github.com/eea/helm-charts/commit/6c0b556acf3bb1d0e689f759e592f99385ddfd09)]

### Version 1.14.0 - 07 October 2025
- Automated release of [eeacms/marine-frontend:3.15.0.demo.06](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`b728444d`](https://github.com/eea/helm-charts/commit/b728444dee33647ed58bb8d034426c97118064fd)]

### Version 1.13.0 - 07 October 2025
- Automated release of [eeacms/marine-frontend:3.15.0.demo.05](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`49a66126`](https://github.com/eea/helm-charts/commit/49a66126a4ca5fc47089260c048dc1ad2647c90b)]

### Version 1.12.0 - 16 September 2025

- Automated release of [eeacms/marine-frontend:1.23.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`423e6d26`](https://github.com/eea/helm-charts/commit/423e6d26150c67e783605d69c8db0c301296efd8)]

### Version 1.11.0 - 15 September 2025

- Automated release of [eeacms/marine-frontend:1.22.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`b68e0034`](https://github.com/eea/helm-charts/commit/b68e003482faf9db39b8b5f5ee036ce9cd6907e3)]

### Version 1.10.0 - 02 September 2025

- Automated release of [eeacms/marine-frontend:1.21.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`8d081aca`](https://github.com/eea/helm-charts/commit/8d081acad8c098490572d7881f927398b99a3c8a)]

### Version 1.9.0 - 02 September 2025

- Automated release of [eeacms/marine-frontend:1.20.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`5304df3a`](https://github.com/eea/helm-charts/commit/5304df3ab39529a1193e07fe0ec0afb07f5529bf)]

### Version 1.8.0 - 20 August 2025

- Automated release of [eeacms/marine-frontend:1.19.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`5c3ff650`](https://github.com/eea/helm-charts/commit/5c3ff650bce5f94157a775416dcbf4c044778e0e)]

### Version 1.7.0 - 12 August 2025

- Automated release of [eeacms/marine-frontend:1.18.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`e742c990`](https://github.com/eea/helm-charts/commit/e742c9904e31044c089dedcd5c6e7f15358926fb)]

### Version 1.6.0 - 08 August 2025

- Automated release of [eeacms/marine-frontend:1.17.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`dea7217d`](https://github.com/eea/helm-charts/commit/dea7217dc502f26a42ee9c1bead27ba400361abd)]

### Version 1.5.0 - 06 August 2025

- Automated release of [eeacms/marine-frontend:1.16.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`705ccb66`](https://github.com/eea/helm-charts/commit/705ccb662d05d2bed9c9349e3e3fa2c6f042c83d)]

### Version 1.4.2 - 01 August 2025

- Automated release of [eeacms/plone-varnish:7.7-1.1](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`69d67840`](https://github.com/eea/helm-charts/commit/69d67840c1dee3ed4cf3ef3fb2e735b19474587b)]

### Version 1.4.1 - 21 May 2025

- Automated release of [eeacms/plone-varnish:7.7-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`6dfa0a9`](https://github.com/eea/helm-charts/commit/6dfa0a9ee178c65428561851b78113c762859c2a)]

### Version 1.4.0 - 16 May 2025

- Automated release of [eeacms/marine-frontend:1.15.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`3e3e4b3`](https://github.com/eea/helm-charts/commit/3e3e4b32fb9fa187a8e342b40a13d096f5ef20ca)]

### Version 1.3.1 - 16 April 2025

- Added debug deployment with volume for dev adddons [valentinab25 - [`ad6c433`](https://github.com/eea/helm-charts/commit/ad6c433e289e5ec796b6aed8a46ab16f366ba51b)]

### Version 1.3.0 - 02 April 2025

- Automated release of [eeacms/marine-frontend:1.14.0](https://github.com/eea/marine-frontend/releases) [EEA Jenkins - [`8c38ff0`](https://github.com/eea/helm-charts/commit/8c38ff0bb87494e5e85b0f4614a245d46830e88c)]

### Version 1.2.2 - 31 March 2025

- Added variable to allow empty certificate name for default certificate [valentinab25 - [`f8e7b62`](https://github.com/eea/helm-charts/commit/f8e7b627bd0e1ede8fa7e16a5b39a7665cbf89bb)]

### Version 1.2.1 - 12 March 2025

- Automated release of [eeacms/plone-varnish:7.6-1.0](https://github.com/eea/plone-varnish/releases)

### Version 1.2.0 - 24 February 2025

- Automated release of eeacms/marine-frontend:1.12.0

### Version 1.0.2

- Rename services to be frontend

### Version 1.0.1

- Add http probes to volto

### Version 1.0.0

- Initial release. Version matching Rancher 1 catalog version.
