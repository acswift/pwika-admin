#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: reset-password.sh

#   gives a site new sync and Pwika Cloud passwords and emails them to
#   the client — the way to answer "what's my password?", since the
#   server keeps no readable copy of the Cloud password
#
#     bash /opt/pwika-admin/reset-password.sh en.pwika.com EN
#
#   EN or FR is the language of the email; it goes to the address of
#   the site's Cloud user (the one named after the site's ID)

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

#:::::::::::::::::::::::::::::::::::::::: functionality

main(){
  [[ $EUID == 0 ]] || { fail "run as root"; exit 1; }
  local url=${1,,} lang=${2^^}
  if [[ -z $url || ( $lang != EN && $lang != FR ) ]]; then
    fail "usage: bash reset-password.sh URL EN|FR"
    exit 1
  fi

  source "$venv/bin/activate"

  local id sync_pw admin_pw first email
  id=$(find_site_id "$url")
  site_exists "$id" || { fail "$url: /home/$id doesn't exist"; exit 1; }
  cd "/home/$id" || exit 1

  IFS=$'\t' read -r first email < <(cloud_user_details "$id")
  if [[ $email != *@* ]]; then
    fail "the Cloud user $id has no email address — set one in Pwika Cloud first"
    exit 1
  fi

  sync_pw=$(new_password)
  admin_pw=$(new_password)

  set_linux_user "$id" "$sync_pw"
  set_rsync_entry "$id" "$sync_pw"
  systemctl restart rsync
  SITE_ID=$id ADMIN_PW=$admin_pw ./manage.py shell < "$repo/required/site_setup.py" > /dev/null 2>&1
  say "new passwords set for $id"

  if LANGUAGE=$lang URL=$url SITE_ID=$id SYNC_PW=$sync_pw ADMIN_PW=$admin_pw \
     FIRST_NAME=$first EMAIL=$email REPLY_TO=$reply_to python "$repo/email/send_signup.py"; then
    say "emailed to $email"
  else
    fail "the email didn't go out — send these by hand"
  fi

  printf '\n  sync password:  %s\n  cloud password: %s\n\n' "$sync_pw" "$admin_pw"
}
##

#:::::::::::::::::::::::::::::::::::::::: sub-functions

#———————————————————————————————————————— cloud_user_details(id)

#   prints the first name and email of the Cloud user named after the
#   site, separated by a tab (a first name can have spaces in it)

cloud_user_details(){
  ./manage.py shell -c "
from django.contrib.auth.models import User
u = User.objects.filter(username='$1').first()
print((u.first_name or '-') + chr(9) + (u.email or '-') if u else '-' + chr(9) + '-')
" 2> /dev/null | tail -n 1
}
##

main "$@"

#:::::::::::::::::::::::::::::::::::::::: fin

