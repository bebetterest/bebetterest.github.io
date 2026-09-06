#!/usr/bin/env bash
# Build in isolation so sample posts can never enter the site's _posts or _site.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export JEKYLL_ENV=production
source "$repo/test/lib/test_site.sh"
prepare_test_site "$tmp"

validate() {
  bundle exec ruby "$repo/test/integration_personal_site.rb"
}

build() {
  bundle exec jekyll build --quiet "$@"
  validate
}

# A future post and a private draft should leave the blog empty.
printf '%s\n' '---' 'layout: post' 'published: false' '---' 'Private' > _posts/2024-01-01-private.md
printf '%s\n' '---' 'layout: post' '---' 'Future' > _posts/2099-01-01-future.md
build
test -f _site/blog/index.html
test ! -e _site/blog/2024
test ! -e _site/blog/2099

cat > _posts/2024-02-01-笔记.md <<'POST'
---
layout: post
title: First note
categories: [Research]
tags: [中文, "AI agents"]
math: true
---

$$x^2$$
POST
build
test -f _site/blog/2024/笔记/index.html
test -f _site/blog/tag/ai-agents/index.html
test -f _site/blog/category/research/index.html

# Exercise pagination, tied timestamps and the ten-entry Atom feed limit.
for i in {1..10}; do
  printf '%s\n' '---' 'layout: post' "title: Note $i" '---' 'Body' > "_posts/2025-02-01-note-$i.md"
done
build --config _config.yml,_config.sites.yml
test -f _site/blog/page/3/index.html

# An extra page must fail even when it looks like a valid post.
mkdir -p _site/blog/2024/private
cp _site/blog/2024/笔记/index.html _site/blog/2024/private/index.html
if validate > "$tmp/check.log" 2>&1; then
  echo "FAIL: accepted an unpublished page" >&2
  exit 1
fi
grep -F 'unexpected published files: blog/2024/private/index.html' "$tmp/check.log" >/dev/null
echo "PASS: empty blog, first post, archives, pagination, feed and unpublished-page rejection."
