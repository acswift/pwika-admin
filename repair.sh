#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: repair.sh

#   puts back the owners and permissions of a site's files, for when
#   a user can't sync anymore; a site still in the old layout (all in
#   /home/ID) is moved first
#
#     bash /opt/pwika-admin/repair.sh en.pwika.com

# run it with bash: sourced, its cd and exit would land in your own shell
[[ ${BASH_SOURCE[0]} == "$0" ]] || {
  echo "run it with bash, not source" >&2
  return 1
}

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

#:::::::::::::::::::::::::::::::::::::::: functionality

main(){
  [[ $EUID == 0 ]] || { fail "run as root"; exit 1; }
  (( $# )) || { fail "usage: bash repair.sh URL [URL…]"; exit 1; }

  local url id
  for url in "$@"; do
    id=$(find_site_id "$url")
    if ! site_exists "$id"; then
      fail "$url: no site $id in $sites or /home"
      continue
    fi
    move_to_sites "$id"
    fix_permissions "$id"
    say "$url repaired"
  done
  systemctl reload nginx
  touch /etc/uwsgi/sites/*.ini         # uWSGI restarts each site in its new folder
}
##

main "$@"

#:::::::::::::::::::::::::::::::::::::::: fin

