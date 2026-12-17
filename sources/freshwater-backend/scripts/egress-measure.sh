#!/usr/bin/env bash
# Measure what the freshwater stack (backend and frontend) can actually reach
# OUTSIDE the cluster, and print the addresses that belong in values.yaml ->
# egress.external. Same idea as cca-backend/scripts/egress-measure.sh, with the
# freshwater destinations and a per-port TCP check instead of an HTTPS request, since
# Graylog (12201), Elasticsearch (9200) and the mail relay (8587) are not on 443.
#
# In-cluster peers are out of scope here on purpose: those are addressed with
# a podSelector/namespaceSelector in the policy (see egress.services in
# values.yaml), not by probing a host:port, so there is nothing for this
# script to measure for them.
#
# Read-only apart from one scratch pod, which is removed on exit. Run it once
# per cluster before enabling a component under egress.components, and again
# whenever a policy starts producing connection hangs.
#
#   KUBE_CONTEXT=01dev scripts/egress-measure.sh
#   KUBE_CONTEXT=01prod EXTRA_TARGETS="matomo.example.eu:443 onyx.example.eu:443" scripts/egress-measure.sh
set -uo pipefail

NS="${KUBE_NAMESPACE:-freshwater}"
IMAGE="${EGRESS_PROBE_IMAGE:-busybox:1.36}"
POD="egress-measure-$$"

K() { kubectl ${KUBE_CONTEXT:+--context "$KUBE_CONTEXT"} -n "$NS" "$@"; }

# HOST:PORT pairs this stack is known to want. Add to this list, don't delete
# from it - a removed line means the next run silently stops testing that path.
EXTERNAL="
logcentral.eea.europa.eu:12201
sentry.eea.europa.eu:443
login.microsoftonline.com:443
graph.microsoft.com:443
ironports.eea.europa.eu:8587
discodata.eea.europa.eu:443
es_internal.ai-lab-aws.eea.europa.eu:9200
nlp_internal.ai-lab-aws.eea.europa.eu:9200
matomo.eea.europa.eu:443
${EXTRA_TARGETS:-}
"

PROBE='
for t in "$@"; do
  h=${t%:*}; p=${t##*:}
  ips=$(nslookup "$h" 2>/dev/null | awk "/^Name:/{f=1} f&&/^Address/{print \$2}" | sort -u | tr "\n" "," | sed "s/,\$//")
  if [ -z "$ips" ]; then v="NO-DNS"
  elif nc -z -w 5 "$h" "$p" >/dev/null 2>&1; then v="OPEN"
  else v="BLOCKED"; fi
  printf "%-46s %-6s %-8s %s\n" "$h" "$p" "$v" "${ips:--}"
done'

cleanup() { K delete pod "$POD" --wait=false >/dev/null 2>&1; }
trap cleanup EXIT

K run "$POD" --image="$IMAGE" --restart=Never --command -- sleep 600 >/dev/null 2>&1
K wait --for=condition=Ready "pod/$POD" --timeout=90s >/dev/null || {
  echo "scratch pod never became ready - aborting" >&2; exit 1; }

echo "== external destinations, from inside namespace $NS${KUBE_CONTEXT:+ on $KUBE_CONTEXT} =="
printf "%-46s %-6s %-8s %s\n" HOST PORT TCP RESOLVED
# shellcheck disable=SC2086
K exec "$POD" -- sh -c "$PROBE" sh $EXTERNAL

echo
echo "== what to do with the output =="
cat <<'TXT'
  OPEN + a stable EEA address (10.x)   -> put the /32 in egress.external and
                                          reference it from the component.
  OPEN + an address that belongs to    -> an ipBlock will NOT match: egress is
  this cluster (its ingress or another    evaluated after DNAT, so the packet is
  namespace's load balancer)              really going to a pod. Select the pod
                                          instead with a podSelector/
                                          namespaceSelector in egress.services.
  OPEN + a cloud/CDN address           -> do NOT pin a single address; it will
                                          rot. Use the published ranges or an
                                          egress proxy.
  BLOCKED                              -> already unreachable from here. Fix the
                                          integration or drop it; do not
                                          allow-list it reflexively.
  NO-DNS                               -> the name does not resolve in this
                                          cluster.

  Only TCP is tested. Graylog GELF may use UDP 12201, which this cannot see.

  In-cluster peers (postgres, memcached, postfix, plone, varnish, ...) are not
  listed here - those are reached by podSelector/namespaceSelector, defined
  once in values.yaml's egress.services, not by host:port probing.
TXT
