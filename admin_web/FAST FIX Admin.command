#!/bin/zsh
set -e
cd "${0:A:h}"
if [[ ! -f build/web/index.html ]]; then
  export PATH="$HOME/development/flutter/bin:$PATH"
  flutter build web --release --no-web-resources-cdn
fi
python3 serve.py
