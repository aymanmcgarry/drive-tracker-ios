#!/bin/bash
# Fails when the app that customers get holds sample drives, test launches or the pretend store.
app="$1"; bad=0
[ -d "$app" ] || { echo "no app at $app"; exit 1; }
everything=$(find "$app" -type f \( -perm -u+x -o -name '*.plist' -o -name '*.dylib' \) -exec strings - {} +)
for word in "-freshStart" "-cutOff" "-parked" "Trail board" "Road work" "Mileposts" "Tomales Point" "Lighthouse road" "lorem"; do
  if grep -qiF -- "$word" <<< "$everything"; then echo "FOUND $word"; bad=1; fi
done
if find "$app" -name '*.storekit' | grep .; then echo "FOUND the pretend store"; bad=1; fi
echo "Internet addresses:"; grep -oE "https?://[A-Za-z0-9./_-]+" <<< "$everything" | sort -u
echo "Files:"; find "$app" -type f | sed "s#$app/##" | sort
[ $bad = 0 ] && echo "Clean"; exit $bad
