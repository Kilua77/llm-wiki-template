# Is this remote the template itself? Sourced by tools/init.sh, tools/commit.sh
# and .githooks/pre-push; the caller runs from the repository root.
#
# `git clone <template>` leaves `origin` pointing at the template. Whoever can
# push there (its author, a company fork) would publish a private wiki on the
# first commit, and a force-push does not take it back: the forge keeps serving
# the old commits by hash. This happened once.

# <owner>/<name> in lower case, from an https, ssh or scp-style URL.
remote_slug() {
  printf '%s\n' "$1" | sed -E 's#/+$##; s#\.git$##; s#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#' | tr '[:upper:]' '[:lower:]'
}

is_template_remote() {
  local url="${1#file://}" own
  # A clone of a local, still uninitialized copy of the template.
  if [ -f "$url/.wiki-template" ]; then return 0; fi
  own="$(sed -n '/^[^#]/{p;q;}' .githooks/template-origin 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  [ -n "$own" ] && [ "$(remote_slug "$url")" = "$own" ]
}
