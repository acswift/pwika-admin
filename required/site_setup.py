
# vim: set foldmethod=marker fmr=\#—,\#\# :

#:::::::::::::::::::::::::::::::::::::::: site_setup.py

#   run by create.sh and reset-password.sh inside a site:
#     ./manage.py shell < site_setup.py
#   values come from environment variables, never pasted into this file,
#   so a name like O'Brien is only ever data

import os

from django.contrib.auth.models import User
from django.contrib.sessions.models import Session
from svija.models import Robots, Settings

env = os.environ
site_id = env['SITE_ID']

#:::::::::::::::::::::::::::::::::::::::: functionality

#—————————————————————————————————————————— the client's Pwika Cloud user

#   created, or updated if it already exists (a site moved from another
#   server brings its users along in the JSON)

user, _ = User.objects.get_or_create(username=site_id)
user.set_password(env['ADMIN_PW'])
if 'EMAIL' in env:
  user.email = env['EMAIL']
  user.first_name = env['FIRST_NAME']
  user.last_name = env['LAST_NAME']
user.is_active = True
user.is_staff = True
user.is_superuser = True
user.save()
##
#—————————————————————————————————————————— no shared support account

#   support had the same password on every site: root on the server can
#   set a password for any user instead (./manage.py changepassword ID)

User.objects.filter(username='support').delete()
##
#—————————————————————————————————————————— no inherited logins

#   sessions copied in with the JSON would be valid logins on the new site

Session.objects.all().delete()
##
#—————————————————————————————————————————— site settings

if 'URL' in env:
  settings = Settings.objects.filter(enabled=True).first()
  settings.url = env['URL']
  settings.mail_srv = env['MAIL_SERVER']
  robot = Robots.objects.filter(name__icontains='google').first()
  if robot:
    settings.robots = robot
  settings.save()
##

#:::::::::::::::::::::::::::::::::::::::: fin

