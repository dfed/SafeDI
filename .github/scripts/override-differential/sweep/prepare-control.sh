#!/bin/bash
# prepare-control.sh PREPARED: #1209's f76c3ed24 with recordsFilledCalls off, the control of the holder draw.
ON_COMMIT=f76c3ed24bad9c9665a1b2f0e86a3a8d09f02593 FLIP_RECORDS_FILLED_CALLS=1 exec bash "$(dirname "$0")/sweep-prepare.sh" "$1"
