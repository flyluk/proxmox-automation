# LAN DNS on MicroK8s

Replaces the old DNS host at `192.168.1.176` with CoreDNS in the cluster.
MetalLB advertises the same LAN address, so existing clients keep using `192.168.1.176`.
HTTP/HTTPS on that address is handled by the nginx reverse proxy in `../reverse-proxy/`.

## Apply

```bash
/home/flyluk/development/proxmox-automation/k8s-setup/install-dns.sh
```

## Check

```bash
kubectl -n dns get pods,svc
dig @192.168.1.176 microk8s-vm1.test.local A +short
dig @192.168.1.176 google.com A +short
```

## Records

Authoritative zone: `test.local`.
Other queries are forwarded to the LAN router at `192.168.1.1`.

Edit `configmap.yaml`, bump the SOA serial, then re-apply and restart:

```bash
kubectl apply -f configmap.yaml
kubectl -n dns rollout restart deploy/lan-dns
```

The previous DNS host must stay offline. Two machines answering on `192.168.1.176` will conflict.

## Public resolver

`192.168.1.176` is the LAN CoreDNS Service. The public address `59.148.88.164` is a separate resolver and is not managed by `install-dns.sh`.

See [`public-resolver-policy.md`](public-resolver-policy.md) for the required public DNS policy and the `restrict-public-resolver.sh` apply steps.
