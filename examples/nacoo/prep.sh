#!/bin/zsh
# prep.sh <cache dir>: lists the installed apps for the nacoo example, one per line of
# <cache dir>/apps.tsv as "display name<TAB>bundle path<TAB>icon png", and turns each app's icon into
# a 72-pixel PNG there. The display name is the one Finder shows, in the system's language.
dir=$1
mkdir -p "$dir/icons" || exit 1
out="$dir/apps.tsv.tmp"
: > "$out"
i=0
setopt null_glob
for app in /Applications/*.app /Applications/Utilities/*.app /System/Applications/*.app /System/Applications/Utilities/*.app /System/Library/CoreServices/Applications/*.app; do
  [ -d "$app" ] || continue
  name=$(mdls -name kMDItemDisplayName -raw "$app" 2>/dev/null)
  [ -z "$name" -o "$name" = "(null)" ] && name=$(basename "$app" .app)
  name=${name%.app}
  icon=$(defaults read "$app/Contents/Info" CFBundleIconFile 2>/dev/null)
  png=""
  if [ -n "$icon" ]; then
    [[ "$icon" == *.icns ]] || icon="$icon.icns"
    if [ -f "$app/Contents/Resources/$icon" ]; then
      png="$dir/icons/$i.png"
      sips -s format png -Z 72 "$app/Contents/Resources/$icon" --out "$png" > /dev/null 2>&1 || png=""
    fi
  fi
  if [ -z "$png" ]; then
    # No .icns: Quick Look draws the icon the system shows for the bundle.
    # Quick Look can hang on some bundles: it gets 5 seconds.
    perl -e 'alarm 5; exec @ARGV' qlmanage -t -s 72 -o "$dir/icons" "$app" > /dev/null 2>&1
    ql="$dir/icons/$(basename "$app").png"
    if [ -f "$ql" ]; then mv "$ql" "$dir/icons/$i.png"; png="$dir/icons/$i.png"; fi
  fi
  printf '%s\t%s\t%s\n' "$name" "$app" "$png" >> "$out"
  i=$((i + 1))
done
mv "$out" "$dir/apps.tsv"
