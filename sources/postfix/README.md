# Mail forwarder

This service listens on port 25 for emails. It then sends them to a upstream
MTA using authentication.

If the `dryrun` flag is set to true, the mails will not get sent, but sent to stdout
for logging. Defaults to false. Access to the web interface that displays the collected emails
is by default disabled. See **Values** for details

When `dryrun` is false, configure `mtpRelay`, `mtpPort`, `mtpUser`, and either
`mtpPassExistingSecret` (preferred) or `mtpPass` in order to send emails through
an authenticated relay. Leaving both `mtpPass` and `mtpPassExistingSecret` empty
disables relay authentication and falls back to direct delivery on TCP 25, so
emails will most likely not be delivered. Prefer `mtpPassExistingSecret` (and
`mailtrap.existingSecret`) over inline passwords: Helm stores every release
revision's values in a Secret in the namespace, so inline passwords remain
readable to anyone with Secret read access in that namespace.

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| debug.enable | bool | false | Set true to install the mailtrap image instead of the postfix one |
| enabled | bool | true | Set false to render nothing at all, so the whole mail path can be retired from values instead of by editing the chart |
| mtpPass | string | `""` | Inline SMTP relay password stored in a chart-managed Secret; prefer `mtpPassExistingSecret` |
| mtpPassExistingSecret | string | `""` | Pre-created Secret holding the SMTP relay password (preferred over inline `mtpPass`) |
| mtpPassSecretKey | string | `MTP_PASS` | Key inside `mtpPassExistingSecret` |
| mailtrap.httpenabled | bool | false | Set true to enable the http service in order to view the web interface |
| mailtrap.mtUser | string | mailtrap | Mailtrap username for the web interface |
| mailtrap.mtPasswd | string | mailtrap | Inline Mailtrap webui password stored in a chart-managed Secret; prefer `mailtrap.existingSecret` |
| mailtrap.existingSecret | string | `""` | Pre-created Secret holding the Mailtrap webui password |
| mailtrap.existingSecretKey | string | `MT_PASSWD` | Key inside `mailtrap.existingSecret` |
| mailtrap.mtMailboxLimit | string | 51200000 | Mailtrap maximum number of mails |
| mailtrap.mtMessageLimit | string | 10240000 | Mailtrap maximum number of bytes |
| mailtrap.serviceType | string | ClusterIP | `ClusterIP` (recommended, use Ingress or `kubectl port-forward`) or `NodePort` (note: changed from `NodePort` default; dev releases relying on the implicit NodePort must set `NodePort` explicitly or enable Ingress) |
| mailtrap.securityContext | object | `{allowPrivilegeEscalation: false}` | Container `securityContext` applied when `dryrun: true` (kept separate from top-level `securityContext` so Postfix capability drops do not break the Mailtrap image) |
| mailtrap.ingress.enabled | bool | false | Set true to enable ingress |
| mailtrap.ingress.hostname | string | mailtrap.01dev.eea.europa.eu | Unique url for your application, must resolve to the cluster frontend |
| mailtrap.ingress.certificate | string | mailtrap.01dev.eea.europa.eu-tls | Unique name for certificate |
| mailtrap.ingress.annotations | string | cert-manager.io/cluster-issuer: 01dev-eea-letsencrypt | Mandatory configuration for letsencrypt to work |
| securityContext | object | `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]`, `add: [7 Postfix caps]` | Container `securityContext` applied when `dryrun: false`. Under Helm map coalescing, `securityContext: {}` does not clear these defaults; to revert, explicitly set `allowPrivilegeEscalation: true` and `capabilities: {drop: [], add: []}` |
| networkPolicy.enabled | bool | true | Render ingress/egress `NetworkPolicy` resources (can be toggled off from values or Rancher form) |
| networkPolicy.relayEgressCidr | string | `"0.0.0.0/0"` | Destination IPv4 CIDR allowed on `mtpPort` (or TCP 25 when `mtpPort` is empty). `169.254.169.254/32` is excluded when set to `0.0.0.0/0`; pin to a gateway CIDR to restrict outbound SMTP further |
| networkPolicy.additionalEgress | list | `[]` | Extra raw `NetworkPolicy` egress rules appended to the production relay policy |




## Releases

### Version 3.5.0 - 14 December 2026
- chore(postfix): non-breaking 3.x hardening (Secrets, fail-closed NetworkPolicies, ClusterIP, RuntimeDefault) [Alin Voinea - [`69b27b09d`](https://github.com/eea/helm-charts/commit/69b27b09d7c1ab591a4815216554422b1bd39536)]

### Version 3.3.2 - 11 decembrie 2026
- add an 'enabled' gate: with enabled=false the chart renders nothing, so the mail path can be retired from values instead of by editing the chart. Default true, existing consumers unaffected [Tiberiu Ichim - [`a2c0d1b92`](https://github.com/eea/helm-charts/commit/a2c0d1b920b6c0ac48987f44fcbd6eaee2a46106)]

### Version 3.3.1 - 11 decembrie 2026
- postfix: stop mounting the namespace service-account token into the pod [Tiberiu Ichim - [`58c16dd29`](https://github.com/eea/helm-charts/commit/58c16dd29566cc8a73f0eaaa17e6c9cdbbd78d36)]

### Version 3.2.2 - 26 January 2026
- Separate mailtrap http service from postfix service [EEA Jenkins - [`5e00ced7`](https://github.com/eea/helm-charts/commit/5e00ced7e71105690d5299c84b1fb773520da4d6)]

### Version 3.2.1 - 26 January 2026
- Rewrite dryrun netsecpol [EEA Jenkins - [`d375ed41`](https://github.com/eea/helm-charts/commit/d375ed418ea5c46eeccba8c54c5159553f3a5a2d)]

### Version 3.2.0 - 18 December 2025
- Automated release of [eeacms/postfix:3.5-1.2](https://github.com/eea/eea.docker.postfix/releases) [EEA Jenkins - [`f60a307c`](https://github.com/eea/helm-charts/commit/f60a307c367598450be342fa8680e5af73c82c5e)]

### Version 3.1.2 - 24 November 2025
- Release eaudeweb/mailtrap:2.6 with Critical FIX [valentinab25 - [`c805a6e4`](https://github.com/eea/helm-charts/commit/c805a6e4a27a507316fb6f3ed0ad4774161ea78a)]

### Version 3.1.1 - 25 August 2025
- Add postfix variables from values file [valentinab25 - [`dc293926`](https://github.com/eea/helm-charts/commit/dc2939260f1525d3dd3e69124770a7f007789fc8)]

### Version 3.1.0 - 25 August 2025
- Automated release of [eeacms/postfix:3.5-1.1](https://github.com/eea/eea.docker.postfix/releases) [EEA Jenkins - [`3040d65e`](https://github.com/eea/helm-charts/commit/3040d65e44a174648b2536a3592c5e45949d8758)]

### Version 3.0.9 - 20 August 2025
- Use mailtrap:2.5 with all network relay fix [valentinab25 - [`e9512db9`](https://github.com/eea/helm-charts/commit/e9512db9bd07147ce221a73b53b291d0dcb9d8d7)]

### Version 3.0.8 - 20 August 2025
- Switched to single quote for password in deployment.

### Version 3.0.7 - 20 August 2025
- Updated postfix deployment to quote mtPasswd

### Version 3.0.6 - 09 December 2024
- Fixed mailtrap expected envinronment variable

### Version 3.0.5 - 09 December 2024
- Renamed mailtrap specific environment variables

### Version 3.0.4 - 09 December 2024
- Added environment variables for mailtrap web interface.

### Version 3.0.3 - 25 November 2024
- Reverted the addition of `component: postfix` to labels. If you have already upgraded to
version 3.0, then delete the Deployment resource before upgrading to 3.0.3.
- Changed the names of the macros to coexist better when a subchart.

### Version 3.0.2 - 12 November 2024
- Updated the network security policy for mailtrap web interface.

### Version 3.0.1 - 11 November 2024
- Added network security policy for mailtrap web interface.

### Version 3.0.0 - 5 November 2024
- Add questions, mailtrap for development apps with ingress support

### Version 2.0.1 - 2 September 2024
- Simpler network security policy.

### Version 2.0.0
- Postfix image updated to version 3.5-1.0.
- Network policies: Only allow postfix to be used from same namespace.
    Only allow outgoing to defined mtpPort and DNS resolution.

### Version 1.1.0
- Can now set a dryrun flag.

### Version 1.0.0
- Production release. Set maxSurge and maxUnavailable to 1.
