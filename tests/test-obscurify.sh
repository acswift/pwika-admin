#!/usr/bin/env bash

# vim: set foldmethod=marker fmr=#——,## :

#:::::::::::::::::::::::::::::::::::::::: test-obscurify.sh

#   scrambles addresses with send_signup.py (Python) and unscrambles them
#   with descurify() from tests/obscurify.js — the same code pwika.com's
#   email page uses — so a link made by the server opens on pwika.com
#   needs node: bash tests/test-obscurify.sh

cd "$(dirname "$0")/.." || exit 1

#:::::::::::::::::::::::::::::::::::::::: functionality

python3 - <<'PY' | node -e '
  const fs = require("fs")
  eval(fs.readFileSync("tests/obscurify.js", "utf8"))
  let failures = 0
  for (const line of fs.readFileSync(0, "utf8").trim().split("\n")) {
    let [original, scrambled] = line.split("\t")
    const old = original.endsWith(" (old link)")
    if (old) original = original.replace(" (old link)", "")
    const back = descurify(scrambled)
    // a bare % in a link can be read as a URL escape and garble the address
    const ok = back === original && (old || !scrambled.includes("%"))
    if (!ok) failures++
    console.log((ok ? "  ok    " : "  FAIL  ") + original + (old ? " (old link)" : "") + (ok ? "" : "  →  " + back))
  }
  console.log(failures ? "\n  " + failures + " failed" : "\n  all passed")
  process.exit(failures ? 1 : 0)
'
import sys
sys.path.insert(0, ".")
from send_signup import obscurify
addresses = ['confclient@example.com', 'unsbfirst.last@example.com', 'confc.lient+pwika@example.fr',
             'confexampleid@example.net', 'unsbinfo@example.co.uk', 'confa.b.c.d-e@my-example.co.uk']
for address in addresses:
  for _ in range(20):
    print(address + '\t' + obscurify(address))

# links sent before the fix replaced only the first % — they must still work
for address in addresses:
  old = obscurify(address).replace('_', '%').replace('%', '_', 1)
  print(address + ' (old link)\t' + old)
PY

#:::::::::::::::::::::::::::::::::::::::: fin

