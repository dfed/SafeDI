#!/bin/bash
# prepare-fills.sh PREPARED: fills' @Sendable-family fix (06b1bd22e, one commit on #1209's f76c3ed24).
ON_COMMIT=06b1bd22e1a17bc56789c1e76db7a12bf2ac9e72 exec bash "$(dirname "$0")/sweep-prepare.sh" "$1"
