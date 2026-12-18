# Static Sites

How to serve a folder of plain files (zips, PDFs, images, a few HTML pages) from a Pwika server. nginx sends the files as they are: there's no Django, database or sync account.

For a real Pwika site, use [pwika-admin](https://github.com/acswift/pwika-admin) instead.

The examples use the address `example.pwika.com` and the short name `exampleid`. Replace both with your own.

## DNS

Create an `A` record for the site, pointing to the server's IPv4 address. Don't add an `AAAA` record: Pwika servers use IPv4 only.

Wait until this prints the server's address, because the certificate can't be made before then:

```bash
dig +short example.pwika.com
```

## Folders

On the server, create one folder for the files and one for the logs:

```bash
mkdir -p /srv/example.pwika.com /opt/logs/exampleid
```

## nginx

Create `/etc/nginx/sites-available/exampleid`:

```nginx
server {
    listen 80;
    server_name example.pwika.com;

    root /srv/example.pwika.com;
    charset utf-8;

    # browsers check for a newer version each time
    add_header Cache-Control no-cache always;

    access_log /opt/logs/exampleid/nginx.access;
    error_log /opt/logs/exampleid/nginx.error error;

    location / {
        try_files $uri $uri/ =404;
    }

    # hidden files stay private
    location ~ /\. {
        deny all;
    }
}
```

Turn the site on:

```bash
ln -s /etc/nginx/sites-available/exampleid /etc/nginx/sites-enabled/
nginx -t && systemctl reload nginx
```

## Certificate

```bash
certbot --nginx -d example.pwika.com --redirect
```

certbot gets the certificate, adds it to the nginx configuration and redirects http to https. It also renews the certificate automatically.

## Uploading

On your computer, keep the site's files in a folder of their own, here `SYNC`, so that notes can sit next to it without being uploaded:

```text
example.pwika.com/
├── SYNC/       the site's files
└── rsync.md    the upload command
```

Upload the contents of `SYNC`:

```bash
rsync -rtP --exclude .DS_Store example.pwika.com/SYNC/ root@000.000.000.000:/srv/example.pwika.com/
```

The slash after `SYNC` matters: without it, rsync copies the folder itself instead of what's inside.

rsync doesn't delete anything on the server. To take a file offline, delete it there too.

## Checking

```bash
curl -I https://example.pwika.com/
```

- `200`: the site has an `index.html`, and it works
- `403`: there's no `index.html`; nginx never lists a folder's contents, but the files in it can still be downloaded
- `404`: the file doesn't exist

Anyone who has or guesses a file's address can download it, so don't put anything private here.

## Removing a Site

Delete the DNS record, then on the server:

```bash
rm /etc/nginx/sites-enabled/exampleid /etc/nginx/sites-available/exampleid
nginx -t && systemctl reload nginx
certbot delete --cert-name example.pwika.com
rm -r /srv/example.pwika.com /opt/logs/exampleid
```
