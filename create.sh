#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: create.sh

#   creates Pwika sites, one per line of a tab-separated file — the six
#   columns copied from the "pwika clients" sheet, plus an optional 7th:
#
#     langue  url  first name  last name  email  time zone  [source]
#
#   langue (EN or FR) picks the default site from the pwika-sites repo;
#   source is a SYNC folder in /opt instead, for a site moved from
#   another server — it must hold exactly one JSON file
#
#     bash /opt/pwika-admin/create.sh sites.tsv
#     bash /opt/pwika-admin/create.sh --replace sites.tsv
#
#   a site that already exists is left alone, unless --replace is given:
#   then it is deleted and built again (its pages and database are lost)

# run it with bash: sourced, its cd and exit would land in your own shell
[[ ${BASH_SOURCE[0]} == "$0" ]] || {
  echo "run it with bash, not source" >&2
  return 1
}

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

replace=no
sites_file=''
log=/opt/logs/create.log
summary=()

#:::::::::::::::::::::::::::::::::::::::: functionality

#   bash needs a function defined before it is called, so the calls sit
#   in main(), which the last line of the file runs

main(){
  read_arguments "$@" || exit 1
  check_requirements || exit 1
  # shellcheck source=/dev/null
  source "$venv/bin/activate"

  printf '\n  log: %s\n' "$log"

  local line lang url first last email tz source
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line//$'\r'/}
    [[ -z ${line//[[:space:]]/} || $line == \#* ]] && continue

    # tabs are "whitespace" to read, so two tabs in a row (an empty
    # cell) would be squeezed into one: swap them for a character that
    # isn't, then split on that
    IFS=$'\x1f' read -r lang url first last email tz source <<< "${line//$'\t'/$'\x1f'}"

    create_site "$lang" "$url" "$first" "$last" "$email" "$tz" "$source"
    cd /opt || exit 1
  done < "$sites_file"

  systemctl restart rsync
  print_summary
}
##

#:::::::::::::::::::::::::::::::::::::::: main functions

#———————————————————————————————————————— create_site(lang url first last email tz source)

create_site(){
  local lang=${1^^} url=${2,,} first=$3 last=$4 email=$5 tz=$6 source=$7
  local id src pw db_pw sent=$email

  printf '\n  %s%s%s\n' "$bold" "$url" "$normal"

  check_line "$lang" "$url" "$first" "$email" "$tz" || return 1

  id=$(usable_id "$(site_id "$url")")
  say "login ID & home folder: $id"

  if ! dns_ready "$url"; then
    fail "$url: DNS isn't ready on every nameserver — try again in a few minutes"
    return 1
  fi
  say "DNS A record confirmed"

  if site_exists "$id"; then
    if [[ $replace != yes ]]; then
      fail "$url: $sites/$id already exists — use --replace to rebuild it"
      return 1
    fi
    say "replacing the existing site"
  fi
  teardown_site "$id" "$url" >> "$log" 2>&1

  src=$(source_folder "$lang" "$source") || return 1
  say "source files: $src"

  pw=$(new_password)                     # one password for sync and Cloud
  db_pw=$(new_password)

  step ┌ "Django project"      start_project "$id" "$url" "$tz" "$db_pw"  || return 1
  step ├ "SYNC folder"         copy_sync "$src" "$url"                    || return 1
  step ├ "database"            create_database                            || return 1
  step ├ "site data"           load_data                                  || return 1
  step ├ "sync user"           set_linux_user "$id" "$pw"                 || return 1
  step ├ "permissions"         fix_permissions "$id"                      || return 1
  step ├ "Pwika Cloud user"    set_up_cloud "$id" "$url" "$pw" "$first" "$last" "$email" || return 1
  step ├ "rsync daemon"        set_rsync_entry "$id" "$pw"                || return 1
  step ├ "nginx & uWSGI"       serve_site "$id"                           || return 1
  step ├ "https"               enable_https "$url"                        || return 1
  step └ "signup email"        send_email "$lang" "$url" "$id" "$pw" "$first" "$email" || sent="not sent: use reset-password.sh"

  summary+=("$url"$'\t'"$id"$'\t'"$sent")
}
##
#———————————————————————————————————————— start_project(id url tz db_pw)

#   a new Django project, plus the files in required/ with their
#   placeholders (word*) filled in

start_project(){
  local id=$1 url=$2 tz=$3 db_pw=$4

  mkdir -p "$sites/$id/cache"
  cd "$sites/$id" || return 1
  django-admin startproject "$id" "$sites/$id" || return 1

  cp "$repo"/required/{nginx_config,uwsgi_config.ini,settings.py,urls.py,postgres.sql,contentTypes.py} .
  sed -i "s/url\*/$url/g; s/ubuntu_user\*/$id/g; s/folder\*/$id/g; s|time_zone\*|$tz|g; s/django_pw\*/$db_pw/g; s/django_proj\*/$id/g" \
    nginx_config uwsgi_config.ini settings.py urls.py postgres.sql contentTypes.py

  cat settings.py >> "$id/settings.py" && rm settings.py
  cat urls.py >> "$id/urls.py" && rm urls.py
}
##
#———————————————————————————————————————— copy_sync(src url)

#   SYNC is the live folder, alone in /home/ID where the sync user can see
#   it, and linked from the project; RESET, a copy to start over from,
#   stays with the project

copy_sync(){
  local src=$1 url=$2 id
  id=$(basename "$PWD")
  mkdir -p "/home/$id"
  cp -R "$src" "/home/$id/SYNC" && cp -R "$src" ./RESET || return 1
  ln -sfn "/home/$id/SYNC" ./SYNC
  echo -n "Site Creator" > SYNC/.last            # works around a bug in Sync
  echo -n "$url" > SYNC/SYSTEM/Synchronization/URL.txt
}
##
#———————————————————————————————————————— create_database

create_database(){
  sudo -u postgres psql -v ON_ERROR_STOP=1 -q -f postgres.sql && rm postgres.sql
}
##
#———————————————————————————————————————— load_data

#   the JSON brings its own content types, so Django's are emptied first
#   --ignorenonexistent: an export from an older Pwika Cloud can contain
#   models or fields that no longer exist (Control, before 2.4.0)

load_data(){
  ./manage.py migrate --run-syncdb                    || return 1
  python contentTypes.py && rm contentTypes.py        || return 1
  ./manage.py loaddata --ignorenonexistent SYNC/*.json && rm -f SYNC/*.json || return 1
  ./manage.py collectstatic --noinput
}
##
#———————————————————————————————————————— set_up_cloud(id url pw first last email)

#   the values travel as environment variables (see required/site_setup.py)

set_up_cloud(){
  SITE_ID=$1 URL=$2 ADMIN_PW=$3 FIRST_NAME=$4 LAST_NAME=$5 EMAIL=$6 MAIL_SERVER=$(hostname -f) \
    ./manage.py shell < "$repo/required/site_setup.py"
}
##
#———————————————————————————————————————— serve_site(id)

#   the sync user must exist before uWSGI starts the site as that user

serve_site(){
  local id=$1
  mv nginx_config "/etc/nginx/sites-available/$id"
  ln -sf "/etc/nginx/sites-available/$id" /etc/nginx/sites-enabled/
  mv uwsgi_config.ini "/etc/uwsgi/sites/$id.ini"
  nginx -t && systemctl reload nginx
}
##
#———————————————————————————————————————— enable_https(url)

enable_https(){
  certbot --nginx -d "$1" --non-interactive --redirect
}
##
#———————————————————————————————————————— send_email(lang url id pw first email)

send_email(){
  LANGUAGE=$1 URL=$2 SITE_ID=$3 PASSWORD=$4 FIRST_NAME=$5 EMAIL=$6 REPLY_TO=$reply_to \
    python "$repo/send_signup.py"
}
##

#:::::::::::::::::::::::::::::::::::::::: sub-functions

#———————————————————————————————————————— read_arguments(...)

read_arguments(){
  for arg in "$@"; do
    case $arg in
      --replace) replace=yes ;;
      *)         sites_file=$arg ;;
    esac
  done

  if [[ ! -s $sites_file ]]; then
    fail "usage: bash create.sh [--replace] sites.tsv"
    return 1
  fi
  sites_file=$(realpath "$sites_file")
}
##
#———————————————————————————————————————— check_requirements

check_requirements(){
  local tool missing=()
  [[ $EUID == 0 ]] || { fail "run as root"; return 1; }
  for tool in dig certbot git psql nginx; do
    command -v "$tool" > /dev/null || missing+=("$tool")
  done
  if (( ${#missing[@]} )); then
    fail "missing: ${missing[*]} (dig is in the bind9-dnsutils package)"
    return 1
  fi
  mkdir -p /opt/logs
}
##
#———————————————————————————————————————— check_line(lang url first email tz)

check_line(){
  local problems=()
  [[ $1 == EN || $1 == FR ]]          || problems+=("langue must be EN or FR, not '$1'")
  [[ $2 == *.* && $2 != *' '* ]]      || problems+=("'$2' is not a URL")
  [[ -n $3 ]]                         || problems+=("first name is empty")
  [[ $4 == ?*@?*.?* ]]                || problems+=("'$4' is not an email address")
  [[ -f /usr/share/zoneinfo/$5 ]]     || problems+=("'$5' is not a time zone")

  if (( ${#problems[@]} )); then
    local list
    printf -v list '; %s' "${problems[@]}"
    fail "$2: ${list:2}"
    return 1
  fi
}
##
#———————————————————————————————————————— source_folder(lang source)

#   the default sites come straight from GitHub, cloned once and then
#   brought up to date

source_folder(){
  local lang=$1 source=$2 folder jsons

  if [[ -n $source ]]; then
    folder="/opt/$source"
  else
    if [[ -d /opt/pwika-sites/.git ]]; then
      git -C /opt/pwika-sites pull -q --ff-only >> "$log" 2>&1
    else
      git clone -q --depth 1 https://github.com/acswift/pwika-sites.git /opt/pwika-sites >> "$log" 2>&1
    fi
    folder="/opt/pwika-sites/${lang,,}-source/SYNC"
  fi

  shopt -s nullglob
  jsons=("$folder"/*.json)
  shopt -u nullglob

  if [[ ! -d $folder ]] || (( ${#jsons[@]} != 1 )); then
    fail "$folder must exist and hold exactly one JSON file"
    return 1
  fi
  printf '%s\n' "$folder"
}
##
#———————————————————————————————————————— step(corner name command...)

#   runs one step, its output going to the log; stops the site on failure
#   corner is ┌ for the first step, └ for the last, ├ for the others

step(){
  local corner=$1 name=$2; shift 2
  printf '  %s── %s' "$corner" "$name"
  printf '\n\n===== %s · %s\n' "$(date '+%F %T')" "$name" >> "$log"

  if "$@" >> "$log" 2>&1; then
    printf ' ✓\n'
  else
    printf ' ✗\n'
    fail "$name failed — the end of $log says why"
    tail -n 8 "$log" | sed 's/^/      /'
    return 1
  fi
}
##
#———————————————————————————————————————— print_summary

#   the passwords appear here and in the signup email, nowhere else

print_summary(){
  if (( ${#summary[@]} == 0 )); then
    printf '\n  no site created\n\n'
    return
  fi

  printf '\n  %s%d site(s) created%s\n\n' "$bold" "${#summary[@]}" "$normal"
  printf '  %s\n' "url"$'\t'"ID"$'\t'"login emailed to" "${summary[@]}" | column -t -s $'\t'
  printf '\n'
}
##

main "$@"

#:::::::::::::::::::::::::::::::::::::::: fin

