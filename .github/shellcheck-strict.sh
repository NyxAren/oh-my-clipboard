#!/bin/sh
# actionlint 預設會把 SC2154（變數沒賦值）排除，這裡從排除清單拿掉，才抓得到漏掉或打錯的 shell 變數。
n=$#; while [ "$n" -gt 0 ]; do a=$1; shift; case $a in *SC2154*) a=$(printf %s "$a" | sed -e 's/SC2154,//' -e 's/,SC2154//' -e 's/^SC2154$//');; esac; set -- "$@" "$a"; n=$((n - 1)); done
exec shellcheck "$@"
