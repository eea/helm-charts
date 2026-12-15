## Releases

### Version 0.3.2 - 15 December 2026
- Allow the ingress controller in the ES http 9200 ingress rules: outside/cross-namespace traffic reaches ES only through the ingress gateway (namespace `netpol.ingressNamespace`, default `ingress-nginx`), ai-lab client pods reach ES directly; the 0.3.1 allow-list named only ai-lab pods and would have dropped the gateway itself. Refs [#311282](https://taskman.eionet.europa.eu/issues/311282)

### Version 0.3.1 - 14 December 2026
- Add scoped NetworkPolicies for es-master, es-data, kibana and cluster-health: default-deny egress with explicit destinations (DNS scoped to kube-system; transport 9300 only between es-master and es-data; kibana/cluster-health only es-data 9200) and ingress scoping on ES http 9200 to the known in-cluster clients (nlp-searchlib, scrubber-app, logstash, airflow-worker, kibana, cluster-health), plus 9300 from es nodes only. Closes the last unchecked strict control ([8]) for the four elasticsearch workloads; policies apply without pod restarts. Kibana/cluster-health ingress is intentionally not scoped (external traffic arrives via the ingress controller). Refs [#311282](https://taskman.eionet.europa.eu/issues/311282)

### Version 0.3.0 - 09 December 2026
- Remove unused Cerebro component and dead elasticsearch-secrets. Refs [#311198](https://taskman.eionet.europa.eu/issues/311198) [Silviu - [`3e7a466ab`](https://github.com/eea/helm-charts/commit/3e7a466ab74ebface7b1b93db482c8ad9904e0a5)]

### Version 0.2.0 - 04 December 2026
- Upgrade to 8.19.26, fix bugs and add security [valentinab25 - [`bd9898316`](https://github.com/eea/helm-charts/commit/bd9898316c36ebaf17b9bf219a32c5c6b8d448c3)]

