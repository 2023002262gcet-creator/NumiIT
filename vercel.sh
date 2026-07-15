#!/bin/sh
set -e

git clone https://github.com/flutter/flutter.git --depth 1

export PATH="$PWD/flutter/bin:$PATH"

flutter config --enable-web

flutter pub get

flutter build web \
  --release \
  --dart-define=NUMIIT_API_BASE_URL=$NUMIIT_API_BASE_URL