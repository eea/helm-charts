#!/usr/bin/env bash
# Measure what this stack can actually reach from inside the cluster, and print
# the CIDRs that belong in values.yaml -> egress.external.
#
# Read-only apart from one scratch pod, which is removed on exit. Run it before
# touching egress.* in values, and re-run it whenever a policy starts producing
# connection hangs - the EEA addresses are stable, the cloud ones are not.
#
#   KUBECONFIG=... KUBE_NAMESPACE=cca scripts/egress-measure.sh
set -uo pipefail

NS="${KUBE_NAMESPACE:-cca}"
IMAGE="${EGRESS_PROBE_IMAGE:-curlimages/curl:8.8.0}"
POD="egress-measure-$$"

# Destinations this stack is known to want. Add to this list, don't delete from
# it - a removed line means the next run silently stops testing that path.
HOSTS="
discodata.eea.europa.eu
discomap.eea.europa.eu
taskman.eionet.europa.eu
sentry.eea.europa.eu
aihub.eea.europa.eu
llmgw.eea.europa.eu
climate-adapt.eea.europa.eu
logcentral.eea.europa.eu
webgate.ec.europa.eu
language-tools.ec.europa.eu
drmkc.jrc.ec.europa.eu
geoportal.ecdc.europa.eu
services.arcgis.com
raw.githubusercontent.com
mission-adaptation-portal.ec.europa.eu
login.microsoftonline.com
graph.microsoft.com
www.google.com
"

cleanup() { kubectl -n "$NS" delete pod "$POD" --wait=false >/dev/null 2>&1; }
trap cleanup EXIT

kubectl -n "$NS" run "$POD" --image="$IMAGE" --restart=Never \
  --command -- sleep 600 >/dev/null 2>&1
kubectl -n "$NS" wait --for=condition=Ready "pod/$POD" --timeout=90s >/dev/null || {
  echo "scratch pod never became ready - aborting" >&2; exit 1; }

echo "== reachability and resolved addresses, from inside the namespace =="
printf "%-46s %-8s %-22s %s\n" HOST HTTP CURL_RC RESOLVED
for h in $HOSTS; do
  [ -z "$h" ] && continue
  line=$(kubectl -n "$NS" exec "$POD" -- sh -c \
    "code=\$(curl -s -o /dev/null -m 8 -w '%{http_code}' \"https://$h/\" 2>/dev/null); rc=\$?; \
     ips=\$(nslookup $h 2>/dev/null | awk '/^Address:/{print \$2}' | grep -v '^10\.43\.' | tr '\n' ','); \
     echo \"\$code \$rc \$ips\"" 2>/dev/null)
  read -r code rc ips <<<"$line"
  verdict="BLOCKED"
  case "$code" in 000) ;; *) verdict="REACHABLE" ;; esac
  printf "%-46s %-8s %-22s %s %s\n" "$h" "$code" "$rc" "$ips" "$verdict"
done

echo
echo "== internal ports =="
kubectl -n "$NS" exec "$POD" -- sh -c '
for t in postgres:5432 redis:6379 memcached:11211 converter:8000 backend-plone:8080 postfix:25; do
  curl -s -o /dev/null -m 4 "telnet://$t" >/dev/null 2>&1; printf "  %-24s rc=%s\n" "$t" "$?"
done' 2>/dev/null

echo
echo "== what to do with the output =="
cat <<'TXT'
  REACHABLE + a stable EEA address (10.50.x) -> put the /32 in egress.external.
  REACHABLE + a cloud/CDN address            -> do NOT pin the CIDR; it will
                                                rot. That destination belongs
                                                behind an egress proxy.
  BLOCKED                                    -> the integration is already dead.
                                                Fix it or delete the code; do not
                                                allow-list it reflexively.
TXT
