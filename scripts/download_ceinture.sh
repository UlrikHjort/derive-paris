#!/bin/sh
# Dérive: open-world Paris in Ada
# Copyright (c) 2026 Ulrik Hørlyk Hjort
# SPDX-License-Identifier: MIT
#
# Download the Petite Ceinture, the old railway round Paris, its tracks and
# paths, once, into data/osm/ceinture.osm.  osm2tiles adds this file to
# every chunk.
#
#   scripts/download_ceinture.sh <south> <west> <north> <east>
set -eu
DIR=$(dirname "$0")/..
[ -s "$DIR/data/osm/ceinture.osm" ] && exit 0
QUERY_TEMPLATE=$DIR/data/query_ceinture.overpassql \
    "$DIR/scripts/download_osm.sh" "$DIR/data/osm/ceinture.osm" "$1" "$2" "$3" "$4"
