# Build with the site's real configuration and assets but an isolated set of posts.
prepare_test_site() {
  local source_dir="$1"
  local root
  root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
  export BUNDLE_GEMFILE="${BUNDLE_GEMFILE:-$root/Gemfile}"
  cd "$root"
  mkdir -p "$source_dir/_posts"
  cp -R _config.yml _config.sites.yml _data _pages _plugins _bibliography assets robots.txt "$source_dir/"
  cd "$source_dir"
}

write_test_post() {
  local name="$1"
  shift
  printf '%s\n' '---' "title: $name" "$@" '---' 'Integration test.' >"_posts/$name.md"
}
