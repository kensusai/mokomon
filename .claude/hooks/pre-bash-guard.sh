#!/bin/sh
# PreToolUse guard for destructive Bash commands.
# Exit 2 rejects the command and sends the reason back to the agent.
input=$(cat)
deny() {
  echo "Blocked by this repository's command guard: $1" >&2
  exit 2
}
# One simple command per line: cut at ; && || | and at newlines.
printf '%s\n' "$input" | sed -e 's/\\n/;/g' -e 's/&&/;/g' | tr ';|' '\n\n' | while IFS= read -r segment; do
  case "$segment" in
    *'git push'*)
      # --force-with-lease (and its companion --force-if-includes) is the safe
      # form: drop it, then look for a plain --force / -f in what is left.
      rest=$(printf '%s' "$segment" | sed -e 's/--force-with-lease[^ "]*//g' -e 's/--force-if-includes//g')
      case "$rest " in
        *' --force'* | *' -f '* | *' -f"'*)
          deny 'force push rewrites remote history. Use --force-with-lease and confirm with the user first.' ;;
      esac ;;
  esac
  case "$segment " in
    *'rm -rf /"'* | *'rm -rf / '* | *'rm -rf /*'* | *'rm -fr /"'* | *'rm -fr / '* | *'rm -fr /*'* | \
    *'rm -rf ~'* | *'rm -fr ~'* | *'rm -rf'*'$HOME'* | *'rm -fr'*'$HOME'*)
      deny 'recursive delete of a root or home directory.' ;;
  esac
done
# The loop runs in a subshell (right side of a pipe): pass its verdict on.
[ $? -eq 2 ] && exit 2
exit 0
