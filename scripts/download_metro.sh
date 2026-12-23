#!/bin/sh
# Dérive: open-world Paris in Ada
# Copyright (c) 2026 Ulrik Hørlyk Hjort
# SPDX-License-Identifier: MIT
#
# Download the metro where it runs in the open (its viaducts and their
# stations), once, into data/osm/metro.osm.  osm2tiles adds this file to
# every chunk.
#
#   scripts/download_metro.sh <south> <west> <north> <east>
set -eu
DIR=$(dirname "$0")/..
[ -s "$DIR/data/osm/metro.osm" ] && exit 0
QUERY_TEMPLATE=$DIR/data/query_metro.overpassql \
    "$DIR/scripts/download_osm.sh" "$DIR/data/osm/metro.osm" "$1" "$2" "$3" "$4"
