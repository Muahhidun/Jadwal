#!/bin/zsh
# Баннер Google Play 1024×500: рендер вариантов a/b/c из banner.html в папку $1
D=${0:A:h}; mkdir -p $1
for v in a b c; do "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --allow-file-access-from-files --user-data-dir=$1/.chrome --hide-scrollbars --window-size=1024,500 --virtual-time-budget=4000 --screenshot=$1/$v.png "file://$D/banner.html#$v" 2>/dev/null & P=$!; for i in {1..40}; do [[ -s $1/$v.png ]] && break; sleep .5; done; sleep 1; kill $P 2>/dev/null; wait $P 2>/dev/null; done; rm -rf $1/.chrome
