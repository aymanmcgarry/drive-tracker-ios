#!/bin/bash
# DEVICES is a list like "iPhone 17@26.2=all;iPad (A16)@27.2=screens". Each one gets a folder in out/.
# The full round before a submission:
#   Xcode 26: iPhone 17@26.2=all  iPhone SE (3rd generation)@26.2=screens  iPhone 16@18.6=drive  iPhone 16@18.4=RoadquiltUITests/WalkthroughTests/testARealDrive
#   Xcode 27: iPhone 17@27.2=all  iPhone 18 Pro Max@27.2=screens  iPad (A16)@27.2=screens  iPhone Duo@27.2=screens  iPhone 17@27.2=taps
#   Screens for the App Store pictures: iPhone 18 Pro Max@27.2=store
#   Does a test notice every broken line (last in the list, because the app is left broken, about an hour, "broken-20" goes on from number 20, "broken-27,28," takes only those): iPhone 17@27.2=broken
#   With the translations in the app, in runs of their own: iPhone 17@27.2=languages  iPhone 17@26.2=arabic  iPhone SE (3rd generation)@26.2=arabic  iPhone 17@27.2=arabic  iPhone 17@27.2=arabic-phone (the iPhone itself is in Arabic, for Apple's questions and the lock screen)
failed=0; began=$SECONDS
IFS=';' read -ra list <<< "$DEVICES"
for entry in "${list[@]}"; do
  set_name=${entry##*=}; [ "$set_name" = "$entry" ] && set_name=all
  device=${entry%%=*}; name=${device%@*}; version=${device#*@}
  spoken=()
  case $set_name in
    all) tests="RoadquiltTests RoadquiltUITests/WalkthroughTests RoadquiltUITests/ScreenTests RoadquiltUITests/CheckupTests" ;;
    screens) tests="RoadquiltUITests/WalkthroughTests RoadquiltUITests/ScreenTests RoadquiltUITests/CheckupTests" ;;
    drive) tests="RoadquiltTests/RecorderTests RoadquiltUITests/WalkthroughTests" ;;
    languages) tests="RoadquiltUITests/LanguageTests" ;;
    arabic) tests="RoadquiltUITests/ArabicTests RoadquiltTests/PosterTests"; spoken=(-testLanguage ar -testRegion SA) ;; # the posters are drawn in Arabic too
    arabic-phone) tests="RoadquiltUITests/ArabicTests/testARealDrive RoadquiltUITests/ArabicTests/testSayingNoToLocation RoadquiltTests/PosterTests"; spoken=(-testLanguage ar -testRegion SA) ;; # Apple's own screens in Arabic too
    store) tests="RoadquiltUITests/StorePictures" ;;
    taps) tests="RoadquiltUITests/RandomTapTests" ;;
    *) tests=${set_name//+/ } ;; # tests by name with + between them, to repeat what failed
  esac
  tests=${ONLY:-$tests}
  folder="out/$(echo "$name-$version-$set_name" | tr -c 'A-Za-z0-9.\n' '-' | tr -s '-' | cut -c1-100)"; mkdir -p "$folder" # a name over 255 letters can't be a folder
  id=$(xcrun simctl list devices available -j | python3 -c "
import json, sys
name, version = sys.argv[1:]
for runtime, devices in sorted(json.load(sys.stdin)['devices'].items(), reverse=True):
    if 'iOS-' + version.replace('.', '-') in runtime:
        for device in devices:
            if device['name'] == name: print(device['udid']); sys.exit()" "$name" "$version")
  if [ -z "$id" ]; then
    runtime=$(xcrun simctl list runtimes -j | python3 -c "
import json, sys
print(next((r['identifier'] for r in reversed(json.load(sys.stdin)['runtimes']) if r['isAvailable'] and 'iOS-' + sys.argv[1].replace('.', '-') in r['identifier']), ''))" "$version")
    id=$(xcrun simctl create "$name" "$name" $runtime) || { echo "NO DEVICE $device"; xcrun simctl list devices available > "$folder/devices.txt"; failed=1; continue; }
  fi
  echo "== $device ($set_name)"
  # Breaks the app's own lines one by one, from a number on: broken, or broken-20.
  if [[ $set_name = broken* ]]; then
    number=${set_name#broken}; number=${number#-}
    ID=$id python3 ci/broken_lines.py app "$number" | tee "$folder/test.log"; [ "${PIPESTATUS[0]}" = 0 ] || failed=1
    continue
  fi
  if [ "$set_name" = arabic-phone ]; then
    xcrun simctl bootstatus "$id" -b > /dev/null
    xcrun simctl spawn "$id" defaults write -g AppleLanguages -array ar; xcrun simctl spawn "$id" defaults write -g AppleLocale ar_SA
    xcrun simctl shutdown "$id"; xcrun simctl bootstatus "$id" -b > /dev/null
  fi
  only=(); for test in $tests; do only+=("-only-testing:$test"); done
  # The first launch on a new simulator can't reach the pretend store. This one doesn't count.
  case $set_name in drive|taps) ;; *) xcodebuild test-without-building -project Roadquilt.xcodeproj -scheme Roadquilt -destination "id=$id" -derivedDataPath build \
    -only-testing:RoadquiltTests/PurchaseTests/testOnePriceAMonthAndNothingBoughtYet > "$folder/warm-up.log" 2>&1 || true ;; esac
  # The whole step has 70 minutes, and what isn't exported by then is lost. So ask Xcode to stop after 65 in all, and it still writes its report.
  left=$((3900 - SECONDS + began)); [ $left -gt 60 ] || { echo "NO TIME LEFT for $device"; failed=1; break; }
  (sleep $left; pkill -INT -f "xcodebuild test-without-building") > /dev/null 2>&1 & watch=$!
  # The iOS 18.4 simulator only moves this way. The 18.5 and 18.6 ones pass on one place and then nothing (on 18.6 to a bare CLLocationManager too). Over the Golden Gate at 35 meters a second while testARealDrive runs.
  : > "$folder/test.log"
  # Every 10 seconds: how busy the Mac is, and the app's share of it and its memory in KB. Tells a slow Mac from a slow app.
  (while sleep 10; do echo "$(date +%T) load $(sysctl -n vm.loadavg) app $(ps -axo %cpu=,rss=,comm= | awk '/Roadquilt.app\/Roadquilt$/ {print $1, $2}') top $(ps -axro %cpu=,comm= | awk 'NR < 4 {n=split($0,a,"/"); print $1, a[n]}' | tr '\n' ',')"; done) > "$folder/busy.txt" 2>&1 & busy=$!
  [[ $version != 18* ]] || (for _ in {1..1200}; do grep -q "testARealDrive]' started" "$folder/test.log" && break; sleep 1; done
    sleep 5; xcrun simctl location "$id" start --speed=35 --interval=1 37.8078,-122.4750 37.8340,-122.4800 37.8900,-122.5160) > "$folder/route.txt" 2>&1 &
  xcodebuild test-without-building -project Roadquilt.xcodeproj -scheme Roadquilt -destination "id=$id" -derivedDataPath build "${only[@]}" "${spoken[@]}" \
    -parallel-testing-enabled NO -test-timeouts-enabled YES -default-test-execution-time-allowance 480 -maximum-test-execution-time-allowance 600 \
    -resultBundlePath "$folder.xcresult" 2>&1 | tee "$folder/test.log" | grep -E "error:|Test Case.*(passed|failed)|\*\*"
  [ "${PIPESTATUS[0]}" = 0 ] || failed=1
  kill $watch $busy 2> /dev/null
  xcrun xcresulttool export attachments --path "$folder.xcresult" --output-path "$folder/pictures" > /dev/null || true
  find "$folder" -name '*.mp4' -delete
  rm -rf "$folder.xcresult"
  xcrun simctl shutdown "$id" || true
done
exit $failed
