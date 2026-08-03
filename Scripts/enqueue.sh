#!/bin/sh

set -eu

if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
    echo "Usage: $0 /absolute/or/relative/path/to/batch.todo.json" >&2
    exit 2
fi

new_data="${HOME}/Library/Application Support/Quadriday"
legacy_data="${HOME}/Library/Application Support/FourQuadrantPrototype/PROTOTYPE_DATA_WIPE_ME"

if [ -n "${QUADRIDAY_HOME:-}" ]; then
    app_data=$QUADRIDAY_HOME
elif [ -n "${FOURQ_PROTOTYPE_HOME:-}" ]; then
    app_data=$FOURQ_PROTOTYPE_HOME
elif [ ! -f "$new_data/store-v1.json" ] && [ -f "$legacy_data/PROTOTYPE-store-v1.json" ]; then
    # Queue into the legacy Inbox until Quadriday performs its verified copy.
    app_data=$legacy_data
else
    app_data=$new_data
fi

inbox_directory="$app_data/Inbox"
input_file=$1
input_name=$(basename "$input_file")
case "$input_name" in
    *.todo.json) queue_stem=${input_name%.todo.json} ;;
    *.json) queue_stem=${input_name%.json} ;;
    *) queue_stem=$input_name ;;
esac
queued_name="$(date +%Y%m%d-%H%M%S)-$$-$queue_stem.todo.json"
temporary_file="$inbox_directory/$queued_name.tmp"
queued_file="$inbox_directory/$queued_name"

mkdir -p "$inbox_directory"
cp "$input_file" "$temporary_file"
mv "$temporary_file" "$queued_file"

echo "$queued_file"
