#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: lib.sh

#   functions shared by create.sh, delete.sh, backup.sh, repair.sh
#   and reset-password.sh — sourced by them, never run on its own

#———————————————————————————————————————— settings

#   a site on one of these domains is a "Pwika site": its ID comes from
#   the subdomain (README › How the ID Is Made from the URL)

pwika_domains=(pwika.com pwika.site svija.site svija.live svija.com)

#   endings that count as a single TLD

two_part_tlds=(co.uk org.uk me.uk com.au net.au co.nz co.jp com.br co.za)

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
venv=/opt/venv/djangoEnv

#   each site lives in two places: the Django project in $sites/ID, out of
#   the sync user's reach, and the SYNC folder alone in /home/ID, which is
#   all Pwika Sync and WinSCP can see; $sites/ID/SYNC links to it

sites=/srv/pwika

#   per-server settings, kept out of the repo:
#     REPLY_TO=name@example.com    where clients' answers to emails go

reply_to=''
if [[ -r /etc/pwika-admin.conf ]]; then
  # shellcheck source=/dev/null
  source /etc/pwika-admin.conf
  # shellcheck disable=SC2034 # used by create.sh and reset-password.sh
  reply_to=${REPLY_TO:-}
fi

bold=$'\e[1m'
normal=$'\e[0m'
##

#:::::::::::::::::::::::::::::::::::::::: main functions

#———————————————————————————————————————— site_id(url)

#   makes the site's ID — used for the Linux user, the Pwika Cloud user,
#   the Django project, the database and the home folder

site_id(){
  local host id name d t
  host=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  host=${host%.}
  host=${host#www.}

  for d in "${pwika_domains[@]}"; do
    if [[ $host == *."$d" ]]; then
      id=${host%."$d"}
      id=${id//[^a-z0-9]/}
      if (( ${#id} <= 3 )); then id="pwika$id"; fi
      break
    fi
  done

  if [[ -z $id ]]; then
    name=${host%.*}
    for t in "${two_part_tlds[@]}"; do
      if [[ $host == *."$t" ]]; then name=${host%."$t"}; break; fi
    done
    id=${name//[^a-z0-9]/}
  fi

  if [[ $id == [0-9]* ]]; then id="pwika$id"; fi
  printf '%s\n' "$id"
}
##
#———————————————————————————————————————— usable_id(id)

#   puts pwika in front of an ID that would clash with what the server
#   already has: a Python module (Django refuses a project named "test"
#   or "email") or a system account (uid or gid below 1000: "postgres",
#   "www-data") — create.sh would otherwise take that account over

usable_id(){
  local id=$1 uid gid
  uid=$(id -u "$id" 2> /dev/null)
  gid=$(getent group "$id" | cut -d: -f3)

  if "$venv/bin/python" -I -c "import $id" 2> /dev/null \
     || [[ -n $uid && $uid -lt 1000 ]] \
     || [[ -n $gid && $gid -lt 1000 ]]; then
    id="pwika$id"
  fi
  printf '%s\n' "$id"
}
##
#———————————————————————————————————————— dns_ready(url)

#   true when every nameserver of the domain answers with this server's
#   IPv4 address — Let's Encrypt asks any one of them, so all must agree

dns_ready(){
  local url=$1 ip zone servers ns answer ok=0
  ip=$(server_ip)
  zone=$url

  while [[ $zone == *.*.* ]] && ! dig +short NS "$zone" | grep -q '\.$'; do
    zone=${zone#*.}
  done

  servers=$(dig +short NS "$zone")
  if [[ -z $servers ]]; then
    printf '  no nameservers found for %s\n' "$url"
    return 1
  fi

  for ns in $servers; do
    answer=$(dig +short A "$url" @"$ns" | tail -n 1)
    if [[ $answer != "$ip" ]]; then
      printf '  %s answers %s, not %s\n' "$ns" "${answer:-nothing}" "$ip"
      ok=1
    fi
  done
  return $ok
}
##
#———————————————————————————————————————— set_linux_user(id, password)

#   the sync user: SFTP only (group restricted), no shell
#   -N stops useradd from making a group named after the user — a group
#   like that, left by an old site, would make useradd fail

set_linux_user(){
  local id=$1 pw=$2
  getent group restricted > /dev/null || groupadd restricted

  if id -u "$id" > /dev/null 2>&1; then
    usermod -d "/home/$id" -s /bin/false -g restricted "$id" > /dev/null
  else
    useradd -N -g restricted -d "/home/$id" -s /bin/false "$id"
  fi

  printf '%s:%s\n' "$id" "$pw" | chpasswd
}
##
#———————————————————————————————————————— set_rsync_entry(id, password)

#   the rsync daemon reads plain-text passwords from rsyncd.scrt, so the
#   file must stay readable by root only — rsync checks that itself

set_rsync_entry(){
  local id=$1 pw=$2
  remove_rsync_entry "$id"

  sed "s/ubuntu_user\*/$id/g; s/folder\*/$id/g" "$repo/required/rsyncd.conf" >> /etc/rsyncd.conf
  printf '%s:%s\n' "$id" "$pw" >> /etc/rsyncd.scrt
  chmod 600 /etc/rsyncd.scrt
}
##
#———————————————————————————————————————— fix_permissions(id)

#   the home folder belongs to root (SFTP's chroot needs that) and holds
#   only SYNC, which belongs to the sync user; the project belongs to
#   root, with settings.py readable by the web server only

fix_permissions(){
  local id=$1 project=$sites/$1
  chown root: "/home/$id"
  chmod 755 "/home/$id"
  chown -R "$id":restricted "/home/$id/SYNC"
  chmod -R u+rwX,go+rX "/home/$id/SYNC"

  chown -R root: "$project"
  chmod -R u+rwX,go+rX,go-w "$project"
  ln -sfn "/home/$id/SYNC" "$project/SYNC"
  chown -h "$id":restricted "$project/SYNC"
  chown root:www-data "$project/$id/settings.py"
  chmod 640 "$project/$id/settings.py"
  mkdir -p "$project/cache"
  chown -R "$id":www-data "$project/cache"

  mkdir -p "/opt/logs/$id"
  chown "$id":www-data "/opt/logs/$id"
}
##
#———————————————————————————————————————— teardown_site(id, url)

#   removes every piece of a site; each step is safe when the piece is
#   already gone, so it also clears what a half-finished install left

#   the uWSGI file goes first: while it exists, uWSGI restarts the site
#   as soon as its processes are killed, and userdel refuses a user that
#   still has processes

teardown_site(){
  local id=$1 url=$2

  # an empty ID, or "/", would delete everything in /home
  if [[ ! $id =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then
    fail "'$id' is not a site ID: nothing deleted"
    exit 1
  fi

  rm -f "/etc/uwsgi/sites/$id.ini"
  rm -f "/etc/nginx/sites-available/$id" "/etc/nginx/sites-enabled/$id"
  sleep 2
  stop_processes "$id"
  id -u "$id" > /dev/null 2>&1 && { userdel "$id" || fail "userdel $id failed: run delete.sh again"; }
  getent group "$id" > /dev/null && groupdel "$id" 2> /dev/null

  rm -rf "/home/${id:?}" "${sites:?}/$id" "/opt/logs/$id"
  certbot delete --cert-name "$url" --non-interactive > /dev/null 2>&1

  remove_rsync_entry "$id"
  drop_database "$id"
  nginx -t > /dev/null 2>&1 && systemctl reload nginx
}
##

#———————————————————————————————————————— move_to_sites(id)

#   moves a site from the old layout (everything in /home/ID) to the
#   current one: the project to $sites/ID, SYNC alone in /home/ID; does
#   nothing for a site that has already moved

move_to_sites(){
  local id=$1 project=$sites/$1 item
  [[ -f /home/$id/manage.py ]] || return 0

  mkdir -p "$project"
  for item in "/home/$id"/* "/home/$id"/.[!.]*; do
    [[ -e $item && $(basename "$item") != SYNC ]] && mv "$item" "$project/"
  done
  ln -sfn "/home/$id/SYNC" "$project/SYNC"

  sed -i "s|/home/$id|$project|g" "/etc/uwsgi/sites/$id.ini" "/etc/nginx/sites-available/$id"
  say "$id moved to $project"
}
##

#:::::::::::::::::::::::::::::::::::::::: sub-functions

#———————————————————————————————————————— stop_processes(id)

#   asks the user's processes to stop, then forces them, and waits until
#   they're really gone: pkill only sends the signal, and userdel refuses
#   a user that still has processes

stop_processes(){
  local id=$1 i
  pkill -u "$id" 2> /dev/null
  for i in {1..20}; do
    pgrep -u "$id" > /dev/null || return 0
    (( i == 5 )) && pkill -9 -u "$id" 2> /dev/null
    sleep 0.5
  done
  return 1
}
##

#———————————————————————————————————————— new_password

#   16 characters, letters and digits without I l 1 O o 0
#   /dev/urandom is the kernel's secure random source — bash's $RANDOM
#   is not meant for secrets

new_password(){
  LC_ALL=C tr -dc 'A-HJ-NP-Za-kmnp-z2-9' < /dev/urandom | head -c 16
}
##
#———————————————————————————————————————— server_ip

#   the IPv4 address this server uses to reach the internet

server_ip(){
  ip -4 route get 1.1.1.1 | awk '{ for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1) }'
}
##
#———————————————————————————————————————— find_site_id(url or id)

#   the ID of an existing site: the name of the nginx file that serves
#   the URL — older sites don't always follow the ID rule

find_site_id(){
  local arg=$1 file
  if [[ $arg != *.* ]]; then
    printf '%s\n' "$arg"
    return
  fi
  file=$(grep -lE "server_name[^;]*[[:space:]]${arg}[[:space:];]" /etc/nginx/sites-available/* 2> /dev/null | head -n 1)
  if [[ -n $file ]]; then
    basename "$file"
  else
    usable_id "$(site_id "$arg")"
  fi
}
##
#———————————————————————————————————————— site_exists(id)

site_exists(){ [[ -n $(project_dir "$1") ]]; }
##
#———————————————————————————————————————— project_dir(id)

#   where the site's Django project is: $sites/ID, or /home/ID on a
#   server that still has the old layout

project_dir(){
  if [[ -f $sites/$1/manage.py ]]; then printf '%s\n' "$sites/$1"
  elif [[ -f /home/$1/manage.py ]]; then printf '%s\n' "/home/$1"
  fi
}
##
#———————————————————————————————————————— remove_rsync_entry(id)

#   drops the [id] block from rsyncd.conf, however long it is, and the
#   id's line from rsyncd.scrt

remove_rsync_entry(){
  local id=$1
  local tmp
  tmp=$(mktemp)

  awk -v section="[$id]" '
    /^\[/ { skip = ($0 == section) }
    !skip
  ' /etc/rsyncd.conf > "$tmp" && cat "$tmp" > /etc/rsyncd.conf
  rm -f "$tmp"

  sed -i "/^$id:/d" /etc/rsyncd.scrt
}
##
#———————————————————————————————————————— drop_database(id)

drop_database(){
  local id=$1
  local role="${id}user"

  sudo -u postgres psql -q -c "DROP DATABASE IF EXISTS ${id}db WITH (FORCE);" > /dev/null 2>&1

  if [[ $(sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname = '$role'") == 1 ]]; then
    sudo -u postgres psql -q > /dev/null 2>&1 <<EOF
REASSIGN OWNED BY $role TO postgres;
DROP OWNED BY $role;
DROP ROLE $role;
EOF
  fi
}
##
#———————————————————————————————————————— say(text)

say(){ printf '  %s\n' "$*"; }
fail(){ printf '\n  %s⚠️  %s%s\n\n' "$bold" "$*" "$normal" >&2; }
##

#:::::::::::::::::::::::::::::::::::::::: fin

