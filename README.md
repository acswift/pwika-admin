![Pwika: SVG-based websites built in Adobe Illustrator](images/github_banner.png)

# Pwika Admin

[![lint and test](https://github.com/acswift/pwika-admin/actions/workflows/lint.yml/badge.svg?branch=main)](https://github.com/acswift/pwika-admin/actions/workflows/lint.yml)

Pwika Admin is a set of command-line tools that set up a Debian server for [Pwika](https://github.com/acswift/pwika) websites, then create and look after the sites on it.

Creating a new site is as easy as pasting a line from a spreadsheet: the script turns it into a working site, with its own database, HTTPS certificate and logins, then emails the client, in English or French.

Creating a site:

![Output of create.sh: each step of the installation is checked off, then a table shows the new site's address and ID, and where the login was emailed](https://files.pwika.com/images/pwika-admin/create-site.png)

## What's Inside

| script | what it does |
|---|---|
| `install.sh` | turns a fresh Debian 13 server into a host for Pwika sites |
| `create.sh` | creates sites, and emails each client their login |
| `backup.sh` | saves every site's database as JSON |
| `update.sh` | updates Pwika Cloud, then every site on the server |
| `reset-password.sh` | makes a new password for a site, and emails it to the client |
| `repair.sh` | puts back the owners and permissions of a site's files |
| `delete.sh` | deletes sites, and everything that belongs to them |

They share the functions in `lib.sh`. The email is built by `send_signup.py` from the texts in `templates/`, and the configuration files for Django, nginx, uWSGI, rsync and logrotate are in `required/`.

## How It's Built

- **it checks before it starts**: `create.sh` looks for mistakes in the site's line, then asks every one of the domain's nameservers for the site's address: Let's Encrypt can ask any of them, so they all have to agree
- **clients only see their own files**: the login used to send files can't reach the site's settings or code (see [Where a Site Lives](docs/where-a-site-lives.md))
- **clients' passwords are stored as hashes**, except where rsync needs the real one, in a file that only root can read (see [IDs and Passwords](docs/ids-and-passwords.md))
- **it's careful when deleting**: the scripts refuse an ID that could match more than one site, and a test makes sure of it

## Installing

First set up the server, as described in [Setting Up a Server](docs/install.md): that also downloads these scripts to `/opt/pwika-admin`.

Then, on the server, as root:

```bash
apt install bind9-dnsutils
echo "REPLY_TO=name@example.com" > /etc/pwika-admin.conf
```

`bind9-dnsutils` provides `dig`, which checks the DNS. `REPLY_TO` is where clients' answers to the signup email go.

To update the scripts:

```bash
git -C /opt/pwika-admin pull
```

### How Much a Server Can Handle

A 2GB Linode, with one processor, has room for about 10 sites and can build roughly 500 pages per minute. Beyond that, visitors start to wait.

It makes little difference whether the visits go to one site or are spread over all of them, because they share the same processor. Memory is what limits the number of sites: each one uses about 65 MB when it's quiet, and 170 MB when it's busy.

## Creating Sites

### 1. Add the DNS Record

Create an `A` record for the site that points to the server, but no `AAAA` record: Pwika servers only use IPv4 (`required/nginx_config` explains why). A new record can take a few minutes to reach all the nameservers.

### 2. Write the Sites File

The sites file is a text file with one line per site, and tabs between the cells, which is what you get by copying cells from a spreadsheet. It can have any name: here, it's `sites.tsv`.

```text
EN	example.pwika.com	Paul	Rodgers	client@example.com	Europe/Paris
FR	fr.pwika.com	Paul	Rodgers	client@example.com	Europe/Paris	SOURCESYNC
```

1. language, `EN` or `FR`: chooses the default site and the language of the email
2. URL, without `https://`
3. first name
4. last name (can be empty)
5. email address
6. [time zone](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones)
7. optional: a folder in `/opt` to copy instead of the default site. It holds the contents of the site's `SYNC` folder and exactly one `.json` file, its database saved by `backup.sh`: see [Moving a Site from Another Server](#moving-a-site-from-another-server)

Every site starts as a copy of another one. New clients get a default site from [pwika-sites](https://github.com/acswift/pwika-sites), which is downloaded automatically.

### 3. Run the Script

```bash
bash /opt/pwika-admin/create.sh sites.tsv
```

It ends with a list of the new sites. Each client's password is only in the email they receive. The details of each step are in `/opt/logs/create.log`.

A site that already exists is left alone. To delete it and start again:

```bash
bash /opt/pwika-admin/create.sh --replace sites.tsv
```

### Moving a Site from Another Server

Run `backup.sh` on the old server. Then, on the new one, make a copy of the site's `SYNC` folder in `/opt`, and put the JSON file inside that copy:

```bash
rsync -aP root@OLD-SERVER:/home/example/SYNC/ /opt/SOURCESYNC/
scp root@OLD-SERVER:/opt/backups/DATE-VERSION/example.json /opt/SOURCESYNC/
```

Remove any other JSON file from that folder, and put `SOURCESYNC` in the 7th column of the sites file.

## Looking After Sites

### Back Up

```bash
bash /opt/pwika-admin/backup.sh
```

This saves each site's database in `/opt/backups/DATE-VERSION/ID.json`, where `VERSION` is the version of Pwika Cloud. Login sessions are left out, and the `support` account that older sites had is removed.

### Update

When a new version of [Pwika Cloud](https://github.com/acswift/pwika-cloud) is out, make a backup, then:

```bash
bash /opt/pwika-admin/update.sh
```

This updates Pwika Cloud, then runs each site's database migrations, copies its static files and restarts it. The details of each step are in `/opt/logs/update.log`.

### Reset a Password

```bash
bash /opt/pwika-admin/reset-password.sh example.pwika.com EN
```

The client gets the new password by email, in English (`EN`) or French (`FR`). A forgotten password can't be looked up, only replaced.

### Repair

When a client can't send files anymore, this puts back the owners and permissions:

```bash
bash /opt/pwika-admin/repair.sh example.pwika.com
```

It can be run as often as you like. It also moves sites created before version 0.3.0 to [their new place](docs/where-a-site-lives.md).

### Delete

Delete the site's DNS record and make a backup, then:

```bash
bash /opt/pwika-admin/delete.sh example.pwika.com
```

After asking for confirmation, the script removes the site's files, database, login, configuration and certificate.

## Running the Tests

The tests don't need a server, and change nothing on your computer. The last one needs Node.js:

```bash
bash tests/test-site-id.sh
bash tests/test-teardown.sh
bash tests/test-obscurify.sh
```

## Questions and Bugs

Found a bug? Please [open an issue](https://github.com/acswift/pwika-admin/issues). For a security problem, see [SECURITY.md](SECURITY.md).

## License

Copyright (c) Andrew Swift — [GNU AGPL v3](LICENSE) or later.

## Author

Made by [Andrew Swift](https://github.com/acswift), a full-stack developer in Toulouse — [LinkedIn](https://www.linkedin.com/in/andrew-swift-89415014b/)
