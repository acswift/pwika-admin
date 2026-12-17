#!/usr/bin/env bash

# Checks that teardown_site() in lib.sh refuses an ID that could delete more
# than one site. Nothing is really deleted: every command it uses is replaced.
# Run from anywhere: bash tests/test-teardown.sh

# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

failures=0

main() {
  expect refused ''
  expect refused '/'
  expect refused '.'
  expect refused '..'
  expect refused '*'
  expect refused 'example/..'
  expect refused 'two words'
  expect refused '-rf'
  expect deleted example
  expect deleted pwika2024example

  if ((failures)); then
    printf '\n  %d failed\n' "$failures"
    exit 1
  fi
  printf '\n  all passed\n'
}

# expect RESULT ID
expect() {
  local got=refused
  if (
    replace_commands
    teardown_site "$2" example.com
  ) 2>&1 | grep -q '^rm '; then
    got=deleted
  fi

  if [[ $got == "$1" ]]; then
    printf "  ok    '%s' → %s\n" "$2" "$got"
  else
    printf "  FAIL  '%s' → %s (expected %s)\n" "$2" "$got" "$1"
    failures=$((failures + 1))
  fi
}

# Replaces everything that could change the computer with a harmless function.
# shellcheck disable=SC2329 # they're called by teardown_site
replace_commands() {
  rm() { echo "rm $*"; }
  id() { return 1; }
  getent() { return 1; }
  sleep() { :; }
  userdel() { :; }
  groupdel() { :; }
  certbot() { :; }
  nginx() { return 1; }
  systemctl() { :; }
  stop_processes() { :; }
  remove_rsync_entry() { :; }
  drop_database() { :; }
}

main "$@"
