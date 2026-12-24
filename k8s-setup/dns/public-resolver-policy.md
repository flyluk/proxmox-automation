# Public DNS policy for flyluk.com

The public address `59.148.88.164:53` is a separate resolver from the cluster
CoreDNS Service at `192.168.1.176`. Cluster DNS stays authoritative only for
`test.local` and forwards other queries to `192.168.1.1`.

## Required policy on 59.148.88.164

- Recursion is allowed only for trusted LAN/VPN networks.
- WAN clients may query names this host is authoritative for, including
  `flyluk.com` records that must stay public.
- `version.bind`, `hostname.bind`, and `id.server` CHAOS queries from the
  internet are refused or hidden.
- TCP/UDP 53 on the WAN is closed except where authoritative `flyluk.com`
  answers are required.
- dnsmasq must be newer than 2.83.

## Apply

Run `k8s-setup/dns/restrict-public-resolver.sh` from the host that owns
`59.148.88.164`, or from dev-vm1 once SSH access to that host is available.

## Current reachability from dev-vm1

On 2026-12-19, `59.148.88.164` answered from one hop away and still returned
`dnsmasq-2.83` plus recursive answers for `example.com`. Known LAN hosts did
not present that dnsmasq identity, and SSH to the WAN address is closed. The
policy files are in this directory; the live daemon still needs a change on
the host that owns `59.148.88.164`.

## Check

```bash
# External recursion must fail.
dig @59.148.88.164 example.com A +norecurse
dig @59.148.88.164 example.com A

# CHAOS version must not leak to the internet.
dig @59.148.88.164 version.bind CH TXT

# LAN clients still resolve lab names through CoreDNS.
dig @192.168.1.176 simpleqa.test.local A +short
```
