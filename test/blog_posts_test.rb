# frozen_string_literal: true

require "minitest/autorun"
require "tmpdir"
require_relative "../bin/blog_tools/posts"

class BlogPostsTest < Minitest::Test
  Posts = Blog::Posts

  def run
    Dir.mktmpdir("blog-test-") { |tmp| Dir.chdir(tmp) { super } }
  end

  def test_suspected_credentials_do_not_move_into_posts_or_appear_in_errors
    post = Posts.create("Local", date: "2024-02-01")
    ["-----BEGIN PRIVATE KEY-----", "ghp_" + "z" * 36, "sk-" + "x" * 44].each do |marker|
      source = post[:source].sub(/^description:.*/, "description: \"#{marker}\"") + "Text"
      post = Posts.save(post[:path], post[:revision], source)
      error = assert_raises(Posts::Error) { Posts.ready(post[:path], post[:revision]) }
      refute_includes error.message, marker
      assert_match(/访问令牌/, error.message)
      assert_equal source, File.read(post[:path])
    end
    refute File.exist?("_posts")
  end

  def test_edit_move_and_update_without_changing_url
    draft = Posts.create('你好，AI: "Notes"', date: "2024-01-02")
    assert_equal "_drafts/2024-01-02-你好-ai-notes.md", draft[:path]
    assert_equal "/blog/2024/%E4%BD%A0%E5%A5%BD-ai-notes/", draft[:url]
    assert_equal [draft.except(:source)], Posts.list
    source = draft[:source].sub("tags: []", "tags: [研究]\nmath: true # keep") + "开头\n\n---\n\n结尾"
    saved = Posts.save(draft[:path], draft[:revision], source)
    moved = Posts.ready(saved[:path], saved[:revision])
    assert_equal "_posts/2024-01-02-你好-ai-notes.md", moved[:path]
    refute File.exist?(draft[:path])
    assert_equal source, File.read(moved[:path])
    update = source.sub(/^title:.*$/, "title: 新标题\nlast_modified_at: 2025-05-06")
    edited = Posts.save(moved[:path], moved[:revision], update)
    assert_equal draft[:url], edited[:url]
    assert_equal "新标题", edited[:title]
    assert_equal update, File.read(moved[:path])
  end

  def test_copy_and_detect_external_edits
    source = "---\nlayout: post\ntitle: 试写\n---\n\n原文\n"
    draft = Posts.create("试写", source: source)
    assert_equal source, File.read(draft[:path])
    File.write(draft[:path], source + "外部修改")
    assert_raises(Posts::Conflict) { Posts.save(draft[:path], draft[:revision], source + "新内容") }
    assert_raises(Posts::Conflict) { Posts.ready(draft[:path], draft[:revision]) }
    assert_equal source + "外部修改", File.read(draft[:path])
  end

  def test_private_draft_and_snapshot_permissions
    draft = Posts.create("Private", date: "2024-01-02")
    path = draft[:path]
    assert_equal 0o700, File.stat("_drafts").mode & 0o777
    assert_equal 0o600, File.stat(path).mode & 0o777
    File.chmod(0o644, path)
    Posts.save(path, draft[:revision], draft[:source] + "Private")
    assert_equal 0o600, File.stat(path).mode & 0o777
    dir = "_drafts/.history/2024-01-02-private"
    assert_equal 0o700, File.stat(dir).mode & 0o777
    snapshot = File.join(dir, "#{draft[:revision]}.json")
    assert_equal 0o600, File.stat(snapshot).mode & 0o777
    File.link(snapshot, "other.json")
    assert_raises(Posts::Error) { Posts.version(path, draft[:revision]) }
    assert_raises(Posts::Error) { Posts.history(path) }
  end

  def test_liquid_may_be_saved_but_must_be_disabled_before_rendering
    draft = Posts.create("Examples", date: "2024-01-02")
    path = draft[:path]
    source = draft[:source]
    variable = source + "{{ site.title }}"
    tag = source + "{% raw %}sample{% endraw %}"
    quoted = variable.sub("tags: []", 'render_with_liquid: "false"')
    [variable, tag, quoted].each do |text|
      draft = Posts.save(path, draft[:revision], text, mode: "auto")
      assert_equal text, Posts.read(path)[:source]
      error = assert_raises(Posts::Error) { Posts.validate_renderable(draft) }
      assert_includes error.message, "render_with_liquid: false"
      assert_raises(Posts::Error) { Posts.ready(path, draft[:revision]) }
    end
    assert_equal draft, Posts.recover(Posts.trash(path, draft[:revision])[:id])
    safe = variable.sub("tags: []", "render_with_liquid: false")
    draft = Posts.save(path, draft[:revision], safe)
    assert_equal false, Posts.validate_renderable(draft)["render_with_liquid"]
    assert_equal safe, Posts.ready(path, draft[:revision])[:source]
  end

  def test_reject_conflicting_front_matter_boundaries_before_rendering
    ["...", "... # end", "--- # second document\ntitle: Other"].each_with_index do |separator, index|
      source = "---\nlayout: post\ntitle: Notes\n#{separator}\n---\nBody"
      draft = Posts.create("Notes #{index}", source: source)
      assert_raises(Posts::Error) { Posts.validate_renderable(draft) }
      assert_equal source, Posts.read(draft[:path])[:source]
    end
  end

  def test_block_layout_and_plugin_overrides_before_preview_and_publication
    draft = Posts.create("Notes", date: "2024-01-02")
    path = draft[:path]
    ["layout: page", "layout: post\nscholar: {style: apa}", "layout: post\nredirect: /blog/", "layout: post\n_styles: ''"].each do |fields|
      source = "---\n#{fields}\ntitle: Notes\nrender_with_liquid: false\n---\nBody"
      draft = Posts.save(path, draft[:revision], source, mode: "auto")
      assert_raises(Posts::Error) { Posts.validate_renderable(draft) }
      assert_raises(Posts::Error) { Posts.validate_publishable(draft) }
      assert_raises(Posts::Error) { Posts.ready(path, draft[:revision]) }
      assert_equal source, Posts.read(path)[:source]
    end
    refute File.exist?("_posts")
  end

  def test_reject_ambiguous_yaml_even_in_nested_attributes
    [
      "render_with_liquid: true\n'render_with_liquid': false",
      "toc: {sidebar: left, sidebar: right}",
      "author: {<<: {name: Alice}}",
      "'<<': {key: value}",
      "author: &name Alice",
      "author: !!str Alice",
      "author: {null: Alice}",
      "author: {[name]: Alice}"
    ].each do |fields|
      source = "---\nlayout: post\ntitle: Notes\n#{fields}\n---\nBody"
      assert_raises(Posts::Error, fields) { Posts.validate_renderable(source: source) }
    end
  end

  def test_ordinary_nested_metadata_quotes_and_math_remain_renderable
    source = <<~'MARKDOWN'
      ---
      layout: "post"
      title: 'Notes: "你好"'
      author: "O'Connor & 李"
      description: "A << B"
      last_modified_at: 2024-01-02
      toc: {sidebar: right, collapse: expanded}
      images:
        medium_zoom: true
      tags: [笔记, Math]
      math: true
      ---
      $$x^{2} + \frac{a}{b}$$

      ---

      第二节
    MARKDOWN
    draft = Posts.create("Notes", date: "2024-01-02", source: source.gsub("\n", "\r\n"))
    data = Posts.validate_renderable(draft)
    assert_equal "O'Connor & 李", data["author"]
    assert_equal "right", data.dig("toc", "sidebar")
    assert_equal true, data.dig("images", "medium_zoom")
    assert_equal draft[:source], Posts.ready(draft[:path], draft[:revision])[:source]
  end

  def test_conflicting_urls_including_different_days
    draft = Posts.create("A", date: "2024-02-01")
    assert_raises(Posts::Error) { Posts.create("Another", slug: "a", date: "2024-12-31") }
    assert_equal draft, Posts.read(draft[:path])
    saved = Posts.save(draft[:path], draft[:revision], draft[:source] + "Body")
    Dir.mkdir("_posts")
    path = "_posts/2024-12-31-a.md"
    File.write(path, draft[:source])
    assert_raises(Posts::Error) { Posts.ready(saved[:path], saved[:revision]) }
    assert_equal draft[:source], File.read(path)
    assert_equal saved, Posts.read(saved[:path])
    assert Posts.create("A", date: "2025-01-01")
  end

  def test_concurrent_saves_accept_only_one_revision
    draft = Posts.create("Same file")
    attempts = ["One", "Two"].map do |body|
      Thread.new do
        Posts.save(draft[:path], draft[:revision], draft[:source] + body)
      rescue Posts::Conflict
        nil
      end
    end
    accepted = attempts.map(&:value).compact
    assert_equal 1, accepted.count
    assert_equal accepted.first, Posts.read(draft[:path])
    assert_equal [draft[:revision]], Posts.history(draft[:path]).map { |v| v[:id] }
  end

  def test_history_survives_promotion_and_restore_is_reversible
    draft = Posts.create("本地历史")
    path = draft[:path]
    Posts.save(path, draft[:revision], draft[:source])
    assert_empty Posts.history(path)
    assert_raises(Posts::Error) { Posts.save(path, draft[:revision], "body", mode: "restore") }

    first = Posts.save(path, draft[:revision], draft[:source] + "第一版", mode: "auto")
    second = Posts.save(path, first[:revision], first[:source].sub("第一版", "第二版"))
    versions = Posts.history(path)
    assert_equal %w[manual auto], versions.map { |v| v[:reason] }
    assert_equal [first[:revision], draft[:revision]], versions.map { |v| v[:id] }
    refute versions.first.key?(:source)
    assert_equal "本地历史", versions.first[:title]
    assert_equal first[:source].bytesize, versions.first[:size]
    assert Time.iso8601(versions.first[:created_at]).utc?
    assert_equal [second.except(:source)], Posts.list

    moved = Posts.ready(path, second[:revision])
    path = moved[:path]
    assert_equal versions, Posts.history(path)
    assert_equal first[:source], Posts.version(path, first[:revision])[:source]
    assert_raises(Posts::Conflict) { Posts.restore(path, first[:revision], draft[:revision]) }
    assert_equal second[:source], File.read(path)
    restored = Posts.restore(path, moved[:revision], first[:revision])
    assert_equal first[:source], restored[:source]
    assert_equal restored, Posts.read(path)
    undo = Posts.history(path).first
    assert_equal "restore", undo[:reason]
    assert_equal second[:revision], undo[:id]
    assert_equal moved, Posts.restore(path, restored[:revision], undo[:id])
    assert_equal 3, Posts.history(path).size
  end

  def test_history_limit_keeps_recent_unique_versions
    draft = Posts.create("Retention")
    versions = [draft]
    53.times do |i|
      versions << Posts.save(draft[:path], versions.last[:revision], draft[:source] + "Version #{i}")
    end
    ids = Posts.history(draft[:path]).map { |v| v[:id] }
    assert_equal versions[3...-1].reverse.map { |p| p[:revision] }, ids
    assert_raises(Posts::Error) { Posts.version(draft[:path], draft[:revision]) }
  end

  def test_history_rejects_traversal_symlinks_and_tampering
    draft = Posts.create("Private")
    path = draft[:path]
    dir = File.join("_drafts/.history", File.basename(path, ".md"))
    other = Posts.create("Other")
    assert_raises(Posts::Error) { Posts.history("../#{path}") }
    assert_raises(Posts::Error) { Posts.version(path, "../outside") }
    Dir.mkdir("outside")
    File.symlink("../outside", "_drafts/.history")
    assert_raises(Posts::Error) { Posts.save(path, draft[:revision], draft[:source] + "A") }
    assert_empty Dir.children("outside")
    assert_equal draft, Posts.read(path)
    File.unlink("_drafts/.history")

    saved = Posts.save(path, draft[:revision], draft[:source] + "A")
    assert_raises(Posts::Error) { Posts.version(other[:path], draft[:revision]) }
    version = File.join(dir, "#{draft[:revision]}.json")
    File.write(version, JSON.generate(source: "corrupt"))
    assert_raises(Posts::Error) { Posts.restore(path, saved[:revision], draft[:revision]) }
    File.unlink(version)
    File.symlink(File.expand_path(other[:path]), version)
    assert_raises(Posts::Error) { Posts.history(path) }
    assert_raises(Posts::Error) { Posts.version(path, draft[:revision]) }
    assert_raises(Posts::Error) { Posts.save(path, saved[:revision], saved[:source] + "B") }
    assert_equal saved, Posts.read(path)
    assert_equal other, Posts.read(other[:path])
  end

  def test_invalid_or_unfinished_articles
    draft = Posts.create("Example")
    assert_raises(Posts::Error) { Posts.ready(draft[:path], draft[:revision]) }
    ["published: false", "draft: true", "date: 2099-01-01"].each do |flag|
      source = draft[:source].sub("tags: []", flag) + "Body"
      draft = Posts.save(draft[:path], draft[:revision], source)
      assert_raises(Posts::Error) { Posts.ready(draft[:path], draft[:revision]) }
    end
    bad = draft[:source].sub("layout: post", "layout: [")
    assert_raises(Posts::Error) { Posts.save(draft[:path], draft[:revision], bad) }
    assert_equal draft, Posts.read(draft[:path])
    File.write(draft[:path], bad)
    assert_equal bad, Posts.read(draft[:path])[:source]
    refute File.exist?("_posts")
  end

  def test_unsafe_paths_and_symlinks
    assert_raises(Posts::Error) { Posts.create("A", date: "2024-02-31") }
    assert_raises(Posts::Error) { Posts.create("A", slug: "../outside") }
    assert_raises(Posts::Error) { Posts.create("长" * 100) }
    assert_raises(Posts::Error) { Posts.read("_drafts/../_posts/2024-02-01-a.md") }
    Dir.mkdir("_drafts")
    File.write("other.md", "private")
    File.symlink("../other.md", "_drafts/2024-02-01-a.md")
    File.symlink("_drafts", "_posts")
    assert_empty Posts.list
    assert_raises(Posts::Error) { Posts.create("A", date: "2024-02-01") }
    assert_raises(Posts::Error) { Posts.read("_drafts/2024-02-01-a.md") }
    assert_raises(Posts::Error) { Posts.read("_posts/2024-02-01-a.md") }
    assert_equal "private", File.read("other.md")
  end

  def test_linked_posts_cannot_be_listed_read_or_changed
    File.write("outside.md", "private")
    %w[_drafts _posts].each do |dir|
      Dir.mkdir(dir)
      path = "#{dir}/2024-02-01-a.md"
      File.link("outside.md", path)
      assert_empty Posts.list
      assert_raises(Posts::Error) { Posts.read(path) }
      assert_raises(Posts::Error) { Posts.history(path) }
      assert_raises(Posts::Error) { Posts.save(path, Digest::SHA256.hexdigest("private"), "new") }
    end
    assert_equal "private", File.read("outside.md")
  end
end
