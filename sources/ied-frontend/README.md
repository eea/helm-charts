# European Industrial Emissions Portal frontend - Plone 6

This chart deployes the European Industrial Emissions Portal frontend app

## Values

| Key           | Type   | Default        | Description                                                               |
| ------------- | ------ | -------------- | ------------------------------------------------------------------------- |
| links.backend | string | NAME.NAMESPACE | Service name for varnish for backend instance, followed by the namespace. |

## Releases

### Version 1.50.1 - 28 December 2026
- fix Varnish VCL stamping Cache-Control=no-cache on every miss, defeating cache [Claudia Ifrim - [`e2be67e2f`](https://github.com/eea/helm-charts/commit/e2be67e2fd16f0fd50b00f1a9fd0f5223a3ad537)]

### Version 1.50.0 - 16 December 2026
- Return 404 for local login pages (fallback_login, register, passwordreset, change-password), like advisory-board [Dobricean Ioan Dorian - [`ccf02d9`](https://github.com/eea/helm-charts/commit/ccf02d9343a474ee067541a982047959b5db81e2)]

### Version 1.49.0 - 16 December 2026
- Security hardening (same as BISE): non-root read-only pods, credentials in a Secret, opt-in NetworkPolicies, dedicated ServiceAccounts, emptyDir sizeLimits [Dobricean Ioan Dorian - [`54ea01c`](https://github.com/eea/helm-charts/commit/54ea01c7c6d35a0cd95a36924b676371b65b6212)]

### Version 1.48.1 - 15 December 2026
- Automated release of [eeacms/plone-varnish:9.1-2.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`e1d14ef9f`](https://github.com/eea/helm-charts/commit/e1d14ef9f8286aab9a6d022e38a6b39d813079a6)]

### Version 1.48.0 - 03 December 2026
- release eeacms/ied-frontend:1.4.0 [valentinab25 - [`125ac9cb9`](https://github.com/eea/helm-charts/commit/125ac9cb9cbfe07fb2e153d8ff46da8268a4cb8c)]

### Version 1.47.2 - 12 November 2026
- Automated release of [eeacms/plone-varnish:9.1-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`3cdf6c49e`](https://github.com/eea/helm-charts/commit/3cdf6c49e38e4761d29222280a03b78b11933092)]

### Version 1.47.1 - 11 November 2026
- Automated release of [eeacms/plone-varnish:8.0-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`0498c6f58`](https://github.com/eea/helm-charts/commit/0498c6f580602e5e025b0358c398b4d96525dcce)]

### Version 1.47.0 - 09 November 2026
- Automated release of [eeacms/ied-frontend:1.3.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`7f52e4794`](https://github.com/eea/helm-charts/commit/7f52e4794d7267ea1cb2af559471c6743072f57c)]

### Version 1.46.0 - 08 September 2026
- Automated release of [eeacms/ied-frontend:1.2.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`7523b908`](https://github.com/eea/helm-charts/commit/7523b908c986df2ac038e36beac4746c7b6c6094)]

### Version 1.45.0 - 20 August 2026
- Automated release of [eeacms/ied-frontend:1.1.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`52f0e712`](https://github.com/eea/helm-charts/commit/52f0e712f9cdb01ae322eebdb15d80862b400054)]

### Version 1.44.0 - 19 August 2026
- Automated release of [eeacms/ied-frontend:1.0.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`a0e8a94f`](https://github.com/eea/helm-charts/commit/a0e8a94f9856fa4ca4bb649fb1d7315108434aa2)]

### Version 1.43.9 - 01 June 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.9](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`b2d89da1`](https://github.com/eea/helm-charts/commit/b2d89da1c915d7c85780f4eb240f1c05fed36ef5)]

### Version 1.43.8 - 01 June 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.8](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`b5f320d6`](https://github.com/eea/helm-charts/commit/b5f320d6ee912ce6ff30fda78b1cd43de8af84f5)]

### Version 1.43.7 - 01 June 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.7](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`10e9531a`](https://github.com/eea/helm-charts/commit/10e9531ab1d7231b8d7f5e17e5dd1571ec54ee49)]

### Version 1.43.6 - 01 June 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.6](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`ef587168`](https://github.com/eea/helm-charts/commit/ef587168faead0c3cb2b884eaa2e03d5d9fa5b13)]

### Version 1.43.5 - 01 June 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.5](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`8494c366`](https://github.com/eea/helm-charts/commit/8494c3662e334655d5f6c22e0d3dfb31f0316c27)]

### Version 1.43.4 - 01 June 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.4](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`b791c9df`](https://github.com/eea/helm-charts/commit/b791c9df8433db7f2e6acb95c20b70f511959c23)]

### Version 1.43.3 - 31 May 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.3](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`13b92acc`](https://github.com/eea/helm-charts/commit/13b92acc91f13b9e33d4677b5dede60fa1cc2379)]

### Version 1.43.2 - 29 May 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.2](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`46b22bed`](https://github.com/eea/helm-charts/commit/46b22bedbc090d349c73cfee072dd7616aa6d85b)]

### Version 1.43.1 - 28 May 2026
- Automated release of [eeacms/ied-frontend:1.0.0-beta.1](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`087eff46`](https://github.com/eea/helm-charts/commit/087eff46c9ee86a10ee21707ab97b6943951f068)]

### Version 1.43.0 - 30 March 2026
- Automated release of [eeacms/ied-frontend:0.52.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`3340efe6`](https://github.com/eea/helm-charts/commit/3340efe64e32f76ba75ff5a7cf3f8c0a889af258)]

### Version 1.42.4 - 24 March 2026
- fix csp headers [Teodor - [`fb8b05aa`](https://github.com/eea/helm-charts/commit/fb8b05aa701ac6bbd34a72011429658ed26b2933)]

### Version 1.42.3 - 24 March 2026
- update security headers [Teodor - [`5731cfda`](https://github.com/eea/helm-charts/commit/5731cfda8d5ce8aa6c605a8811387ac686dda1f4)]

### Version 1.42.1 - 24 March 2026
- update security headers for ied-frontend [Teodor - [`207a3cce`](https://github.com/eea/helm-charts/commit/207a3cce17470a493fbea6cb53d36de289c3cf9c)]

### Version 1.39.0 - 28 January 2026
- Automated release of [eeacms/ied-frontend:0.50.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`843bbf63`](https://github.com/eea/helm-charts/commit/843bbf63b8266ee55977b61bf5020dae47347e2a)]

### Version 1.38.0 - 28 January 2026
- Automated release of [eeacms/ied-frontend:0.49.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`46748e62`](https://github.com/eea/helm-charts/commit/46748e62ef3c61e634cabf600d5c49ef99fea791)]

### Version 1.37.0 - 23 January 2026
- Automated release of [eeacms/ied-frontend:0.48.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`b7c33b4b`](https://github.com/eea/helm-charts/commit/b7c33b4b68cabda53592aa5a43f430be759ce313)]

### Version 1.36.1 - 19 January 2026
- Automated release of [eeacms/plone-varnish:7.7-1.2](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`107b8539`](https://github.com/eea/helm-charts/commit/107b8539d0d4dd71a911dfec66fc55f46f20d5b9)]

### Version 1.36.0 - 11 December 2025
- Automated release of [eeacms/ied-frontend:0.45.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`cae02e12`](https://github.com/eea/helm-charts/commit/cae02e12a1eb2fec908b11ab0c7d43890213c11a)]

### Version 1.35.0 - 08 December 2025
- Automated release of [eeacms/ied-frontend:0.44.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`73d4a50c`](https://github.com/eea/helm-charts/commit/73d4a50c8c7b48f5879490280141df21535818a6)]

### Version 1.34.0 - 04 December 2025
- Automated release of [eeacms/ied-frontend:0.43.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`e5df3fda`](https://github.com/eea/helm-charts/commit/e5df3fda82836aabce3508e0a190c019e30e2882)]

### Version 1.33.0 - 03 December 2025
- Automated release of [eeacms/ied-frontend:0.42.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`0589747e`](https://github.com/eea/helm-charts/commit/0589747e81c57ac8c8c9132c8b3fe1c5b917197f)]

### Version 1.32.0 - 02 December 2025
- Automated release of [eeacms/ied-frontend:0.40.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`206aaa3c`](https://github.com/eea/helm-charts/commit/206aaa3c57b81bd7f431c6b79b0acd0efbe3a345)]

### Version 1.31.1 - 02 December 2025
- add razzle_public_url [Dobricean Ioan Dorian - [`ed5ec4e4`](https://github.com/eea/helm-charts/commit/ed5ec4e4f1b0a41de1734019b546f0f21ca46774)]

### Version 1.31.0 - 19 September 2025
- Automated release of [eeacms/ied-frontend:0.39.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`5f0d38e5`](https://github.com/eea/helm-charts/commit/5f0d38e5d6197572af09d216e8260783fdb55f9d)]

### Version 1.30.0 - 19 September 2025
- Automated release of [eeacms/ied-frontend:0.38.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`afc32a02`](https://github.com/eea/helm-charts/commit/afc32a0225039dfd99727c2386586a4c70995f35)]

### Version 1.29.0 - 17 September 2025
- Automated release of [eeacms/ied-frontend:0.37.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`bb2943e7`](https://github.com/eea/helm-charts/commit/bb2943e783c4d83caea2fe4af05c721ec00f4bf9)]

### Version 1.28.0 - 17 September 2025
- Automated release of [eeacms/ied-frontend:0.36.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`b316d1e5`](https://github.com/eea/helm-charts/commit/b316d1e5d9fbe43f75e982ed96e86198662a14bb)]

### Version 1.27.0 - 18 August 2025
- Automated release of [eeacms/ied-frontend:0.33.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`84387ac4`](https://github.com/eea/helm-charts/commit/84387ac4bfdec065675f7370a32f70a88c17aeb6)]

### Version 1.26.0 - 18 August 2025
- Automated release of [eeacms/ied-frontend:0.32.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`6c91f04d`](https://github.com/eea/helm-charts/commit/6c91f04dd4954dc010b69d77a93ae2feb7d2c2c3)]

### Version 1.25.0 - 14 August 2025
- Automated release of [eeacms/ied-frontend:0.31.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`b306ecfc`](https://github.com/eea/helm-charts/commit/b306ecfc5c9565b925ecf2dd692a86569397b6e3)]

### Version 1.24.1 - 01 August 2025
- Automated release of [eeacms/plone-varnish:7.7-1.1](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`a74f43dd`](https://github.com/eea/helm-charts/commit/a74f43dd2bb966496f831414fff42ccd012510f5)]

### Version 1.24.0 - 15 July 2025
- Automated release of [eeacms/ied-frontend:0.29.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`f71ce1a7`](https://github.com/eea/helm-charts/commit/f71ce1a73c94f2f381304b89ccc9bd72e98fa846)]

### Version 1.23.0 - 15 July 2025
- Automated release of [eeacms/ied-frontend:0.28.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`16ebbda9`](https://github.com/eea/helm-charts/commit/16ebbda902203a13a3d5bbced27927dd0a67f454)]

### Version 1.22.0 - 30 June 2025
- Automated release of [eeacms/ied-frontend:0.27.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`61f1c8fe`](https://github.com/eea/helm-charts/commit/61f1c8fe713ce81fc42963cb85c8265d3b2fd154)]

### Version 1.21.0 - 30 June 2025
- Automated release of [eeacms/ied-frontend:0.26.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`de06c031`](https://github.com/eea/helm-charts/commit/de06c031a51db1ebb1e4b3dae3b2b5f35f1e67ec)]

### Version 1.20.0 - 27 June 2025
- Automated release of [eeacms/ied-frontend:0.25.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`c65347de`](https://github.com/eea/helm-charts/commit/c65347de9b974923047320d9eed1837604707079)]

### Version 1.19.0 - 02 June 2025
- Automated release of [eeacms/ied-frontend:0.24.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`75e54f8`](https://github.com/eea/helm-charts/commit/75e54f87c9c4565a1d3e27d83e23cac0a41432fd)]

### Version 1.18.0 - 26 May 2025
- Automated release of [eeacms/ied-frontend:0.23.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`6798215`](https://github.com/eea/helm-charts/commit/679821511ddcb50c96f012d4fa8021069e89b44e)]

### Version 1.17.0 - 21 May 2025
- Automated release of [eeacms/ied-frontend:0.22.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`1bfac28`](https://github.com/eea/helm-charts/commit/1bfac28f2bcf70eb7523d187b4164590ad5e1903)]

### Version 1.16.0 - 21 May 2025
- Automated release of [eeacms/ied-frontend:0.21.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`66e2465`](https://github.com/eea/helm-charts/commit/66e24658af93dc52e4037a121443bdeadc81efec)]

### Version 1.15.1 - 21 May 2025
- Automated release of [eeacms/plone-varnish:7.7-1.0](https://github.com/eea/plone-varnish/releases) [EEA Jenkins - [`b705cd6`](https://github.com/eea/helm-charts/commit/b705cd61bf6d3c95952c84e240e18c11995f73d4)]

### Version 1.15.0 - 20 May 2025
- Automated release of [eeacms/ied-frontend:0.20.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`244d4f9`](https://github.com/eea/helm-charts/commit/244d4f96889f25b7a75fee164b432def943e16b0)]

### Version 1.14.0 - 16 May 2025
- Automated release of [eeacms/ied-frontend:0.19.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`93b0eb7`](https://github.com/eea/helm-charts/commit/93b0eb7c0404568ddf95a85f061f337a7e9e4fa3)]

### Version 1.13.0 - 14 May 2025
- Automated release of [eeacms/ied-frontend:0.18.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`c5375fd`](https://github.com/eea/helm-charts/commit/c5375fd36b57f09973a83bc91e379aef21801ecc)]

### Version 1.12.0 - 12 May 2025
- Automated release of [eeacms/ied-frontend:0.17.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`bdb4b4b`](https://github.com/eea/helm-charts/commit/bdb4b4bcb080030405fe3e3c37ff5bf8ec110b1a)]

### Version 1.11.0 - 08 May 2025
- Automated release of [eeacms/ied-frontend:0.16.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`67493d9`](https://github.com/eea/helm-charts/commit/67493d9f42542d79fc37cf050a231c4f755a1302)]

### Version 1.10.0 - 08 May 2025
- Automated release of [eeacms/ied-frontend:0.15.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`c5da595`](https://github.com/eea/helm-charts/commit/c5da595199bcff9e9ff69f0beb7693de83430be5)]

### Version 1.9.0 - 16 April 2025
- Automated release of [eeacms/ied-frontend:0.14.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`7ca7929`](https://github.com/eea/helm-charts/commit/7ca7929ab2e001c17c9a124d540fc983c7942ed7)]

### Version 1.8.1 - 16 April 2025
- Add debug deployment with addons volume [valentinab25 - [`836fda7`](https://github.com/eea/helm-charts/commit/836fda73df60fe3b19941fe5e2e23f5cf9a985f2)]

### Version 1.8.0 - 10 April 2025
- Automated release of [eeacms/ied-frontend:0.13.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`8ede961`](https://github.com/eea/helm-charts/commit/8ede961ab31350dcc2bf01e0dbd5234316d4df66)]

### Version 1.7.0 - 03 April 2025
- Automated release of [eeacms/ied-frontend:0.12.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`1ebcdd8`](https://github.com/eea/helm-charts/commit/1ebcdd83ce715962583e6440bd26d158c0131bbd)]

### Version 1.6.0 - 02 April 2025
- Automated release of [eeacms/ied-frontend:0.11.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`fbc41fd`](https://github.com/eea/helm-charts/commit/fbc41fd8b7bb6304c6a1bc4410ba74da4b47d56d)]

### Version 1.5.1 - 31 March 2025
- Added tls boolean variable, allow empty certificate name for default certificate [valentinab25 - [`e4244bb`](https://github.com/eea/helm-charts/commit/e4244bb8fcce600d111d7cac20b0206cd294944a)]

### Version 1.5.0 - 17 March 2025
- Automated release of [eeacms/ied-frontend:0.6.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`5755995`](https://github.com/eea/helm-charts/commit/575599536abda06edd3a58ddd24c82d8229d0bd3)]

### Version 1.4.0 - 14 March 2025
- Automated release of [eeacms/ied-frontend:0.5.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`2c74947`](https://github.com/eea/helm-charts/commit/2c74947424f8a6d5049736b368c3579f05bc2c83)]

### Version 1.3.0 - 14 March 2025
- Automated release of [eeacms/ied-frontend:0.4.0](https://github.com/eea/ied-frontend/releases) [EEA Jenkins - [`265dfcb`](https://github.com/eea/helm-charts/commit/265dfcbca605c5473fed6f77a280bb3b361666a6)]

### Version 1.2.0 - 12 March 2025
- Automated release of [eeacms/ied-frontend:0.3.0](https://github.com/eea/ied-frontend/releases)

### Version 1.1.0 - 12 March 2025
- Automated release of [eeacms/ied-frontend:0.2.0](https://github.com/eea/ied-frontend/releases)

### Version 1.0.1 - 12 March 2025
- Automated release of [eeacms/plone-varnish:7.6-1.0](https://github.com/eea/plone-varnish/releases)

### Version 1.0.0

- Initial release.
