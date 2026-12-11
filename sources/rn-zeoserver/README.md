# Reportnet Zeoserver

Zeoserver is the Zope server for Reportek

[See more](https://github.com/eea/eea.docker.reportek.zeoserver)

## Configuration

- `image.repository`, `image.tag` - ZEO image; the tag defaults to the chart appVersion.
- `accessMode` - Access mode for PVC. Defaults to ReadWriteOnce.
- `timezone` - Time zone.
- `storage` - Size of the persistent volume claim.
- `storageName` - Name of the persistent volume claim.
- `podSecurityContext` - Pod security context. Defaults to runAsNonRoot, fsGroup 1000 (OnRootMismatch) and the RuntimeDefault seccomp profile.
- `securityContext` - Container security context. Defaults to non-root 1000:1000, no privilege escalation, all capabilities dropped, read-only root filesystem (`/opt/zeo/etc`, `/opt/zeo/var` and `/tmp` are emptyDirs). The image's entrypoint creates `/data/filestorage` and `/data/blobstorage` itself.
- `zeoUid` / `zeoGid` - UID/GID the entrypoint remaps the zeo user to; only used if the container starts as root. Default 1000, matching the image and `securityContext`.
- `zeoPackKeepOld` - Keep old pack files. Defaults to true.
- `terminationGracePeriodSeconds` - Time ZEO gets to close the storage and write `Data.fs.index` on shutdown. Defaults to 120; if ZEO is killed first, the next start rebuilds the index from `Data.fs`.
- `networkPolicy.enabled` - Enable network policy. Defaults to true: ingress on 8100 only from `networkPolicy.allowedComponents`, no egress.
- `networkPolicy.allowedComponents` - Components (`app.kubernetes.io/component`) of the pods of the same release allowed in on 8100. Defaults to [] (no one): the parent chart sets it.
- `networkPolicy.additionalIngress` - Extra ingress rules. Defaults to [].
- `networkPolicy.additionalEgress` - Egress rules. Defaults to [] (deny all).
- `networkPolicy.spec` - Other NetworkPolicy spec keys; `podSelector`, `policyTypes`, `ingress` and `egress` are rejected. Defaults to {}.

## Releases

### Version 0.3.3 - 11 December 2026
- Docs: runAsNonRoot, read-only root filesystem, ingress from allowedComponents [Olimpiu Rob - [`9d3150f46`](https://github.com/eea/helm-charts/commit/9d3150f463d1d033ea783d82406484d9ea11ed56)]

### Version 0.3.2 - 10 December 2026
- Read-only root filesystem with emptyDirs for /opt/zeo/etc, /opt/zeo/var and /tmp, runAsNonRoot on the pod, ingress only from the allowedComponents set by the parent (none by default), harden the test pod [Olimpiu Rob - [`27dd11cf1`](https://github.com/eea/helm-charts/commit/27dd11cf1246e196e9e4a4d2b9fec4f1a8e258e0)]

### Version 0.3.1 - 03 December 2026
- Run non-root without init container, configurable grace period and policy rules, fix helm test [Olimpiu Rob - [`5977e6e78`](https://github.com/eea/helm-charts/commit/5977e6e785bbfbf54f879826ca4ed2efdf34404f)]

### Version 0.3.0 - 02 November 2026
- Updated appVersion to 6.3-1 [Olimpiu Rob - [`640ee2a27`](https://github.com/eea/helm-charts/commit/640ee2a270ec065682c1de5711d01094c34e0059)]

### Version 0.2.0 - 07 May 2026
- Added accessMode env, defaults to ReadWriteOnce [Olimpiu Rob - [`b28c19f4`](https://github.com/eea/helm-charts/commit/b28c19f4db879969c3cf9b4f1cf306956a10566b)]

### Version 0.1.9
- Added deny all egress by default.

### Version 0.1.8
- Renamed network policy metadata component label to network-policy.

### Version 0.1.7
- Added NetworkPolicy support

### Version 0.1.6
- Added zeoUid, zeoGid and zeoPackKeepOld values.

### Version 0.1.5
- Added initContainer to create storage directories.

### Version 0.1.4
- fsGroup is a pod level security context. Moved it to podSecurityContext.

### Version 0.1.3
- Added default fsgroup to security context.

### Version 0.1.2
- Moved startup, liveness, readiness probes into values

### Version 0.1.1
- Some refactoring done and added component labels.

### Version 0.1.0
- Initial release.
