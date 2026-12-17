# Where a Site Lives

Each site is in two places:

```text
/srv/pwika/ID/            the Django project: settings, static files, cache, RESET
└── SYNC -> /home/ID/SYNC
/home/ID/
└── SYNC/                 the site's files, and all that the client can see
```

Both ways of sending files, Pwika Sync (rsync) and WinSCP (SFTP), start in `/home/ID`. A client only sees `SYNC`, and not `settings.py`, which holds the database password and Django's secret key.

Pwika Cloud looks for `SYNC` in its working folder, `/srv/pwika/ID`, which is why there's a link.

## Why Permissions Aren't Enough

The website runs as the same Linux user as the client's login, so the client could write to anything that the site can write to. That includes the page cache, made of Python pickles, which can run code when they're loaded. Out of sight is out of reach.

`settings.py` can only be read by root and the web server (`640 root:www-data`).

## Restarting a Site

uWSGI doesn't notice changes to a site's Python files, such as `settings.py`. To restart the site:

```bash
touch /etc/uwsgi/sites/ID.ini
```

## Older Sites

Before version 0.3.0, everything was in `/home/ID`. `repair.sh` moves those sites to the new layout.
