
#————————————————————————————————————————

# Django 6.1 replaced the EMAIL_* settings with MAILERS, and its startproject
# template defines MAILERS (console backend), so this replaces it: send via
# the local mail server. Older Djangos ignore MAILERS, and their defaults are
# already smtp on localhost:25.

MAILERS = {
    'default': {
        'BACKEND': 'django.core.mail.backends.smtp.EmailBackend',
        'OPTIONS': {'host': 'localhost', 'port': 25},
    },
}

import os
TEMPLATES[0]['DIRS']  =  [os.path.join(BASE_DIR, 'templates')]
STATIC_ROOT = os.path.join(BASE_DIR, 'static/')
INSTALLED_APPS.insert(0, 'svija')
INSTALLED_APPS.insert(0, 'ckeditor')
MIDDLEWARE.insert(0, 'django.middleware.locale.LocaleMiddleware')

DATABASES = { 
    'default': {
        'ENGINE'  : 'django.db.backends.postgresql',
        'NAME'    : 'django_proj*db',
        'USER'    : 'django_proj*user',
        'PASSWORD': 'django_pw*',
        'HOST'    : 'localhost',
        'PORT'    : '', 
    }   
}

CACHES = {
    'default': {
        'BACKEND' : 'django.core.cache.backends.filebased.FileBasedCache',
#       'LOCATION': '/srv/pwika/django_proj*/cache',
        'LOCATION': os.path.join(BASE_DIR, 'cache') 
    }
}

X_FRAME_OPTIONS = 'SAMEORIGIN'
APPEND_SLASH = False

TIME_ZONE = 'time_zone*'
ALLOWED_HOSTS = ['url*',]

DEBUG = False
