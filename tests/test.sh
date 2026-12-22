#!/bin/bash
# shellcheck disable=SC2016,SC2034  # check() evaluates its quoted condition later
# Runs freeram against a throwaway home folder with fake tools. Touches nothing real:
# every run here is either --dry-run or uses the fake home with app control stubbed out.
cd "$(dirname "$0")/.." || exit 1
FREERAM=$PWD/freeram; T=$(mktemp -d) || exit 1; trap 'chmod -R u+w "$T"; rm -rf "$T"' EXIT
fails=0
check() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fails=$((fails+1)); fi; }

mkdir -p "$T/bin" "$T/outside" "$T/.npm/_npx/x" "$T/.cache/other" \
  "$T/Library/Caches/"{electron,com.apple.keepme,"Jedi/read only"}
echo x > "$T/Library/Caches/Jedi/read only/f"; chmod 555 "$T/Library/Caches/Jedi/read only"
echo keep > "$T/outside/f"; ln -s "$T/outside" "$T/Library/Caches/pip"; echo m > "$T/.cache/other/file"
# fakes: nothing is "running", brew fails, uv works, python is a no-op so no memory is allocated
printf '#!/bin/bash\nexit 1\n' > "$T/bin/pgrep"; cp "$T/bin/pgrep" "$T/bin/brew"
printf '#!/bin/bash\nexit 0\n' > "$T/bin/uv"; for f in osascript python3; do cp "$T/bin/uv" "$T/bin/$f"; done
printf '#!/bin/bash\nprintf "PID MEM\\n901 700M\\n902 1G+\\n903 900M\\n904 20M\\n905 800M\\n906 300M\\n907 200M\\n"\n' > "$T/bin/top"
cat > "$T/bin/lsappinfo" <<'APPS'
#!/bin/bash
app() { printf '%s) "%s" ASN:0x0-0x1: \n    bundleID="%s"\n    bundle path="%s"\n    pid = %s token=[x] type="%s" flavor=3\n    coalition: 5  { %s }\n' "$@"; }
app 1 "Some Editor" org.example.editor "/Applications/Some Editor.app" 901 Foreground "901 902"
app 2 Finder com.apple.finder /System/Library/CoreServices/Finder.app 903 Foreground 903
app 3 Tiny org.example.tiny /Applications/Tiny.app 904 Foreground 904
app 4 Evil 'x" to do shell script "' /Applications/Evil.app 905 Foreground 905
app 5 MenuApp org.example.menu /Applications/MenuApp.app 905 UIElement 905
app 7 "MenuApp Window" org.example.window "/Applications/MenuApp.app/Contents/MenuApp Window.app" 906 Foreground 906
app 8 MenuApp org.example.menu /Applications/MenuApp.app 907 UIElement "905 907"
app 6 Agent com.apple.agent /System/Library/Agent.app 905 UIElement 905
APPS
chmod +x "$T"/bin/*
fake() { HOME="$T" PATH="$T/bin:$PATH" /bin/bash "$FREERAM" "$@" 2>&1; }

check "syntax is valid"                 '/bin/bash -n "$FREERAM"'
check "unknown option exits 2"          '/bin/bash "$FREERAM" --nope >/dev/null 2>&1; [ $? = 2 ]'
check "help lists every option"         '(h=$(/bin/bash "$FREERAM" --help); for o in apps helpers caches all dry-run version; do [[ $h == *--$o* ]] || exit 1; done)'
check "refuses an empty HOME"           '! HOME= /bin/bash "$FREERAM" --dry-run >/dev/null 2>&1'
out=$(fake --caches --dry-run)
check "dry run deletes nothing"         '[ -d "$T/Library/Caches/electron" ] && [ -d "$T/.npm/_npx" ] && [[ $out == *"would delete"* ]]'
fake >/dev/null
check "plain run deletes nothing"       '[ -d "$T/Library/Caches/electron" ] && [ -d "$T/.npm/_npx" ]'
out=$(fake --caches)
check "clears listed caches"            '[ ! -e "$T/Library/Caches/electron" ] && [ ! -e "$T/.npm/_npx" ]'
check "clears read-only folders"        '[ ! -e "$T/Library/Caches/Jedi" ]'
check "does not follow symlinks"        '[ -f "$T/outside/f" ] && [ -L "$T/Library/Caches/pip" ]'
check "keeps unlisted caches"           '[ -d "$T/Library/Caches/com.apple.keepme" ] && [ -f "$T/.cache/other/file" ]'
check "reports a failed brew cleanup"   '[[ $out == *"could not fully clean Homebrew"* ]]'
out=$(fake --apps --dry-run)
check "finds any open app, adds its RAM"  '[[ $out == *"would ask about Some Editor (1.7 GB)"* ]]'
check "lists an app with parts just once"  '[[ $out == *"would ask about MenuApp (1.3 GB)"* && $(grep -c MenuApp <<<"$out") = 1 ]]'
check "skips Finder, small and odd apps"  '! grep -qE "Finder|Tiny|Evil|Agent" <<<"$out"'
out=$(fake --apps)
check "never quits without asking"        '[[ $out == *"Some Editor (1.7 GB) left open"* && $out != *"quit Some"* ]]'
echo; if [ $fails = 0 ]; then echo "all passed"; else echo "$fails failed"; exit 1; fi
