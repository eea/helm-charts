# Reportnet Local Converters

The Reportek local converters is an addon Product for local conversions scripts.

[See more](https://github.com/eea/eea.docker.reportek.local-converters)

## Configuration

- `timezone` - Time zone.
- `podSecurityContext` / `securityContext` - Default: RuntimeDefault seccomp; non-root 1000:1000 (the image user `zope-www`), no privilege escalation, all capabilities dropped, read-only root filesystem (`/opt/local_converters/var`, `/tmp` and the home directory are emptyDirs).
- `tmpSizeLimit` - Size limit of the `/tmp` emptyDir, where the converters unpack and convert the uploaded files. Defaults to "" (no limit).
- `networkPolicy.enabled` - Enable network policy. Defaults to true.
- `networkPolicy.allowedComponents` - Components (`app.kubernetes.io/component`) of the pods of the same release allowed in on 5000. Defaults to [] (no one): the parent chart sets it.
- `networkPolicy.additionalIngress` - Additional ingress rules to be added to the default ones. Defaults to [].
- `networkPolicy.additionalEgress` - Egress rules. Defaults to [] (deny all).
- `networkPolicy.spec` - Other NetworkPolicy spec keys; `podSelector`, `policyTypes`, `ingress` and `egress` are rejected (use the `additional*` lists). Defaults to {}.

Default network policy includes:
- Ingress:
  - Allow access on 5000 only from the `networkPolicy.allowedComponents` pods of the release.
- Egress:
  - Default deny.

## Releases

### Version 0.1.17 - 11 December 2026
- Docs: read-only root filesystem, tmpSizeLimit, ingress from allowedComponents [Olimpiu Rob - [`d30bd0fb3`](https://github.com/eea/helm-charts/commit/d30bd0fb38bc9a0a637574a03506834231aaed91)]

### Version 0.1.16 - 10 December 2026
- Read-only root filesystem with emptyDirs for var, /tmp and home, runAsNonRoot on the pod, ingress only from the allowedComponents set by the parent (none by default), harden the test pod [Olimpiu Rob - [`909d265d1`](https://github.com/eea/helm-charts/commit/909d265d1c193e4b7f44600bc7c390dbf00b996c)]

### Version 0.1.15 - 09 December 2026
- Automated release of [eeacms/reportek-local-converters:3.3.4](https://github.com/eea/eea.docker.reportek.local-converters/releases) [EEA Jenkins - [`488a5e11a`](https://github.com/eea/helm-charts/commit/488a5e11a934234c453c3ea76dcdc73e3be2bb23)]

### Version 0.1.14 - 03 December 2026
- enforce non-root with all capabilities dropped, explicit deny-all egress, policy guard, pinned helm test [Olimpiu Rob - [`10494a3f8`](https://github.com/eea/helm-charts/commit/10494a3f8168de39a7b081673568bf1421d27d63)]

### Version 0.1.13 - 25 June 2026
- Updated appVersion to 3.3.2 [Olimpiu Rob - [`430f6620`](https://github.com/eea/helm-charts/commit/430f6620b5c97cf166df21bf24016f18c0cbcdeb)]

### Version 0.1.12 - 25 June 2026
- Updated appVersion to 3.3.1 [Olimpiu Rob - [`79f5f5b4`](https://github.com/eea/helm-charts/commit/79f5f5b46fe916ebb822a8561614c93927213af3)]

### Version 0.1.11 - 24 June 2026
- Updated appVersion to 3.3.0 [Olimpiu Rob - [`5d5b7e09`](https://github.com/eea/helm-charts/commit/5d5b7e09eecc83ad49cb1df7124918c5a9387a3d)]

### Version 0.1.10 - 23 June 2026
- Updated appVersion to 3.2.2 [Olimpiu Rob - [`6c5a2bc3`](https://github.com/eea/helm-charts/commit/6c5a2bc3b5b4d471658c4e80410337b9966454e7)]

### Version 0.1.9 - 23 June 2026
- Updated appVersion to 3.2.1 [Olimpiu Rob - [`4397d467`](https://github.com/eea/helm-charts/commit/4397d467d2ecbde4b0a6f1c4767e995cb49d9343)]

### Version 0.1.8 - 23 June 2026
- Updated appVersion to 3.2.0 [Olimpiu Rob - [`f2622dc7`](https://github.com/eea/helm-charts/commit/f2622dc7eb8540616e7480b7b0def8760ea69b0f)]

### Version 0.1.7 - 23 June 2026
- Updated appVersion to 3.1.0 [Olimpiu Rob - [`28cdc297`](https://github.com/eea/helm-charts/commit/28cdc297dac7ee248d20905e17052d8ebd4f5d56)]

### Version 0.1.6
- Increase granularity of the network policy.

### Version 0.1.5
- Renamed network policy metadata component label to network-policy.

### Version 0.1.4
- Added NetworkPolicy support.

### Version 0.1.3
- Tweaked hpa name.
- Fixed README.

### Version 0.1.2
- Some refactoring and added component label.

### Version 0.1.1
- Added enabled flag.

### Version 0.1.0
- Initial release.
