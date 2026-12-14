#!/usr/bin/env python3
"""Check that the outside destinations of this chart (externalEgress) still match
what their hosts resolve to. Read-only: renders the chart, resolves, compares.

A NetworkPolicy matches addresses, not host names: each destination in
externalEgress.destinations lists its hosts and the cidrs they resolved to when
it was written. With externalEgress.restricted on, if an EEA service moves, its
connections hang until they time out. Run this before turning it on, before
every upgrade of a restricted deployment, and whenever something hangs. Off
(the default), the list is checked all the same, as it would apply.

The chart has no addresses: pass the values file that sets the cidrs (and any
internal hosts) of the deployment's destinations.

    scripts/check-egress.py -r <release> -n <namespace> \\
        -f values-egress.yaml -f values-<env>.yaml -f values-<env>-secrets.yaml

The values files are the ones you deploy with (the secrets file too: the chart
does not render without it; nothing of it is printed). The hosts are resolved
inside a running Zope pod of the release (kubectl exec, with Zope's own
Python, else sh + getent), with the cluster's DNS; --pod picks another pod, --local resolves on this machine
instead (only from the EEA network, and its DNS may differ from the cluster's).

Reported, per pod of externalEgress.pods and destination:
  MOVED    a host resolves to an address outside the destination's cidrs:
           connections to it are blocked (update cidrs)
  UNUSED   a cidr none of the hosts resolves to any more (remove it, after
           checking nothing else uses that address)
  NO DNS   a host does not resolve (retired? a typo in hosts?)
  NO CIDRS the destination has no addresses (the values file with them missing?)
  NO HOSTS the destination has no hosts
Exit status: 0 all match, 1 something to fix, 2 the check itself failed.

Needs helm, python3 and (without --local) kubectl access to the namespace.
"""
import argparse
import ipaddress
import os
import re
import socket
import subprocess
import sys

CHART = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEMPLATE = "templates/external-egress-netsecpol.yaml"


def fail(msg):
    print(f"check-egress: {msg}", file=sys.stderr)
    sys.exit(2)


def run(cmd):
    p = subprocess.run(cmd, capture_output=True, text=True)
    if p.returncode != 0:
        fail(f"{' '.join(cmd[:3])} ... failed:\n{p.stderr.strip()}")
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


def resolve_in_pod(args, hosts):
    pod = args.pod
    if not pod and not args.exec_prefix:
        out = run(["kubectl", "-n", args.namespace, "get", "pod", "-o", "name",
                   "-l", f"app.kubernetes.io/instance={args.release},app.kubernetes.io/component=zope"])
        pods = out.split()
        if not pods:
            fail(f"no Zope pod of release {args.release} in {args.namespace}; use --pod or --local")
        pod = pods[0]
    prefix = args.exec_prefix.split() if args.exec_prefix else ["kubectl", "-n", args.namespace, "exec", pod, "--"]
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
             + "\n(--python PATH for another interpreter, or --local)")
    print(f"# resolved in {pod if not args.exec_prefix else args.exec_prefix}, with {how}", file=sys.stderr)
    found, host = {}, None
    for line in out.splitlines():
        if line.startswith("@@ "):
            host = line[3:].strip()
            found[host] = set()
        elif host and line.strip():
            found[host].add(line.split()[0])
    return found


def resolve_locally(hosts):
    found = {}
    for h in hosts:
        try:
            found[h] = {a[4][0] for a in socket.getaddrinfo(h, None, socket.AF_INET)}
        except OSError:
            found[h] = set()
    print("# resolved on this machine (--local)", file=sys.stderr)
    return found


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("-r", "--release", required=True)
    ap.add_argument("-n", "--namespace", required=True)
    ap.add_argument("-f", "--values", action="append", default=[], help="values file (repeat, in deploy order)")
    ap.add_argument("--pod", help="pod to resolve in (default: a Zope pod of the release)")
    ap.add_argument("--local", action="store_true", help="resolve on this machine, not in the cluster")
    ap.add_argument("--python", default="/opt/zope/bin/python",
                    help="Python to resolve with in the pod (default: Zope's, %(default)s)")
    ap.add_argument("--exec-prefix", help=argparse.SUPPRESS)  # tests: e.g. "docker exec <container>"
    args = ap.parse_args()

    out = render(args)
    restricted = "externalEgress.restricted is off" not in out
    print(f"# externalEgress.restricted: {'on' if restricted else 'off (checking the list as it would apply)'}",
          file=sys.stderr)
    policies = rendered_destinations(out)
    if not any(policies.values()):
        fail("no externalEgress destinations rendered (externalEgress.pods empty, or every ownPolicy off?)")
    hosts = {h for dests in policies.values() for _, hs, _, _ in dests for h in hs}
    found = resolve_locally(hosts) if args.local else resolve_in_pod(args, hosts)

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
    print(f"\n{'all destinations match' if not problems else f'{problems} problem(s): update externalEgress.destinations (cidrs or hosts)'}")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
