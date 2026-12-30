#!/bin/sh
# Print what the program is made from: the commit, such as "1d26041", or "1d26041 changed" if
# something was changed since. The containers that make packages have no history, so
# CHAMPYTOO_BUILD says it there.
#     sh tools/packages/name_build.sh
cd "$(dirname "$0")"
if [ -n "$CHAMPYTOO_BUILD" ]; then echo "$CHAMPYTOO_BUILD"
else git describe --always --exclude='*' --dirty=' changed' 2> /dev/null || echo "unknown build"; fi
