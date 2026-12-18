#!/usr/bin/env bash

# updates Pwika Cloud, then brings every site on this server up to date:
# database migrations, static files, and a restart
#
#   bash /opt/pwika-admin/update.sh
#
# Pwika Cloud is updated the way install.sh installed it: an editable clone
# (CLOUD=maintain) is pulled, otherwise the main branch is installed again;
# the details go to /opt/logs/update.log

# run it with bash: sourced, its cd and exit would land in your own shell
[[ ${BASH_SOURCE[0]} == "$0" ]] || {
  echo "run it with bash, not source" >&2
  return 1
}

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

log=/opt/logs/update.log

main() {
  [[ $EUID == 0 ]] || {
    fail "run as root"
    exit 1
  }
  # shellcheck source=/dev/null
  source "$venv/bin/activate"
  mkdir -p "$(dirname "$log")"
  printf '\n\n===== %s\n' "$(date '+%F %T')" >> "$log"

  local before id updated=0 failed=0
  before=$(cloud_version)
  if ! update_cloud >> "$log" 2>&1; then
    fail "Pwika Cloud could not be updated (see $log)"
    exit 1
  fi
  printf '\n  %sPwika Cloud %s → %s%s\n\n' "$bold" "$before" "$(cloud_version)" "$normal"

  for id in $(all_sites); do
    if update_site "$id" >> "$log" 2>&1; then
      say "$id updated"
      updated=$((updated + 1))
    else
      fail "$id: update failed (see $log)"
      failed=$((failed + 1))
    fi
  done

  printf '\n  %d site(s) updated, %d failed\n\n' "$updated" "$failed"
  ((failed == 0))
}

# pulls the editable clone, or installs the main branch again
update_cloud() {
  local clone
  clone=$(pip show django-svija 2> /dev/null | awk -F': ' '/^Editable project location:/ { print $2 }')

  if [[ -n $clone ]]; then
    git -C "$clone" pull --ff-only
    pip install -e "$clone"
  else
    pip install --upgrade "django-svija @ git+https://github.com/acswift/pwika-cloud.git@main"
  fi
}

# runs the site's new migrations, copies its static files, and restarts it
update_site() {
  local id=$1
  printf '\n----- %s\n' "$id"
  cd "$(project_dir "$id")" || return 1
  ./manage.py migrate --noinput || return 1
  ./manage.py collectstatic --noinput || return 1
  touch "/etc/uwsgi/sites/$id.ini"
}

main "$@"
