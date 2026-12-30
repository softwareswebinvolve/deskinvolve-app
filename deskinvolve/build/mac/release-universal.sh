#!/bin/bash
# usage: release-universal.sh app|support|team <full commit>
# app: the one app, from 1.1.0 on. support, team: the two apps of 1.0.0.
# One disk image for Apple chip and Intel Macs, both halves built from the same commit:
# <Name>-<version>-<commit 12>-universal.dmg. The steps are those of release-commit.sh.
[ $# = 2 ] || { echo "usage: $0 app|support|team <full commit>"; exit 2; }
exec bash "$(dirname "$0")/release-commit.sh" "$1" universal "$2"
