#!/usr/bin/env python3
"""Check that the outside destinations of this chart (externalEgress) still match
what their hosts resolve to. Read-only apart from one short-lived pod: renders
the chart, resolves in the cluster, compares.

A NetworkPolicy matches addresses, not host names: each destination in
externalEgress.destinations lists its hosts and the cidrs they resolved to when
it was written. With externalEgress.restricted on, if an EEA service moves, its
connections hang until they time out. Run this before turning it on, before
every upgrade of a restricted deployment, and whenever something hangs. Off
(the default), the list is checked all the same, as it would apply.

The chart has no addresses: pass the deployment's egress values file, which
sets the cidrs of every destination and the hosts of those that differ per
deployment (site, webforms, converters).

    scripts/check-egress.py -r <release> -n <namespace> \\
        -f values-<env>-egress.yaml -f values-<env>.yaml -f values-<env>-secrets.yaml \\
        [--host other.example.org ...]

The values files are the ones you deploy with (the secrets file too: the chart
does not render without it; nothing of it is printed). The destinations and
their hosts come from the rendered chart, i.e. from those values.

Where the hosts are resolved (with the cluster's DNS, as the pods see it):
  default   a temporary pod in the namespace (--image, default busybox), not
            root (uid 65534), no service account token, read-only, all
            capabilities dropped; removed on exit (and it stops by itself
            after 10 minutes)
  --zope    a running Zope pod of the release (kubectl exec, with Zope's own
            Python, else sh + getent)
  --pod P   that running pod (same as --zope)
  --local   this machine (only from the EEA network; its DNS may differ)

Hosts outside the destinations, informational (no effect on the exit status):
EXTRA_HOSTS below, reached by other rules, are printed with their addresses
and that rule. Every --host is reported with the destination whose cidrs cover
it, or as outside with a values snippet to make it one.

Reported, per pod of externalEgress.pods and destination:
  MOVED    a host resolves to an address outside the destination's cidrs:
           connections to it are blocked (update cidrs)
  UNUSED   a cidr none of the hosts resolves to any more (remove it, after
           checking nothing else uses that address)
  NO DNS   a host does not resolve (retired? a typo in hosts?)
  NO CIDRS the destination has no addresses (the values file with them missing?)
  NO HOSTS the destination has no hosts
Exit status: 0 all match, 1 something to fix, 2 the check itself failed.

Warned about, in every mode (no effect on the exit status): a values file that
sets externalEgress.pods.<pod>.destinations. Such a list replaces the chart's
whole list for that pod, so destinations the chart adds later do not reach
this deployment. Deployments set hosts and cidrs instead. Only the file and
pod names are printed. Read as text (no YAML parser): block style with any
indentation and one-line flow style are found; a flow mapping spread over
several lines, or anchors, are not.

--annotate FILE: no check, nothing in the cluster. Writes each destination's
hosts, as this deployment renders them, as a comment on the destination's
line in FILE (the values file with the cidrs: under externalEgress.destinations,
"    <name>:  # host, host"), replacing the comment already there, so the
addresses can be read with their names. A destination no pod uses is not
rendered: its line is left as it is.

    scripts/check-egress.py -r <release> -n <namespace> -f ... --annotate values-<env>-egress.yaml

Needs helm, python3 and (without --local) kubectl access to the namespace
(create/delete pods and exec, or exec only with --zope/--pod). A run killed
outright (kill -9) leaves its pod, stopped after 10 minutes; remove such pods
with: kubectl -n <namespace> delete pod -l app.kubernetes.io/name=check-egress
"""
import argparse
import ipaddress
import json
import os
import re
import secrets
import signal
import socket
import subprocess
import sys

CHART = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEMPLATE = "templates/external-egress-netsecpol.yaml"

# Hosts to resolve besides the destinations' own: services the pods reach by
# another rule (e.g. a subchart's own HTTPS to anywhere), each with that
# rule, printed with its addresses. A host that becomes a destination leaves
# this list (Sentry did: eea-sentry). The chart is public: public names
# only here; pass internal ones with --host. The list is per chart (the
# rest of the script is the same in cdr-py3 and bdr-py3): CDR has no EU Login.
EXTRA_HOSTS = {
    "database.clamav.net": "the clamav subchart's HTTPS to anywhere (signature updates; Cloudflare)",
}

TEMP_POD_SECONDS = 600


def fail(msg):
    print(f"check-egress: {msg}", file=sys.stderr)
    sys.exit(2)


def run(cmd, stdin=None):
    p = subprocess.run(cmd, capture_output=True, text=True, input=stdin)
    if p.returncode != 0:
        fail(f"{' '.join(cmd[:4])} ... failed:\n{p.stderr.strip()}")
    return p.stdout


def render(args):
    cmd = ["helm", "template", args.release, CHART, "-n", args.namespace,
           "--show-only", TEMPLATE]
    for f in args.values:
        cmd += ["-f", f]
    return run(cmd)


COMMENT = re.compile(r"^\s+# ([\w.-]+): (.*) \(ports: ([^;]*); cidrs: (.*)\)$")


def rendered_destinations(out):
    """{policy: [(destination, [hosts], [cidrs], [ports])]} from the rendered
    "-outside" policies, i.e. the effective values of this deployment: the
    template renders every destination as a comment, in both modes."""
    policies, policy = {}, None
    for line in out.splitlines():
        m = re.match(r"^  name: (\S+)$", line)
        if m:
            policy = m.group(1)
            policies[policy] = []
            continue
        m = COMMENT.match(line)
        if m and policy:
            split = lambda v: [x.strip() for x in v.split(",") if x.strip() and x.strip() != "not set"]
            policies[policy].append((m.group(1), split(m.group(2)), split(m.group(4)), split(m.group(3))))
    return policies


PY_RESOLVE = """
import socket, sys
for h in sys.argv[1:]:
    print("@@ " + h)
    try:
        for a in sorted({i[4][0] for i in socket.getaddrinfo(h, None, socket.AF_INET)}):
            print(a)
    except OSError:
        pass
"""
SH_RESOLVE = 'for h in "$@"; do echo "@@ $h"; getent ahostsv4 "$h"; done'
# busybox has no getent: its nslookup, the A records after the answer's "Name:"
NSLOOKUP_RESOLVE = ('for h in "$@"; do echo "@@ $h"; nslookup -type=a "$h" 2>/dev/null'
                    " | awk 'f && /^Address/ {print $2} /^Name:/ {f=1}'; done")


def parse_resolved(out):
    found, host = {}, None
    for line in out.splitlines():
        if line.startswith("@@ "):
            host = line[3:].strip()
            found[host] = set()
        elif host and line.strip():
            a = line.split()[0]
            try:
                if ipaddress.ip_address(a).version == 4:
                    found[host].add(a)
            except ValueError:
                pass
    return found


def kubectl(args):
    return args.kubectl.split() + ["-n", args.namespace]


def resolve_in_pod(args, hosts):
    pod = args.pod
    if not pod and not args.exec_prefix:
        out = run(kubectl(args) + ["get", "pod", "-o", "name",
                  "-l", f"app.kubernetes.io/instance={args.release},app.kubernetes.io/component=zope"])
        pods = out.split()
        if not pods:
            fail(f"no Zope pod of release {args.release} in {args.namespace}; drop --zope, or --pod/--local")
        pod = pods[0]
    prefix = args.exec_prefix.split() if args.exec_prefix else kubectl(args) + ["exec", pod, "--"]
    # Zope's own Python first: some clusters block starting a shell in the
    # container (exec /usr/bin/sh: operation not permitted), not the process
    # the container already runs. The shell with getent is the fallback.
    attempts = [
        (f"{args.python}", [args.python, "-c", PY_RESOLVE] + sorted(hosts)),
        ("sh + getent", ["sh", "-c", SH_RESOLVE, "sh"] + sorted(hosts)),
    ]
    errors = []
    for how, cmd in attempts:
        p = subprocess.run(prefix + cmd, capture_output=True, text=True)
        if p.returncode == 0:
            out = p.stdout
            break
        errors.append(f"{how}: {p.stderr.strip() or f'exit {p.returncode}'}")
    else:
        fail("could not resolve in the pod:\n  " + "\n  ".join(errors)
             + "\n(--python PATH for another interpreter, or the default temporary pod)")
    print(f"# resolved in {pod if not args.exec_prefix else args.exec_prefix}, with {how}", file=sys.stderr)
    return parse_resolved(out)


def temp_pod_manifest(name, image):
    # Restricted pod security: non-root, no token, nothing writable, bounded
    return {
        "apiVersion": "v1",
        "kind": "Pod",
        "metadata": {"name": name, "labels": {"app.kubernetes.io/name": "check-egress"}},
        "spec": {
            "automountServiceAccountToken": False,
            "restartPolicy": "Never",
            "terminationGracePeriodSeconds": 0,
            "activeDeadlineSeconds": TEMP_POD_SECONDS,
            "securityContext": {"runAsNonRoot": True, "runAsUser": 65534, "runAsGroup": 65534,
                                "seccompProfile": {"type": "RuntimeDefault"}},
            "containers": [{
                "name": "resolve",
                "image": image,
                "command": ["sleep", str(TEMP_POD_SECONDS)],
                "securityContext": {"privileged": False, "allowPrivilegeEscalation": False,
                                    "readOnlyRootFilesystem": True, "capabilities": {"drop": ["ALL"]}},
                "resources": {"requests": {"cpu": "5m", "memory": "8Mi"}, "limits": {"memory": "32Mi"}},
            }],
        },
    }


def resolve_in_temp_pod(args, hosts):
    name = f"check-egress-{secrets.token_hex(3)}"
    try:
        # inside the try: an interrupt right after the API created the pod
        # still removes it
        run(kubectl(args) + ["create", "-f", "-"], stdin=json.dumps(temp_pod_manifest(name, args.image)))
        print(f"# temporary pod {name} ({args.image}) in {args.namespace}", file=sys.stderr)
        p = subprocess.run(kubectl(args) + ["wait", "--for=condition=Ready", f"pod/{name}", "--timeout=120s"],
                           capture_output=True, text=True)
        if p.returncode != 0:
            fail(f"the temporary pod {name} did not start: {p.stderr.strip()}\n"
                 "(kubectl describe pod for the reason: image pull, pod security; --image, --zope or --local)")
        out = run(kubectl(args) + ["exec", name, "--", "sh", "-c", NSLOOKUP_RESOLVE, "sh"] + sorted(hosts))
    finally:
        d = subprocess.run(kubectl(args) + ["delete", "pod", name, "--wait=false", "--ignore-not-found"],
                           capture_output=True, text=True)
        if d.returncode != 0:
            print(f"check-egress: WARNING: could not remove the temporary pod {name}: {d.stderr.strip()}\n"
                  f"  remove it: kubectl -n {args.namespace} delete pod {name}", file=sys.stderr)
    print(f"# resolved in the temporary pod {name} (removed)", file=sys.stderr)
    return parse_resolved(out)


def resolve_locally(hosts):
    found = {}
    for h in hosts:
        try:
            found[h] = {a[4][0] for a in socket.getaddrinfo(h, None, socket.AF_INET)}
        except OSError:
            found[h] = set()
    print("# resolved on this machine (--local)", file=sys.stderr)
    return found


DEST_LINE = re.compile(r"^    ([\w.-]+):[ \t]*(#.*)?$")


def annotate(path, policies):
    """Rewrite the comment of each destination's line in path (under
    externalEgress: / destinations:) with its rendered hosts, and list every
    destination with what was done."""
    hosts = {}
    for dests in policies.values():
        for name, hs, _, _ in dests:
            hosts[name] = hs
    try:
        lines = open(path).read().split("\n")
    except OSError as e:
        fail(f"--annotate: {e}")
    section, changed, seen, report = None, 0, [], []
    for i, line in enumerate(lines):
        if re.match(r"^\S", line):
            section = "egress" if re.match(r"^externalEgress:", line) else None
        elif section and re.match(r"^  \S", line):
            section = "dest" if re.match(r"^  destinations:", line) else "egress"
        elif section == "dest":
            m = DEST_LINE.match(line)
            if not m:
                continue
            name = m.group(1)
            seen.append(name)
            if name not in hosts:
                report.append(("unused", name, "no pod of this deployment lists it: comment left as it is"))
                continue
            new = f"    {name}:" + (f"  # {', '.join(hosts[name])}" if hosts[name] else "")
            what = ", ".join(hosts[name]) or "(no hosts: comment removed)"
            if new != line:
                lines[i] = new
                changed += 1
                report.append(("updated", name, what))
            else:
                report.append(("ok", name, what))
    if not seen:
        fail(f"--annotate: no externalEgress.destinations entries in {path}")
    for name in sorted(set(hosts) - set(seen)):
        report.append(("elsewhere", name, f"{', '.join(hosts[name]) or '-'} (not in this file: "
                       "defined in another values file, nothing to annotate)"))
    for status, name, what in report:
        print(f"  {status:9} {name:22} {what}")
    if changed:
        with open(path, "w") as f:
            f.write("\n".join(lines))
    print(f"\n{path}: {changed} comment(s) updated, {sum(1 for r in report if r[0] == 'ok')} already right")


HOSTNAME = re.compile(r"^(?=.{1,253}$)[A-Za-z0-9_]([A-Za-z0-9_-]*[A-Za-z0-9])?(\.[A-Za-z0-9_]([A-Za-z0-9_-]*[A-Za-z0-9])?)*\.?$")


KEY_LINE = re.compile(r"""^( *)(?:'([^']+)'|"([^"]+)"|([^\s:#'"{}\[\],-][^:#{}\[\],]*?))\s*:(?:\s+|$)(.*)$""")
FLOW_POD = re.compile(r"([\w.-]+)\s*:\s*\{[^{}]*?\bdestinations\s*:")
TARGET = ["externalEgress", "pods"]


def list_overrides(path):
    """The pods whose destinations list a values file sets: externalEgress >
    pods > <pod> > destinations, in block style with any indentation, or in
    flow style ({destinations: [...]}) on one line. A flow mapping spread over
    several lines, or anchors and merge keys, are not followed. Only pod names
    (letters, digits, ".", "_", "-") are returned, nothing else of the file."""
    try:
        with open(path, encoding="utf-8-sig") as f:
            lines = f.read().splitlines()
    except (OSError, UnicodeDecodeError):
        return []
    found, stack = [], []  # stack: (indent, key) of the enclosing keys
    for line in lines:
        m = KEY_LINE.match(line)
        if not m:
            continue  # blank, comment, list item, continuation
        indent = len(m.group(1))
        key = (m.group(2) or m.group(3) or m.group(4)).strip()
        rest = m.group(5)
        while stack and stack[-1][0] >= indent:
            stack.pop()
        stack.append((indent, key))
        path_keys = [k for _, k in stack]
        if path_keys[:2] == TARGET and len(path_keys) == 4 and key == "destinations":
            found.append(path_keys[2])
        elif path_keys[:2] == TARGET and len(path_keys) == 3 and re.match(r"\{[^{}]*?\bdestinations\s*:", rest):
            found.append(key)
        elif path_keys == TARGET[:len(path_keys)] and "{" in rest:
            found += FLOW_POD.findall(rest)  # pods: {zope: {destinations: ...}} (or one level up)
    return [p for p in found if re.fullmatch(r"[\w.-]+", p)]


def warn_list_overrides(paths):
    for path in paths:
        for pod in list_overrides(path):
            print(f"WARNING  {os.path.basename(path)} sets externalEgress.pods.{pod}.destinations: it replaces"
                  " the chart's whole list, so destinations the chart adds later will not reach this"
                  " deployment (set hosts and cidrs in its egress values file instead)", file=sys.stderr)


def interrupted(signum, frame):
    # SIGTERM / SIGHUP (a cancelled job, timeout, a closed terminal) end the
    # run as Ctrl-C does, so the temporary pod is removed
    raise KeyboardInterrupt


def main():
    for sig in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, interrupted)
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("-r", "--release", required=True)
    ap.add_argument("-n", "--namespace", required=True)
    ap.add_argument("-f", "--values", action="append", default=[], help="values file (repeat, in deploy order)")
    ap.add_argument("--host", action="append", default=[], metavar="HOST",
                    help="another host to resolve, a candidate destination (repeat)")
    where = ap.add_mutually_exclusive_group()
    where.add_argument("--zope", action="store_true", help="resolve in a running Zope pod of the release")
    where.add_argument("--pod", help="resolve in this running pod")
    where.add_argument("--local", action="store_true", help="resolve on this machine, not in the cluster")
    ap.add_argument("--image", default="busybox:1.38.0",
                    help="image of the temporary pod (needs sh, nslookup, awk; default %(default)s)")
    ap.add_argument("--python", default="/opt/zope/bin/python",
                    help="Python to resolve with, with --zope/--pod (default: Zope's, %(default)s)")
    ap.add_argument("--annotate", metavar="FILE",
                    help="no check: write each destination's hosts as a comment on its line in FILE")
    ap.add_argument("--kubectl", default="kubectl", help=argparse.SUPPRESS)  # tests: a stand-in
    ap.add_argument("--exec-prefix", help=argparse.SUPPRESS)  # tests: e.g. "docker exec <container>"
    args = ap.parse_args()
    # helm accepts -f a.yaml,b.yaml: the same files, one by one
    args.values = [v for given in args.values for v in given.split(",") if v]
    bad = [h for h in args.host if not HOSTNAME.match(h)]
    if bad:
        ap.error(f"--host: not a host name: {', '.join(bad)}")

    warn_list_overrides(args.values)
    out = render(args)
    restricted = "externalEgress.restricted is off" not in out
    print(f"# externalEgress.restricted: {'on' if restricted else 'off (checking the list as it would apply)'}",
          file=sys.stderr)
    policies = rendered_destinations(out)
    if not any(policies.values()):
        fail("no externalEgress destinations rendered (externalEgress.pods empty, or every ownPolicy off?)")
    if args.annotate and args.host:
        ap.error("--host does nothing with --annotate (no check is run): drop one of them")
    if args.annotate:
        # The hosts are the rendered ones: every values file of the deployment
        # must be there, or the comments describe another render than the one
        # deployed (values-<env>.yaml decides, e.g., which pods' policies exist)
        m = re.match(r"^values-(.+)-egress\.ya?ml$", os.path.basename(args.annotate))
        given = {os.path.basename(f) for f in args.values}
        if os.path.basename(args.annotate) not in given:
            fail(f"--annotate: pass {args.annotate} with -f too (and the deployment's other values files)")
        if m and not given & {f"values-{m.group(1)}.yaml", f"values-{m.group(1)}.yml"}:
            fail(f"--annotate: -f values-{m.group(1)}.yaml is missing: the comments would not describe"
                 " this deployment's render (pass the same -f files as for helm upgrade)")
        annotate(args.annotate, policies)
        return
    hosts = {h for dests in policies.values() for _, hs, _, _ in dests for h in hs}
    extra = sorted((set(EXTRA_HOSTS) | set(args.host)) - hosts)
    everything = hosts | set(extra)
    if args.local:
        found = resolve_locally(everything)
    elif args.zope or args.pod or args.exec_prefix:
        found = resolve_in_pod(args, everything)
    else:
        found = resolve_in_temp_pod(args, everything)

    if not any(found.values()):
        fail(f"none of the {len(everything)} hosts resolved: is DNS working from "
             f"{'this machine' if args.local else 'the pod'}? (a node without DNS, a policy blocking it;"
             " try again, or --zope/--local)")

    problems = 0
    for policy in sorted(policies):
        print(f"{policy}")
        for name, hs, cidrs, ports in policies[policy]:
            nets = [ipaddress.ip_network(c) for c in cidrs]
            used = set()
            lines = []
            if not hs:
                lines.append(f"    NO HOSTS  externalEgress.destinations.{name}.hosts is empty: nothing to check"
                             " (the deployment's values set it?)")
                problems += 1
            elif not nets:
                addrs = sorted({a for h in hs for a in found.get(h, set())}, key=ipaddress.ip_address)
                lines.append(f"    NO CIDRS  externalEgress.destinations.{name}.cidrs is not set; the hosts resolve to "
                             f"{', '.join(addrs) or 'nothing'} (set it in the deployment's values)")
                problems += 1
            for h in hs if nets else []:
                addrs = found.get(h, set())
                if not addrs:
                    lines.append(f"    NO DNS  {h}")
                    problems += 1
                    continue
                for a in sorted(addrs, key=ipaddress.ip_address):
                    hit = [n for n in nets if ipaddress.ip_address(a) in n]
                    used.update(hit)
                    if not hit:
                        lines.append(f"    MOVED   {h} -> {a}, not in {', '.join(cidrs)}")
                        problems += 1
            for n in nets:
                if n not in used:
                    lines.append(f"    UNUSED  {n}: none of the hosts resolves to it")
                    problems += 1
            status = "ok" if not lines else "CHECK"
            print(f"  {status:5} {name:18} {', '.join(cidrs) or '-'} :{','.join(ports)}  ({len(hs)} hosts)")
            for line in lines:
                print(line)

    if extra:
        # every destination's cidrs, for the hosts outside the list
        covering = {}
        for dests in policies.values():
            for name, _, cidrs, ports in dests:
                for c in cidrs:
                    covering.setdefault((name, tuple(ports)), set()).add(ipaddress.ip_network(c))
        print("\nother hosts (informational)")
        snippet = []
        for h in extra:
            addrs = sorted(found.get(h, set()), key=ipaddress.ip_address)
            if not addrs:
                print(f"  NO DNS   {h}")
                continue
            if h in EXTRA_HOSTS and h not in args.host:
                print(f"  {h} -> {', '.join(addrs)}: allowed by {EXTRA_HOSTS[h]}")
                continue
            for a in addrs:
                ip = ipaddress.ip_address(a)
                hit = sorted(f"{n} :{','.join(p)}" for (n, p), nets in covering.items() if any(ip in x for x in nets))
                if hit:
                    print(f"  covered  {h} -> {a}: {'; '.join(hit)}")
                else:
                    print(f"  outside  {h} -> {a}: no destination")
            if not any(any(ipaddress.ip_address(a) in x for nets in covering.values() for x in nets) for a in addrs):
                key = re.sub(r"[^a-z0-9]+", "-", h.lower()).strip("-")[:40]
                snippet.append(f"    {key}:\n      hosts: [{h}]\n"
                               f"      cidrs: [{', '.join(a + '/32' for a in addrs)}]\n      ports: [443]")
        if snippet:
            print("\n  As destinations (externalEgress.destinations; check the ports, and that the"
                  "\n  address is stable, not a cloud/CDN one, before adding):")
            print("\n".join(snippet))

    print(f"\n{'all destinations match' if not problems else f'{problems} problem(s): update externalEgress.destinations (cidrs or hosts)'}")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("check-egress: interrupted", file=sys.stderr)
        sys.exit(130)
