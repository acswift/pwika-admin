#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: test-site-id.sh

#   checks site_id() in lib.sh against the table in docs/ids-and-passwords.md
#   run from anywhere: bash tests/test-site-id.sh

source "$(dirname "$0")/../lib.sh"

failures=0

#:::::::::::::::::::::::::::::::::::::::: functionality

#   bash needs a function defined before it is called, so the calls sit
#   in main(), which the last line of the file runs

main(){
  expect example.com                       example
  expect www.example.com                   example
  expect pwika.com                         pwika
  expect en.pwika.com                      pwikaen
  expect fr.pwika.com                      pwikafr
  expect cafe.svija.site                   cafe
  expect abc.svija.site                    pwikaabc
  expect example2site.svija.site           example2site
  expect my-example-site.svija.site        myexamplesite
  expect example.svija.live                example
  expect 2024example.svija.site            pwika2024example
  expect shop.example.com                  shopexample
  expect example.co.uk                     example
  expect My-Example.COM                    myexample

  summary
}

#:::::::::::::::::::::::::::::::::::::::: sub-functions

#———————————————————————————————————————— expect(url, id)

expect(){
  local got
  got=$(site_id "$1")
  if [[ $got == "$2" ]]; then
    printf '  ok    %-34s → %s\n' "$1" "$got"
  else
    printf '  FAIL  %-34s → %s (expected %s)\n' "$1" "$got" "$2"
    failures=$((failures + 1))
  fi
}
##
#———————————————————————————————————————— summary

summary(){
  if (( failures == 0 )); then
    printf '\n  all passed\n'
  else
    printf '\n  %d failed\n' "$failures"
    exit 1
  fi
}
##

main "$@"

#:::::::::::::::::::::::::::::::::::::::: fin

