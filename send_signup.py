#!/usr/bin/env python3

# vim: set foldmethod=marker fmr=\#—,\#\# :

#:::::::::::::::::::::::::::::::::::::::: send_signup.py

#   sends the new-account email, in English or French, through the
#   server's own mail (Postfix on localhost signs it with DKIM)
#
#   run by create.sh and reset-password.sh with environment variables:
#     LANGUAGE   EN or FR
#     URL        en.pwika.com
#     SITE_ID    pwikaen
#     SYNC_PW    password for Pwika Sync (Mac) and WinSCP (PC)
#     ADMIN_PW   password for Pwika Cloud
#     FIRST_NAME, EMAIL
#     REPLY_TO   where the client's answers go
#
#   python3 send_signup.py --print   shows the email instead of sending it

import html
import os
import random
import smtplib
import socket
import sys
import urllib.parse
from email.message import EmailMessage
from pathlib import Path

templates = Path(__file__).resolve().parent / 'templates'

subjects = {
  'EN': '{url} has been created',
  'FR': '{url} a été créé',
}

link_bases = {
  'EN': 'https://pwika.com/email?',
  'FR': 'https://pwika.com/fr/email?',
}

#:::::::::::::::::::::::::::::::::::::::: functionality

#   the calls are in main(), run by the last lines of the file:
#   Python, like bash, needs a function defined before it is called

def main():
  env = os.environ
  language = env['LANGUAGE'].upper()
  message = build_message(language, env)

  if '--print' in sys.argv:
    print(message)
    return

  with smtplib.SMTP('localhost', 25) as smtp:
    smtp.send_message(message)
##

#:::::::::::::::::::::::::::::::::::::::: main functions

#———————————————————————————————————————— build_message(language, env)

def build_message(language, env):
  values = {
    'first_name': env['FIRST_NAME'],
    'url': env['URL'],
    'site_id': env['SITE_ID'],
    'sync_pw': env['SYNC_PW'],
    'admin_pw': env['ADMIN_PW'],
    'verify_link': link_bases[language] + obscurify('conf' + env['EMAIL']),
    'unsubscribe_link': link_bases[language] + obscurify('unsb' + env['EMAIL']),
  }

  name = 'signup-' + language.lower()
  text = fill((templates / (name + '.txt')).read_text(), values, escape=False)
  page = fill((templates / (name + '.html')).read_text(), values, escape=True)

  message = EmailMessage()
  message['Subject'] = subjects[language].format(url=env['URL'])
  message['From'] = 'Pwika <noreply@' + mail_name() + '>'
  message['To'] = env['EMAIL']
  if env.get('REPLY_TO'):
    message['Reply-To'] = env['REPLY_TO']

  message.set_content(text)
  message.add_alternative(page, subtype='html')
  return message
##
#———————————————————————————————————————— obscurify(text)

#   scrambles the address in the VERIFY and unsubscribe links, exactly
#   like obscurify.js, so pwika.com's email-verification.js can read it
#   — this only hides the address from casual eyes, it is not encryption

def obscurify(text):
  result = text[::-1]
  result = ''.join(chr(ord(c) + 1) for c in result)
  result = urllib.parse.quote(result, safe="-_.!~*'()")

  scrambled = random_character()
  for c in result:
    scrambled += c + random_character()

  return scrambled.replace('%', '_')
##

#:::::::::::::::::::::::::::::::::::::::: sub-functions

#———————————————————————————————————————— fill(template, values, escape)

def fill(template, values, escape):
  for key, value in values.items():
    if escape:
      value = html.escape(value)
    template = template.replace('{{' + key + '}}', value)
  return template
##
#———————————————————————————————————————— mail_name

#   the name Postfix sends as, which is also the name DKIM signs for

def mail_name():
  path = Path('/etc/mailname')
  if path.exists():
    return path.read_text().strip()
  return socket.getfqdn()
##
#———————————————————————————————————————— random_character

def random_character():
  return random.choice('abcdefghijklmnopqrstuvwxyz0123456789')
##

if __name__ == '__main__':
  main()

#:::::::::::::::::::::::::::::::::::::::: fin

