#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: test-site-id.sh

#   checks site_id() in lib.sh against the table in the README
#   run from anywhere: bash tests/test-site-id.sh

source "$(dirname "$0")/../lib.sh"

failures=0

#:::::::::::::::::::::::::::::::::::::::: functionality

#   bash needs a function defined before it is called, so the calls sit
#   in main(), which the last line of the file runs

main(){
  expect victoriaskov.com                  victoriaskov
  expect www.victoriaskov.com              victoriaskov
  expect pwika.com                         pwika
  expect en.pwika.com                      pwikaen
  expect fr.pwika.com                      pwikafr
  expect amen.svija.site                   amen
  expect abc.svija.site                    pwikaabc
  expect trail2lhers.svija.site            trail2lhers
  expect photo-club-de-bierne.svija.site   photoclubdebierne
  expect artprintech.svija.live            artprintech
  expect 2024design.svija.site             pwika2024design
  expect shop.example.com                  shopexample
  expect example.co.uk                     example
  expect Denis-Design.COM                  denisdesign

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

