#!/bin/sh
printf '\033c\033]0;%s\a' koi_proj
base_path="$(dirname "$(realpath "$0")")"
"$base_path/koi_proj.x86_64" "$@"
