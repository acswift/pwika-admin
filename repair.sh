#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: repair.sh

#   puts back the owners and permissions of a site's files, for when
#   a user can't sync anymore
#
#     bash /opt/pwika-admin/repair.sh en.pwika.com

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

#:::::::::::::::::::::::::::::::::::::::: functionality

main(){
  [[ $EUID == 0 ]] || { fail "run as root"; exit 1; }
  (( $# )) || { fail "usage: bash repair.sh URL [URL…]"; exit 1; }

  local url id
  for url in "$@"; do
    id=$(find_site_id "$url")
    if ! site_exists "$id"; then
      fail "$url: /home/$id doesn't exist"
      continue
    fi
    fix_permissions "$id"
    say "$url repaired"
  done
}
##

main "$@"

#:::::::::::::::::::::::::::::::::::::::: fin

