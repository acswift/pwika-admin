![Pwika: SVG-based websites built in Adobe Illustrator](images/github_banner.png)

# Pwika Server

`install.sh` turns a fresh Debian 13 server into a host for [Pwika Cloud](https://github.com/acswift/pwika-cloud) sites: nginx, uWSGI, PostgreSQL, HTTPS certificates from Let's Encrypt, a firewall, SFTP and rsync accounts for the sites, and Postfix with DKIM to send mail. It takes about four minutes, and can be run again after fixing a failure.

The sites themselves are then created with [pwika-admin](https://github.com/acswift/pwika-admin).

## Initial Build

- start with a blank Debian 13 image at [Akamai](https://cloud.linode.com) (to start over on an existing server, use `•••` › `Rebuild`)
- use `Shared CPU` / `Nanode 1GB`
- choose a strong root password, for example one made by your password manager
- don't include SSH keys
- uncheck "Disk Encryption"
- the server takes about a minute to start up

Copy your SSH key to it, even when rebuilding an existing server:

```bash
# on local computer
ssh-copy-id root@000.000.000.000
```

A **dev server** (`CLOUD=maintain`, below) pushes to Pwika Cloud, so it needs a deploy key:

```bash
# on server
ssh-keygen -t ed25519 -C "pwika-cloud deploy key, SERVERNAME" -N "" -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub
```

Paste the key into [pwika-cloud › Settings › Deploy keys](https://github.com/acswift/pwika-cloud/settings/keys) and check **Allow write access**. A deploy key works for that one repo only. After a rebuild, delete the old one there first.

A production server needs no GitHub key: it only reads public repos over https.

```bash
# on server
apt update -y
apt-get install -y git
```

Set up your Git and bash profiles now, if you use them.

## Installation

Clone this repo on the server:

```bash
git clone https://github.com/acswift/pwika-server.git /opt/server
```

Run [install.sh](install.sh) with its settings:

```bash
cd /opt/server
EMAIL=name+server+certbot@example.com DOMAIN=example.com ./install.sh
reboot
```

| setting | meaning |
| --- | --- |
| `EMAIL` | used only by certbot: the contact address of the server's Let's Encrypt account |
| `DOMAIN` | the domain Postfix sends mail as |
| `CLOUD` | optional<br>`main` (the default): installs [Pwika Cloud](https://github.com/acswift/pwika-cloud) with pip<br>`maintain`: clones it to `/opt/pwika-cloud` so changes can be pushed from the server (needs a deploy key, see [Initial Build](#initial-build)) |

Everything here runs as root: logins are SSH-key only (password login stays on for the chrooted SFTP accounts).

The script stops at the first error and can be run again once it's fixed. Its output is also saved in `/var/log/pwika-install.log`.

## DNS

The server's own records go in the DNS zone of the main domain: for `dns02.pwika.com`, in **Domains › pwika.com** at [Linode](https://cloud.linode.com/domains). Names there are relative to the zone, and values go in without quotes.

In the table, `dns02` stands for the first part of `DOMAIN` and `000.000.000.000` for the server's IPv4 address:

| type | name | value |
| --- | --- | --- |
| A | `dns02` | `000.000.000.000` |
| TXT | `dns02` | `v=spf1 ip4:000.000.000.000 -all` |
| TXT | `dns02._domainkey.dns02` | printed at the end of install.sh, or see below |
| TXT | `_dmarc.dns02` | `v=DMARC1; p=quarantine; rua=mailto:name+server+dmarc@example.com; adkim=r; aspf=r` |

The DKIM value as one line, ready to paste:

```bash
# on server
grep -o '"[^"]*"' /etc/dkimkeys/*.txt | tr -d '"\n'; echo
```

Once the A record resolves, set the **reverse DNS** of the address to the server's name: `Linodes` › the server › `Network` › the IPv4 address's `•••` › `Edit RDNS`. Receiving mail servers check that the address's name matches the name the server greets them with.

To check (from any computer; changes can take a while to show up):

```bash
dig +short A dns02.pwika.com
dig +short TXT dns02.pwika.com
dig +short TXT dns02._domainkey.dns02.pwika.com
dig +short TXT _dmarc.dns02.pwika.com
dig +short -x 000.000.000.000
```

The A record also stops sudo's `unable to resolve host` warning.

## More

- [mail.md](mail.md): what each DNS record is for, and how to test the mail
- [static-site.md](static-site.md): serving a few plain files without a Pwika site

Found a bug? Please [open an issue](https://github.com/acswift/pwika-server/issues). For a security problem, see [SECURITY.md](SECURITY.md).

## License

Copyright (c) Andrew Swift — [GNU AGPL v3](LICENSE) or later.
