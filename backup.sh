#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: backup.sh

#   saves the database of every site on this server as JSON, in
#   /opt/backups/[date]-[Pwika Cloud version]/[ID].json
#
#     bash /opt/pwika-admin/backup.sh
#
#   on the way, it deletes each site's old shared "support" user, and it
#   leaves login sessions out of the backup: a site rebuilt from it
#   must not inherit anyone's login

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

#:::::::::::::::::::::::::::::::::::::::: functionality

main(){
  [[ $EUID == 0 ]] || { fail "run as root"; exit 1; }
  # shellcheck source=/dev/null
  source "$venv/bin/activate"

  local folder id count=0
  folder="/opt/backups/$(date +%y%m%d)-$(cloud_version)"
  mkdir -p "$folder"
  printf '\n  %s%s%s\n\n' "$bold" "$folder" "$normal"

  for id in $(all_sites); do
    if back_up_site "$id" "$folder"; then
      say "$id saved"
      count=$((count + 1))
    else
      fail "$id: backup failed"
    fi
  done

  chmod 700 "$folder"
  printf '\n  %d site(s) saved\n\n' "$count"
}
##

#:::::::::::::::::::::::::::::::::::::::: main functions

#———————————————————————————————————————— back_up_site(id folder)

back_up_site(){
  local id=$1 folder=$2
  cd "$(project_dir "$id")" || return 1

  ./manage.py shell -c "from django.contrib.auth.models import User; User.objects.filter(username='support').delete()" > /dev/null 2>&1

  ./manage.py dumpdata --exclude sessions --indent 2 > "$folder/$id.json" 2> /dev/null
}
##

#:::::::::::::::::::::::::::::::::::::::: sub-functions

#———————————————————————————————————————— all_sites

#   every site, in $sites or (old layout) in /home

all_sites(){
  local dir
  for dir in "$sites"/*/ /home/*/; do
    [[ -f $dir/manage.py ]] && basename "$dir"
  done | sort -u
}
##
#———————————————————————————————————————— cloud_version

cloud_version(){
  pip show django-svija 2> /dev/null | awk '/^Version:/ { print $2 }'
}
##

main "$@"

#:::::::::::::::::::::::::::::::::::::::: fin

