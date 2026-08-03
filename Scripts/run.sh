#!/bin/sh

set -eu

app_root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd -P)
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Library/Developer/CommandLineTools}

cd "$app_root"
exec swift run Quadriday
