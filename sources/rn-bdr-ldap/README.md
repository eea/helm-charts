# Reportnet BDR LDAP Helm Chart

LDAP Service Chart for BDR

## Configuration

- `rootDN` / `rootPW` - Root DN and password of the `o=EIONET,l=Europe` database. Prefer a hashed `rootPW` (`{SSHA}...`, see `slappasswd`).
- `bdrrootDN` - DN with write access to `ou=Business Reporters` (ACLs).
- `syncURL` / `syncDN` / `syncPW` / `syncInterval` / `syncreplRid` - syncrepl from the Eionet LDAP.
- `ldifSeedURL` - Optional LDIF imported on the first start of an empty volume.
- `storage` - Size of the ReadWriteMany PVC (kept on uninstall). The `bdr` and `eionet` database directories must exist on it.
- `podSecurityContext` / `securityContext` - The image's entrypoint starts as root (it writes `slapd.conf`, moves the image's `slapd.d` aside, installs the CA certs, copies `DB_CONFIG`), then slapd binds 389/636 and runs as `ldap` (55). The default keeps only NET_BIND_SERVICE, SETUID, SETGID, CHOWN, DAC_OVERRIDE and FOWNER, with RuntimeDefault seccomp and no privilege escalation. **Removing any of them fails silently**: slapd then starts on the image's built-in configuration instead of this chart's.

The database section of the configuration (with `rootpw` and the syncrepl credentials) is rendered into the `<release>-db` Secret; the rest is in the `<release>-conf` ConfigMap. Both reach slapd as env vars read at start, and checksum annotations roll the pod when they change.

Network Policy:
- `networkPolicy.enabled` - Enable network policy. Defaults to false. Ingress on 389/636 only from `networkPolicy.allowedComponents`; egress to DNS (any pod of kube-system, or `global.clusterDnsPodSelector`) and, with `networkPolicy.ldapsEgress` (default), LDAPS (636) everywhere, for the sync from `syncURL`.
- `global.clusterDnsPodSelector` - Pod selector narrowing the DNS egress rule from any pod of kube-system to the DNS pods (ex: `{matchExpressions: [{key: k8s-app, operator: In, values: [kube-dns, coredns]}]}`), read from the parent chart's global values. Defaults to empty (any pod of kube-system). Set it only where it was checked on the cluster: a selector that matches no pod blocks name resolution.
- `networkPolicy.ldapsEgress` - LDAPS (636) to anywhere, for the sync from `syncURL`. Defaults to true; set it to false when the parent chart allows the upstream server's exact address itself.
- `networkPolicy.allowedComponents` - Components (`app.kubernetes.io/component`) of the pods of the same release allowed in on 389/636. Defaults to [] (no one): the parent chart sets it.
- `networkPolicy.additionalIngress` - Additional ingress rules to be added to the default ones. Defaults to [].
- `networkPolicy.additionalEgress` - Additional egress rules to be added to the default ones. Defaults to [].
- `networkPolicy.spec` - Other NetworkPolicy spec keys; `podSelector`, `policyTypes`, `ingress` and `egress` are rejected (use the `additional*` lists). Defaults to {}.

## Releases

### Version 0.1.8 - 16 December 2026
- global.clusterDnsPodSelector: optional pod selector for the DNS egress rule (default unchanged: any pod of kube-system) [Olimpiu Rob - [`2af5923ba`](https://github.com/eea/helm-charts/commit/2af5923ba3bb7c372e56bda4a2927f49afdf4de5)]

### Version 0.1.7 - 14 December 2026
- networkPolicy.ldapsEgress, to drop the LDAPS-to-anywhere rule [Olimpiu Rob - [`b4f2f3dc2`](https://github.com/eea/helm-charts/commit/b4f2f3dc2120e59098b73dbb75a17620379088a8)]

### Version 0.1.6 - 11 December 2026
- Docs: ingress from allowedComponents, egress only DNS and LDAPS [Olimpiu Rob - [`c2078f09b`](https://github.com/eea/helm-charts/commit/c2078f09b036d9bb815f1c4ff6e37c5c88731070)]

### Version 0.1.5 - 10 December 2026
- Ingress only from the allowedComponents set by the parent (none by default), egress only LDAPS, DNS to any kube-system pod, harden the test pod [Olimpiu Rob - [`1a1227a8e`](https://github.com/eea/helm-charts/commit/1a1227a8ea8dfe35833ceb52547f9c248227aa9d)]

### Version 0.1.4 - 03 December 2026
- Database config in a Secret, minimal capabilities, roll pod on config change, fix helm test, policy guard [Olimpiu Rob - [`6facfa82f`](https://github.com/eea/helm-charts/commit/6facfa82f132215707722ed663df66499a9b6400)]

### Version 0.1.3 - 02 December 2026
- Removed duplicated securityContext, fixed networkpolicy [Olimpiu Rob - [`542a0a9f8`](https://github.com/eea/helm-charts/commit/542a0a9f8f9373ea1d7bb6ee5d90451653ddd755)]

- ### Version 0.1.2
  - Added network policy support.

- ### Version 0.1.1
  - Expose the pvc storage size in the values.yaml(default *storage: 1Gi*)

- ### Version 0.1.0
  - Initial release.
