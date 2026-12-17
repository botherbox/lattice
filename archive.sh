#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p Releases
zip -qr "Releases/$1.zip" Package.swift Sources Tests Info.plist build.sh smoke.sh profile.sh README.md Artwork dist/0.1.0/Lattice.app
