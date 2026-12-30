#!/bin/bash
# Local interactive front end for Tools/build.sh
set -euo pipefail
cd "$(dirname "$0")"
echo "Clawberry • local App Store export"
echo "Sign in to Xcode first. Only public app identifiers are needed here."
echo "This will ask Xcode to manage signing and export an IPA locally."
read -r -p 'Apple Developer Team ID (10 characters)  ' TEAM_ID
read -r -p 'Registered iOS bundle identifier  ' BUNDLE_ID
read -r -p 'Build number (press Return for 2)  ' BUILD_NUMBER
export TEAM_ID BUNDLE_ID BUILD_NUMBER
bash Tools/build.sh ipa
echo "The export path is shown above. Nothing has been uploaded."
open build
