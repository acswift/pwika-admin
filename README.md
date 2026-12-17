
<!-- vim: set foldmethod=marker fmr=###,--- :-->

![Pwika: SVG-based websites built in Adobe Illustrator][logo]

[logo]: images/github_banner.png "Pwika: SVG-based websites built in Adobe Illustrator"

### Pwika Site Management

[![lint and test](https://github.com/acswift/pwika-admin/actions/workflows/lint.yml/badge.svg?branch=main)](https://github.com/acswift/pwika-admin/actions/workflows/lint.yml)

Scripts that create, back up, repair and delete Pwika sites on a server set up with [pwika-server](https://github.com/acswift/pwika-server).

Every site is a copy of an existing Pwika site — there is no such thing as a "blank" one. New clients get one of the default sites from [pwika-sites](https://github.com/acswift/pwika-sites), in English or French.

- `create.sh` — creates sites from a few columns of the clients sheet, and emails each client their logins
- `backup.sh` — saves every site's database as JSON
- `reset-password.sh` — a new password for a site, emailed to the client
- `repair.sh` — puts back a site's file owners and permissions
- `delete.sh` — deletes sites and everything that belongs to them
- `send_signup.py` — the signup email, from `templates/` (English and French, HTML and plain text)
- `lib.sh` — the functions they share
- `tests/` — checks that run on a Mac: `bash tests/test-site-id.sh`, `bash tests/test-teardown.sh`, `bash tests/test-obscurify.sh` (needs node)

An [Akamai](https://cloud.linode.com) **Nanode** can handle up to **10 sites**.

---
### Installing on a Server

Once, on each server:
```bash
cd /opt
git clone git@github.com:acswift/pwika-admin.git
apt install bind9-dnsutils
echo "REPLY_TO=name@example.com" > /etc/pwika-admin.conf
```
`bind9-dnsutils` provides `dig`, which create.sh uses to check DNS. `REPLY_TO` is where clients' answers to the signup email go.

To update:
```bash
git -C /opt/pwika-admin pull
```
---

<details><summary>Site Creation</summary>

### Site Creation

----
#### 1. DNS

Create an `A` record for the site, pointing to the server — no `AAAA` record: Pwika servers use IPv4 only (see `required/nginx_config`).

create.sh asks every one of the domain's nameservers and won't start until they all answer with this server's address. A new record can take a few minutes to reach them all.

----
#### 2. The Sites File

One line per site, the cells separated by tabs — copying cells from the clients sheet gives exactly that:
```text
EN	en.pwika.com	Paul	Rodgers	client@example.com	Europe/Paris
FR	fr.pwika.com	Paul	Rodgers	client@example.com	Europe/Paris
```
1. langue: `EN` or `FR`, for the default site and the email
2. URL, without `https://`
3. first name
4. last name (can be empty)
5. email address
6. time zone ([list](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones))
7. optional: a folder in `/opt` to copy instead of the default site, for a site moved from another server (see below)

Names can have spaces and accents. Everything else is made by the script: the ID (see **User IDs & Passwords**), the client's password and the database password.

----
#### 3. Run

```bash
bash /opt/pwika-admin/create.sh sites.tsv
```
For each site the script checks the line and the DNS, builds the site, gets its https certificate and sends the signup email. It ends with a table of the logins — they appear there and in the email, nowhere else.

A site that already exists is left alone. To rebuild it from scratch, deleting its pages and database:
```bash
bash /opt/pwika-admin/create.sh --replace sites.tsv
```
What each step printed is in `/opt/logs/create.log`.

----
#### Moving a Site from Another Server

On the old server, `backup.sh` saves the database. Copy the site's `SYNC` folder and its JSON to the new server, into one folder:
```bash
rsync -aP root@OLD-SERVER:/home/example/SYNC/ /opt/SYNCEXAMPLE/
scp root@OLD-SERVER:/opt/backups/DATE-VERSION/example.json /opt/SYNCEXAMPLE/
```
Remove any other JSON file from that folder, then put `SYNCEXAMPLE` in the 7th column.

---

</details><details><summary>Site Backup</summary>

### Site Backup

```bash
bash /opt/pwika-admin/backup.sh
```
Saves every site on the server to `/opt/backups/[date]-[Pwika Cloud version]/[ID].json`, leaving out login sessions.

It also deletes each site's old `support` user, which had the same password on every site. To get into a client's Pwika Cloud, set a password from the server instead:
```bash
cd /srv/pwika/ID
/opt/venv/djangoEnv/bin/python manage.py changepassword ID
```
---

</details><details><summary>Password Reset</summary>

### Password Reset

```bash
bash /opt/pwika-admin/reset-password.sh en.pwika.com EN
```
Makes a new password, for sync and Pwika Cloud alike, and emails it, in English or French, to the site's Cloud user.

The server keeps no readable copy of a Cloud password, only a hash, so a forgotten password is replaced, never looked up.

---

</details><details><summary>Site Repair & Deletion</summary>

### Site Repair

When a user can't sync anymore, put back the file owners and permissions:
```bash
bash /opt/pwika-admin/repair.sh en.pwika.com
```
A site still in the old layout, with everything in `/home/ID`, is moved to the current one first (see **Where a Site Lives**). Running it again changes nothing.
### Site Deletion

Delete the site's DNS record at [Linode](https://cloud.linode.com/domains/), make a backup, then:
```bash
bash /opt/pwika-admin/delete.sh en.pwika.com
```
It asks before deleting. The site's files, database, sync user, nginx and uWSGI configuration, rsync entry and certificate are all removed.

---

</details><details><summary>Utilities</summary>

### Utilities

List all groups:
```bash
less /etc/group
```
List all users:
```bash
cut -d: -f1 /etc/passwd
```
Get a users groups by typing:
```bash
groups USERNAME
```
Get a user's home directory by typing:
```bash
getent passwd USERNAME
```
Delete a group:
```bash
groupdel GROUPNAME
```
---

</details><details><summary>Where a Site Lives</summary>

### Where a Site Lives

```text
/srv/pwika/ID/            the Django project: settings, static files, cache, RESET
└── SYNC -> /home/ID/SYNC
/home/ID/
└── SYNC/                 the site's files, and all a sync user can see
```
Pwika Sync (the rsync module) and WinSCP (the SFTP chroot) both start in `/home/ID`, so a client sees only `SYNC`: not `settings.py`, which holds the database password and Django's secret key. The server code finds `SYNC` relative to its working folder, `/srv/pwika/ID`, hence the link.

Permissions alone wouldn't be enough: the website runs as the same Linux user as the sync login, so anything the site can write, such as its page cache (Python pickles, which can run code when loaded), the client could write too. Out of sight is out of reach.

`settings.py` is readable by root and the web server only (`640 root:www-data`).

---

</details><details><summary>Passwords</summary>

### Passwords

The scripts make every password the same way: 16 letters and digits, without the look-alikes `I l 1 O o 0`, from the kernel's secure random source (`new_password` in lib.sh).

Each client gets **one password** for Pwika Sync, WinSCP and Pwika Cloud: people struggle with passwords enough as it is. A second password wouldn't protect much: anyone who can sync can already replace every file of the site.

The rsync daemon reads sync passwords in plain text from `/etc/rsyncd.scrt`, so that file must be readable by root only — rsync refuses it otherwise. The other passwords are stored as hashes.

A colon can't be used in a sync password: rsyncd.scrt uses it to separate user and password.

---

</details><details><summary>User IDs & Passwords</summary>

### User IDs & Passwords: Definitions

Each Pwika account uses several user IDs and passwords:

**web site url**: self-evident.

**Ubuntu user & password**: used to configure the **rsync dæmon**
- user has permission to access the **SYNC folder** only 

**Django project name**: used for the **site folder** and **uWSGI and NGINX configuration files**

**PostgreSQL database, user & password**: used by Django to store **site data**
- password is **created randomly** when the site is created, in `[project folder]/settings.py`
- user: Django project name + 'user'
- database name: Django project name + 'db' 

**Pwika Cloud ID & password**: configured by creation script but not used by server

----
#### How the ID Is Made from the URL

The sync ID (Ubuntu user), the admin ID (Pwika Cloud user) and the Django project name are all the same ID, made from the site's URL:

- **custom domain**: the name without `www.` or the TLD
- **Pwika domain** (`pwika.com`, `pwika.site`, `svija.site`, `svija.live`, `svija.com`): the subdomain, with `pwika` in front if it is 3 characters or less
- punctuation is removed, and letters are lowercased

Edge cases:

- two-part TLDs (`.co.uk`, `.com.au`…) count as the TLD
- a subdomain of a custom domain is joined to the name: `shop.example.com` → `shopexample`
- an ID that would start with a digit gets `pwika` in front (Linux usernames can't start with a digit)
- an ID that is the name of a Python module (`test`, `email`) or of a system account (`postgres`, `www-data`) gets `pwika` in front: Django refuses the first, and create.sh would take over the second
- an ID that belongs to an existing site stops the script, unless `--replace` is given

| URL | ID |
|---|---|
| example.com | `example` |
| pwika.com | `pwika` |
| en.pwika.com | `pwikaen` |
| cafe.svija.site | `cafe` |
| my-example-site.svija.site | `myexamplesite` |
| 2024example.svija.site | `pwika2024example` |
| test.pwika.com | `pwikatest` |

---

</details>

