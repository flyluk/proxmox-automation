# Nginx reverse proxy for the lab cluster

This proxy shares `192.168.1.176` with DNS. DNS uses port 53; nginx uses ports 80 and 443.
The same proxy is also published on `192.168.1.172` for the existing router HTTPS forward.
`simpleqa.flyluk.com` is sent to the SimpleQA LoadBalancer at `192.168.1.57:443`.

## Current routes

| Host | Backend |
| --- | --- |
| `simpleqa.flyluk.com` | `192.168.1.57:443` |
| `simpleqa.dev-vm1.test.local` | `192.168.1.57:443` |
| `simpleqa.test.local` | `192.168.1.57:443` |

`simpleqa.flyluk.com` uses the public Let's Encrypt certificate in Secret `edge/edge-tls-public`.
The local names keep the self-signed certificate in Secret `edge/edge-tls`.

## Request limits

The SimpleQA HTTPS servers apply these edge rules:

- Request bodies larger than 50 MiB are rejected, matching SimpleQA `max_attachment_bytes`.
- URIs that contain control characters return 400.
- `/issue-api/metrics` and `/test-api/metrics` return 404.
- `/issue-api/auth/login` is limited to 10 requests per minute per client, with a burst of 5.
- Other POST requests are limited to 20 requests per second per client, with a burst of 40.

## Apply

```bash
/home/flyluk/development/proxmox-automation/k8s-setup/install-nginx.sh
```

The install script creates self-signed Secrets `edge/edge-tls` and `edge/edge-tls-public` if they are missing, so the Deployment can start.
It then restarts nginx so ConfigMap changes take effect.
ConfigMap `edge/edge-acme` holds HTTP-01 challenge files for Let's Encrypt.

After editing `configmap.yaml`, re-run `install-nginx.sh` or apply the ConfigMap and restart the Deployment:

```bash
kubectl apply -f configmap.yaml
kubectl -n edge rollout restart deploy/nginx-reverse-proxy
```

## Certificates

Issue or replace the public certificate:

```bash
/home/flyluk/development/proxmox-automation/k8s-setup/reverse-proxy/issue-cert.sh
```

Use `--staging` first if you only want a Let's Encrypt test certificate.

Renewal is handled by `certbot.timer`. The saved hooks publish the HTTP-01 token through nginx, then copy the renewed certificate into `edge/edge-tls-public` and reload nginx.

## Check

```bash
curl -I https://simpleqa.flyluk.com/
curl -I --resolve simpleqa.flyluk.com:443:192.168.1.176 https://simpleqa.flyluk.com/
```
