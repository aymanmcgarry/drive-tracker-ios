#!/bin/bash
# Fails when the app that customers get holds sample drives, test launches, the pretend store or a language that is not released yet.
# customer-version.sh Roadquilt.app [translated]
app="$1"; bad=0
[ -d "$app" ] || { echo "no app at $app"; exit 1; }
everything=$(find "$app" -type f \( -perm -u+x -o -name '*.plist' -o -name '*.dylib' \) -exec strings - {} +)
for word in "-freshStart" "-demo" "-cutOff" "-parked" "-endShortcut" "-noPlanPage" "-inKilometers" "Trail board" "Road work" "Mileposts" "Tomales Point" "Lighthouse road" "lorem"; do
  if grep -qiF -- "$word" <<< "$everything"; then echo "FOUND $word"; bad=1; fi
done
if find "$app" -name '*.storekit' | grep .; then echo "FOUND the pretend store"; bad=1; fi
if [ "$2" != translated ] && find "$app" -name '*.lproj' ! -name en.lproj ! -name Base.lproj | grep .; then echo "FOUND a language that isn't released yet"; bad=1; fi
echo "Internet addresses:"; grep -oE "https?://[A-Za-z0-9./_-]+" <<< "$everything" | sort -u
echo "Files:"; find "$app" -type f | sed "s#$app/##" | sort
[ $bad = 0 ] && echo "Clean"; exit $bad
