#!/usr/bin/env bash
# Checks every skills/<name>/SKILL.md header. CI runs this, and you can too.
cd "$(dirname "$0")/.." || exit 1
failed=0
fail() { echo "$1: $2"; failed=1; }

count=0
for dir in skills/*/; do
  name=$(basename "$dir")
  file="${dir}SKILL.md"
  count=$((count + 1))
  [ -f "$file" ] || { fail "$file" 'missing'; continue; }

  # The header is what sits between the first line "---" and the next "---".
  header=$(awk 'NR == 1 { if ($0 != "---") exit 1; next } $0 == "---" { closed = 1; exit } { print }
                END { if (!closed) exit 1 }' "$file") || { fail "$file" 'header must open and close with ---'; continue; }

  [ "$(printf '%s\n' "$header" | sed -n 's/^name: *//p')" = "$name" ] || fail "$file" "name must be $name"
  description=$(printf '%s\n' "$header" | sed -n 's/^description: *//p')
  [ -n "$description" ] || fail "$file" 'description is empty or missing'
  case "$description" in
    \"*|\'*) ;;
    *': '*) fail "$file" 'description contains ": ", so it needs quotes' ;;
  esac
  grep -qF "(skills/$name/SKILL.md)" README.md || fail "$file" 'not listed in README.md'
done

[ "$count" -gt 0 ] || fail skills 'no skills found'
[ "$failed" -eq 0 ] && echo "OK: $count skill(s)"
exit "$failed"
