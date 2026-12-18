# Mail

Each server sends mail — contact forms, notifications — as `noreply@` its own name, for example `noreply@dns02.pwika.com`. It takes no mail from outside.

[install.sh](install.sh) sets up Postfix and OpenDKIM and makes the DKIM key, using `DOMAIN` as the server's name. What's left is DNS, and telling the sites to send.

## Why Each Server Has Its Own Name

The server's name, its reverse DNS, the name Postfix greets other servers with, the DKIM domain and the From address are all the same, which is what receiving servers check.

The main domain's own records (pwika.com's mail goes through Google) stay untouched, and a server that gets marked as a spammer only affects its own name.

The DKIM **selector** is just a word naming the key: install.sh uses the first part of `DOMAIN`, so `dns02` for `dns02.pwika.com`.

## DNS Records

The four records and the reverse DNS are listed in the [README](README.md#dns). Linode only accepts the reverse DNS once the A record resolves.

Notes:

- the server only sends over IPv4, so no AAAA or `ip6:` is needed
- SPF: list both addresses during a Linode IP swap, and remove the old one afterwards
- `-all` → mail from any other address fails SPF
- `p=quarantine` → mail failing DKIM and SPF goes to spam; switch to `p=reject` once everything works
- `rua` is where daily DMARC reports are sent

## Sites

Sites send from `noreply@` the server's name, which Pwika Cloud reads from `/etc/mailname` (written by `install.sh`). There's nothing to set in the site. The recipient is the **email** setting of the site's section.

## Testing

Send a test message through Postfix:

```bash
swaks --server localhost --to EMAIL --from noreply@$(hostname)
```

Without `--server localhost`, swaks skips Postfix and delivers the message itself: no DKIM signature, and it may go out over IPv6, which Gmail refuses (`550-5.7.1 … IPv6 sending guidelines`).

Check that the queue has emptied:

```bash
mailq
```

In Gmail, open the message, then `⋮` › `Show original`. The summary at the top should show:

```text
SPF:   PASS
DKIM:  PASS
DMARC: PASS
```

DNS changes can take a few hours to be seen everywhere.

## Debugging

Follow the logs live (send with `swaks` in another window):

```bash
journalctl -f -t postfix/smtp -t postfix/qmgr -t postfix/pickup -t postfix/cleanup -t opendkim
```

Every message should get a line `DKIM-Signature field added (s=dns02, d=dns02.pwika.com)`.

Outgoing port 25 is blocked on new Linode accounts until support opens it. To check:

```bash
timeout 5 bash -c '</dev/tcp/gmail-smtp-in.l.google.com/25' && echo open || echo blocked
```

## Changing the Server's Name

Run install.sh again with the new `DOMAIN`. It renames the server, updates Postfix and OpenDKIM, and makes a key for the new selector. Then add the new DNS records and update the sites' mail server setting.
