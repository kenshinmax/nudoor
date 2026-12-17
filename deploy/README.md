# Deploying Nudoor to a DigitalOcean Droplet

The Next.js app lives in `site/`. This folder holds everything needed to run it on one Droplet:
Caddy (automatic HTTPS) in front, the app under systemd, secrets in `/etc/nudoor.env`.

## 1. Create the Droplet
- Ubuntu 24.04 LTS, **Basic, $6/mo (1 GB)** recommended. The $4 (512 MB) plan can work because `setup.sh` adds 2 GB of swap, but builds will be slow.
- Add your SSH key. Do not use password login.
- Note the Droplet's IPv4 address.

## 2. Point DNS at it (Route 53, zone `nudoor.biz`)
Add two **A** records, TTL 300, value = the Droplet IP:
- name blank (`nudoor.biz`)
- name `www`

Wait until `dig +short nudoor.biz` shows the IP. Caddy cannot get a certificate before that.
Leave the existing MX, TXT, DKIM and CNAME records alone, since they run your email.

## 3. Install
```sh
ssh root@<droplet-ip>
curl -fsSL https://raw.githubusercontent.com/kenshinmax/nudoor/main/deploy/setup.sh -o setup.sh   # public repo
# private repo: git clone it with a deploy key first, then run setup.sh from the clone
bash setup.sh nudoor.biz https://github.com/kenshinmax/nudoor.git
```

## 4. Secrets
```sh
nano /etc/nudoor.env     # fill in Stripe, Resend, HubSpot, Turnstile values
```
Use **Stripe test keys** first. With `REQUIRE_INTEGRATIONS=true` the app refuses to start if any required key is empty.
Set it to `true` only when every key is filled in.

## 5. Deploy
```sh
bash /opt/nudoor/deploy/deploy.sh
```
Run the same command for every later release (after pushing to `main`).

## Checks
- `systemctl status nudoor` and `journalctl -u nudoor -f` for app logs
- `systemctl status caddy` for certificate problems
- `curl -I https://nudoor.biz`

## Stripe webhook
Add `https://nudoor.biz/api/stripe/webhook` for `checkout.session.completed` in Stripe, and put the signing secret in `STRIPE_WEBHOOK_SECRET`. Then `systemctl restart nudoor`.

## Limits to know about
- One server, one instance: the rate limiter and processed-Stripe-event store are in memory, so a restart clears them. Keep webhook handling safe to run twice.
- Updates: `unattended-upgrades` is installed for security patches. Reboot occasionally when the system asks.
- Backups: there is no database. The only state to keep is `/etc/nudoor.env`. Store a copy somewhere safe, such as a password manager.
