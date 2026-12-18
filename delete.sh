#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: delete.sh

#   deletes sites and everything that belongs to them: files, database,
#   sync user, nginx and uWSGI configuration, rsync entry, certificate
#
#     bash /opt/pwika-admin/delete.sh en.pwika.com fr.pwika.com
#
#   take a backup first (backup.sh): nothing here can be undone

# run it with bash: sourced, its cd and exit would land in your own shell
[[ ${BASH_SOURCE[0]} == "$0" ]] || {
  echo "run it with bash, not source" >&2
  return 1
}

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

#:::::::::::::::::::::::::::::::::::::::: functionality

main(){
  [[ $EUID == 0 ]] || { fail "run as root"; exit 1; }
  (( $# )) || { fail "usage: bash delete.sh URL [URL…]"; exit 1; }

  list_sites "$@"
  confirm || exit 1

  local url id
  for url in "$@"; do
    id=$(find_site_id "$url")
    teardown_site "$id" "$url"
    say "$url deleted"
  done

  systemctl restart rsync
  printf '\n'
}
##

#:::::::::::::::::::::::::::::::::::::::: sub-functions

#———————————————————————————————————————— list_sites(urls...)

list_sites(){
  local url id
  printf '\n  %sto delete:%s\n\n' "$bold" "$normal"
  for url in "$@"; do
    id=$(find_site_id "$url")
    if site_exists "$id"; then
      say "$url  →  $sites/$id"
    else
      say "$url  →  $sites/$id is missing: leftovers only"
    fi
  done
}
##
#———————————————————————————————————————— confirm

confirm(){
  local answer
  printf '\n  delete these sites for good (y/n)? '
  read -r -n1 answer
  printf '\n'
  [[ $answer == y ]]
}
##

main "$@"

#:::::::::::::::::::::::::::::::::::::::: fin

