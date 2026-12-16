# Reportnet Clamav Scanner

Clamav scanner for Reportek.

## Configuration

- `timezone` - Time zone.
- `maxFileSize` - Maximum file size to scan.
- `maxScanSize` - Maximum scan size.
- `streamMaxLength` - Maximum stream length.
- `extraClamdConf` / `extraFreshclamConf` - Extra directives appended to `clamd.conf` / `freshclam.conf`.
- `storage` - Size of the persistent volume claim.
- `storageName` - Name of the persistent volume claim.
- `podSecurityContext` / `securityContext` - freshclam and clamd run as the image's `clamav` user (uid 100, gid 101), started by the chart instead of the image's root-only `/init`. Defaults: runAsNonRoot, RuntimeDefault seccomp, no privilege escalation, all capabilities dropped, read-only root filesystem (sockets, pid and scan temp files in a `/tmp` emptyDir, signatures on the volume). fsGroup 101 makes the signature volume writable.
- `tmpSizeLimit` - Size limit of the `/tmp` emptyDir, where clamd writes the files it scans. Defaults to "" (no limit).
- `networkPolicy.enabled` - Enable network policy. Defaults to true: ingress on 3310 only from `networkPolicy.allowedComponents`; egress to DNS and to public HTTPS (signature updates).
- `global.clusterDnsPodSelector` - Pod selector narrowing the DNS egress rule from any pod of kube-system to the DNS pods (ex: `{matchExpressions: [{key: k8s-app, operator: In, values: [kube-dns, coredns]}]}`), read from the parent chart's global values. Defaults to empty (any pod of kube-system). Set it only where it was checked on the cluster: a selector that matches no pod blocks name resolution.
- `networkPolicy.allowedComponents` - Components (`app.kubernetes.io/component`) of the pods of the same release allowed in on 3310. Defaults to [] (no one): the parent chart sets it.
- `networkPolicy.nodeCidr` - Extra CIDR allowed in on 3310. Defaults to empty.
- `networkPolicy.additionalIngress` / `networkPolicy.additionalEgress` - Extra rules. Default [].
- `networkPolicy.spec` - Other NetworkPolicy spec keys; `podSelector`, `policyTypes`, `ingress` and `egress` are rejected. Defaults to {}.

## Releases

### Version 1.0.4 - 16 December 2026
- global.clusterDnsPodSelector: optional pod selector for the DNS egress rule (default unchanged: any pod of kube-system) [Olimpiu Rob - [`58a8de24c`](https://github.com/eea/helm-charts/commit/58a8de24cd6342f8686486f2cca2f6b72b9825f7)]

### Version 1.0.3 - 11 December 2026
- Docs: runs as clamav (100:101) without the image's /init, read-only root filesystem, tmpSizeLimit, ingress from allowedComponents [Olimpiu Rob - [`7ab738199`](https://github.com/eea/helm-charts/commit/7ab738199b1139356e0981c8f202f763a74ebe17)]

### Version 1.0.2 - 10 December 2026
- Run as the clamav user (100:101) without the image's root /init, read-only root filesystem, no added capabilities, ingress only from the allowedComponents set by the parent (none by default), harden the test pod [Olimpiu Rob - [`9ee00a89c`](https://github.com/eea/helm-charts/commit/9ee00a89cfd4258eca7413b51b71d072d427d0d1)]

### Version 1.0.1 - 03 December 2026
- run clamd as clamav with minimal capabilities, ship freshclam.conf, tighten policy defaults, fix helm test [Olimpiu Rob - [`497ede53d`](https://github.com/eea/helm-charts/commit/497ede53de657f6a1f70caf2be9516af39786438)]

### Version 1.0.0 - 07 May 2026
- Moved to official clamav/clamav image [Olimpiu Rob - [`8315ad4b`](https://github.com/eea/helm-charts/commit/8315ad4b5a38a8a0c538830600a26701354e484a)]

### Version 0.1.9 - 05 May 2026
- Updated appVersion to 2.6.99 [Olimpiu Rob - [`cc4ecc06`](https://github.com/eea/helm-charts/commit/cc4ecc061f44c67850276f755d58ca7e3a4a572b)]

### Version 0.1.8
- Further egress restrictions.

### Version 0.1.7
- Renamed network policy metadata component label to network-policy.

### Version 0.1.6
- Added NetworkPolicy support.

### Version 0.1.5
- Added behavior section to hpa.
- Updated appVersion to 2.6.21.

### Version 0.1.4
- Tweaked hpa name
- Fixed README

### Version 0.1.3
- Updated appVersion to 2.6.20.

### Version 0.1.2
- Some refactoring and added component label.

### Version 0.1.1
- Added enabled flag.

### Version 0.1.0
- Initial release.
