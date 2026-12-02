#!/bin/bash
# prepare-1209.sh PREPARED: #1209's head f76c3ed24, the 2.4.6 candidate.
ON_COMMIT=f76c3ed24bad9c9665a1b2f0e86a3a8d09f02593 exec bash "$(dirname "$0")/sweep-prepare.sh" "$1"
