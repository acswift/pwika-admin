# IDs and Passwords

Each site has a single ID, made from its URL. It's used for:

- the Linux user that sends files, with Pwika Sync or WinSCP
- the Pwika Cloud user
- the Django project, its folder, and its nginx and uWSGI files
- the PostgreSQL database (`IDdb`) and its user (`IDuser`)

## How the ID Is Made from the URL

- **custom domain**: the name, without `www.` or the ending
- **Pwika domain** (`pwika.com`, `pwika.site`, `svija.site`, `svija.live`, `svija.com`): the subdomain, with `pwika` in front if it has 3 characters or fewer
- punctuation is removed, and letters become lowercase

Special cases:

- endings in two parts (`.co.uk`, `.com.au`...) count as one
- a subdomain of a custom domain is joined to the name
- `pwika` is added in front of an ID that starts with a digit, because Linux doesn't allow it
- `pwika` is also added in front of the name of a Python module (`test`, `email`), which Django refuses, or of a system account (`postgres`, `www-data`), which the site would take over
- if the ID belongs to a site that already exists, `create.sh` skips it, unless `--replace` is given

| URL | ID |
|---|---|
| `example.com` | `example` |
| `shop.example.com` | `shopexample` |
| `pwika.com` | `pwika` |
| `en.pwika.com` | `pwikaen` |
| `cafe.svija.site` | `cafe` |
| `my-example-site.svija.site` | `myexamplesite` |
| `2024example.svija.site` | `pwika2024example` |
| `test.pwika.com` | `pwikatest` |

## Passwords

The scripts make 16-character passwords from the kernel's secure random source, with letters and digits only, and without the ones that look alike (`I l 1 O o 0`).

Each client gets **one password** for Pwika Sync, WinSCP and Pwika Cloud. A second one wouldn't protect much: anyone who can send files can already replace the whole site.

- **Pwika Cloud and Linux** only keep a hash of the password, so it can't be read back.
- **rsync** needs the password in plain text, in `/etc/rsyncd.scrt`. Only root can read that file, and rsync refuses to use it otherwise. A password can't contain a colon, which separates it from the user.
- **the database** has a password of its own, in the site's `settings.py`. Nobody needs to know it.

To get into a client's Pwika Cloud without emailing them, set a password from the server:

```bash
cd /srv/pwika/ID
/opt/venv/djangoEnv/bin/python manage.py changepassword ID
```
