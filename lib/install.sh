# Helpers for agents/<name>/install. Sourced by ./install; knows no agents.
#
# Set by ./install:
#   AR_REPO    the checkout (copy sources)
#   AR_DRY     1: print what would change, change nothing
#   AR_REMOVE  1: undo what an install did
#
# Every helper is safe to run twice: installing again updates, and an entry
# that is already there is not added again.

say() { printf '%s\n' "$*"; }
warn() { printf 'agent-resume: %s\n' "$*" >&2; }

# The settings a dotfile manager (chezmoi, stow, home-manager...) owns are
# often links into its source. Writing through one edits that source behind
# the manager's back, so linked files are never edited: the snippet is printed
# instead, to add by hand.
linked() { [ -L "$1" ]; }

# ar_copy SRC DEST [MODE]: copy a file (with MODE) or a folder; --remove deletes DEST.
ar_copy() {
	src=$AR_REPO/$1 dest=$2 mode=${3:-644}
	if [ "$AR_REMOVE" = 1 ]; then
		[ -e "$dest" ] || [ -L "$dest" ] || return 0
		if [ "$AR_DRY" = 1 ]; then say "would remove $dest"; return 0; fi
		rm -rf "$dest" && say "removed $dest"
		return 0
	fi
	if [ "$AR_DRY" = 1 ]; then say "would copy $1 to $dest"; return 0; fi
	mkdir -p "$(dirname "$dest")"
	if [ -d "$src" ]; then
		rm -rf "$dest" && cp -R "$src" "$dest" && rm -f "$dest/install"
	else
		rm -f "$dest" && install -m "$mode" "$src" "$dest"
	fi
	say "copied $1 to $dest"
}

# ar_write FILE CONTENT: a file of our own (not shared with other settings).
ar_write() {
	if [ "$AR_REMOVE" = 1 ]; then
		[ -e "$1" ] || return 0
		if [ "$AR_DRY" = 1 ]; then say "would remove $1"; return 0; fi
		rm -f "$1" && say "removed $1"
		return 0
	fi
	if [ "$AR_DRY" = 1 ]; then say "would write $1:"; printf '%s\n' "$2" | sed 's/^/    /'; return 0; fi
	mkdir -p "$(dirname "$1")"
	printf '%s\n' "$2" >"$1" && say "wrote $1"
}

# jq programs. merge adds the snippet: objects merge key by key, array items
# are added unless an equal item is there. unmerge takes the snippet's items
# back out, and drops objects and arrays it leaves empty.
AR_JQ_DEFS='
def merge($s):
  if ($s|type) == "object" then
    (if type == "object" then . else {} end) as $o
    | reduce ($s|keys_unsorted[]) as $k ($o; .[$k] = (.[$k] | merge($s[$k])))
  elif ($s|type) == "array" then
    (if type == "array" then . else [] end) as $a
    | reduce $s[] as $x ($a; if any(.[]; . == $x) then . else . + [$x] end)
  else $s end;
def unmerge($s):
  if ($s|type) == "object" and type == "object" then
    reduce ($s|keys_unsorted[]) as $k (.;
      if has($k) then
        if (($s[$k]|type) == "object" or ($s[$k]|type) == "array") then
          .[$k] |= unmerge($s[$k])
          | if ((.[$k]|type) == "object" or (.[$k]|type) == "array") and (.[$k]|length) == 0
            then del(.[$k]) else . end
        elif .[$k] == $s[$k] then del(.[$k])
        else . end
      else . end)
  elif ($s|type) == "array" and type == "array" then
    map(. as $y | select(($s | any(.[]; . == $y)) | not))
  else . end;
'

# ar_json FILE SNIPPET: merge the JSON SNIPPET into FILE (created if missing);
# --remove takes it back out. Other settings in FILE are kept.
ar_json() {
	file=$1 snippet=$2
	if [ "$AR_REMOVE" = 1 ]; then op=unmerge verb="remove from"; else op=merge verb="add to"; fi
	if [ "$AR_REMOVE" = 1 ] && [ ! -e "$file" ]; then return 0; fi
	if linked "$file"; then
		warn "$file is a link (managed by a dotfile tool?), so it is left alone. $verb it by hand:"
		printf '%s\n' "$snippet" | jq . | sed 's/^/    /' >&2
		return 0
	fi
	if [ "$AR_DRY" = 1 ]; then
		say "would $verb $file:"
		printf '%s\n' "$snippet" | jq . | sed 's/^/    /'
		return 0
	fi
	mkdir -p "$(dirname "$file")"
	[ -s "$file" ] || printf '{}\n' >"$file"
	new=$(jq --argjson s "$snippet" "$AR_JQ_DEFS $op(\$s)" "$file") || {
		warn "could not read $file as JSON; $verb it by hand:"
		printf '%s\n' "$snippet" | jq . | sed 's/^/    /' >&2
		return 0
	}
	# Write in place, so the file keeps its permissions and owner.
	printf '%s\n' "$new" >"$file" && say "updated $file"
}

# ar_toml_set FILE SECTION KEY VALUE: set `KEY = VALUE` under [SECTION]
# (a top-level table), adding the section if needed. Not undone by --remove.
ar_toml_set() {
	file=$1 section=$2 key=$3 value=$4
	[ "$AR_REMOVE" = 1 ] && return 0
	if linked "$file"; then
		warn "$file is a link (managed by a dotfile tool?), so it is left alone. Add it by hand:"
		printf '    [%s]\n    %s = %s\n' "$section" "$key" "$value" >&2
		return 0
	fi
	if [ "$AR_DRY" = 1 ]; then say "would set [$section] $key = $value in $file"; return 0; fi
	mkdir -p "$(dirname "$file")"
	touch "$file"
	new=$(awk -v sec="[$section]" -v key="$key" -v val="$value" '
		function emit() { print key " = " val; done = 1 }
		/^[[:space:]]*\[/ { if (in_sec && !done) emit(); in_sec = ($0 == sec); seen = seen || in_sec }
		in_sec && $0 ~ "^[[:space:]]*" key "[[:space:]]*=" { if (!done) emit(); next }
		{ print }
		END {
			if (in_sec && !done) emit()
			else if (!seen) { print ""; print sec; emit() }
		}' "$file")
	printf '%s\n' "$new" >"$file" && say "set [$section] $key = $value in $file"
}
