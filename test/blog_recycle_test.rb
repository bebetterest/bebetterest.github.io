# frozen_string_literal: true

require "minitest/autorun"
require "tmpdir"
require_relative "../bin/blog_tools/posts"

class BlogRecycleTest < Minitest::Test
  Posts = Blog::Posts

  def run
    Dir.mktmpdir("blog-trash-") { |tmp| Dir.chdir(tmp) { super } }
  end

  def make_note
    draft = Posts.create("笔记", date: "2024-01-01")
    Posts.save(draft[:path], draft[:revision], draft[:source] + "第一版")
  end

  def test_unready_trash_recover_preserves_content_and_history
    assert_empty Posts.trashed
    refute File.exist?("_drafts")
    draft = make_note
    history = Posts.history(draft[:path])
    post = Posts.ready(draft[:path], draft[:revision])
    assert_raises(Posts::Error) { Posts.trash(post[:path], post[:revision]) }
    assert_raises(Posts::Conflict) { Posts.unready(post[:path], "old") }
    assert_equal post, Posts.read(post[:path])
    assert_equal draft, Posts.unready(post[:path], post[:revision])
    refute File.exist?(post[:path])
    assert_equal history, Posts.history(draft[:path])
    assert_raises(Posts::Error) { Posts.unready(draft[:path], draft[:revision]) }
    assert_raises(Posts::Conflict) { Posts.trash(draft[:path], "old") }
    assert_equal draft, Posts.read(draft[:path])

    item = Posts.trash(draft[:path], draft[:revision])
    assert_equal %i[deleted_at id path title], item.keys.sort
    assert_equal draft[:title], item[:title]
    assert_equal draft[:path], item[:path]
    assert Time.iso8601(item[:deleted_at]).utc?
    assert_match(/\A[0-9a-f]{32}\z/, item[:id])
    assert_equal [item], Posts.trashed
    assert_empty Posts.list
    refute File.exist?(draft[:path])
    assert_equal draft, Posts.recover(item[:id])
    assert_empty Posts.trashed
    assert_equal draft, Posts.read(draft[:path])
    assert_equal history, Posts.history(draft[:path])
    assert_raises(Posts::Error) { Posts.recover(item[:id]) }
  end

  def test_reused_names_have_independent_histories
    first = make_note
    first_versions = Posts.history(first[:path])
    item = Posts.trash(first[:path], first[:revision])
    second = Posts.create("另一篇", slug: "笔记", date: "2024-01-01")
    assert_empty Posts.history(second[:path])
    second = Posts.save(second[:path], second[:revision], second[:source] + "新文章")
    second_versions = Posts.history(second[:path])
    assert_raises(Posts::Error) { Posts.recover(item[:id]) }
    assert_equal second, Posts.read(second[:path])
    other = Posts.trash(second[:path], second[:revision])
    refute_equal item[:id], other[:id]
    assert_equal 2, Posts.trashed.size
    assert_equal first, Posts.recover(item[:id])
    assert_equal first_versions, Posts.history(first[:path])
    Posts.trash(first[:path], first[:revision])
    assert_equal second, Posts.recover(other[:id])
    assert_equal second_versions, Posts.history(second[:path])
  end

  def test_unready_and_recovered_drafts_are_private
    draft = make_note
    post = Posts.ready(draft[:path], draft[:revision])
    File.chmod(0o644, post[:path])
    Posts.unready(post[:path], post[:revision])
    assert_equal 0o600, File.stat(draft[:path]).mode & 0o777
    item = Posts.trash(draft[:path], draft[:revision])
    dir = File.join("_drafts/.trash", item[:id])
    file = File.join(dir, File.basename(draft[:path]))
    assert_equal 0o700, File.stat(dir).mode & 0o777
    File.link(file, "outside.md")
    assert_raises(Posts::Error) { Posts.recover(item[:id]) }
    refute File.exist?(draft[:path])
    File.unlink("outside.md")
    File.chmod(0o644, file)
    assert_equal draft, Posts.recover(item[:id])
    assert_equal 0o600, File.stat(draft[:path]).mode & 0o777
  end

  def test_external_edit_during_move_keeps_the_edit_and_restores_history
    draft = make_note
    path = draft[:path]
    history = Posts.history(path)
    rename = File.method(:rename)
    edit = lambda do |from, to|
      rename.call(from, to)
      File.write(path, draft[:source] + "外部修改") if from.start_with?("_drafts/.history/")
    end
    File.stub(:rename, edit) do
      assert_raises(Posts::Conflict) { Posts.trash(path, draft[:revision]) }
    end
    assert_equal draft[:source] + "外部修改", Posts.read(path)[:source]
    assert_equal history, Posts.history(path)
    assert_empty Posts.trashed
  end

  def test_name_and_url_collisions_are_never_overwritten
    draft = make_note
    post = Posts.ready(draft[:path], draft[:revision])
    alternate = draft[:source].sub("tags: []", "slug: second")
    assert_raises(Posts::Error) { Posts.create("Another", date: "2024-01-01", slug: "笔记", source: alternate) }
    File.write(draft[:path], alternate)
    assert_raises(Posts::Error) { Posts.unready(post[:path], post[:revision]) }
    assert_equal post, Posts.read(post[:path])
    assert_equal alternate, File.read(draft[:path])
    File.unlink(draft[:path])
    Posts.unready(post[:path], post[:revision])
    item = Posts.trash(draft[:path], draft[:revision])
    other = Posts.create("笔记", date: "2024-02-01")
    assert_raises(Posts::Error) { Posts.recover(item[:id]) }
    assert_equal other, Posts.read(other[:path])
    assert_equal [item], Posts.trashed
  end

  def test_bad_metadata_and_no_previous_versions
    draft = Posts.create("未完成")
    File.write(draft[:path], "待修复")
    edited = Posts.read(draft[:path])
    item = Posts.trash(edited[:path], edited[:revision])
    assert_equal edited, Posts.recover(item[:id])
    assert_equal "待修复", File.read(draft[:path])
    assert_empty Posts.history(draft[:path])
  end

  def test_reject_symlinks_and_invalid_paths
    draft = make_note
    Dir.mkdir("outside")
    File.symlink("../outside", "_drafts/.trash")
    assert_raises(Posts::Error) { Posts.trash(draft[:path], draft[:revision]) }
    assert_raises(Posts::Error) { Posts.trashed }
    assert_empty Dir.children("outside")
    File.unlink("_drafts/.trash")
    assert_raises(Posts::Error) { Posts.trash("../#{draft[:path]}", draft[:revision]) }
    assert_raises(Posts::Error) { Posts.recover("../../outside") }
    assert_raises(Posts::Error) { Posts.recover("a" * 32) }
    assert_equal draft, Posts.read(draft[:path])
    item = Posts.trash(draft[:path], draft[:revision])
    entry = File.join("_drafts/.trash", item[:id])
    source = File.join(entry, File.basename(draft[:path]))
    File.rename(source, "outside/other.md")
    File.symlink(File.expand_path("outside/other.md"), source)
    assert_raises(Posts::Error) { Posts.recover(item[:id]) }
    File.unlink(source)
    File.rename("outside/other.md", source)
    File.symlink(File.expand_path("outside"), File.join(entry, "history", "extra"))
    assert_raises(Posts::Error) { Posts.recover(item[:id]) }
    refute File.exist?(draft[:path])
    assert_equal draft[:source], File.read(source)
    assert_empty Dir.children("outside")
  end

  def test_concurrent_trash_and_recovery
    draft = make_note
    trash = race { Posts.trash(draft[:path], draft[:revision]) }
    assert_equal [trash], Posts.trashed
    assert_equal draft, race { Posts.recover(trash[:id]) }
    assert_empty Posts.trashed
  end

  private

  def race(&operation)
    attempts = 3.times.map do
      Thread.new do
        operation.call
      rescue Posts::Error
        nil
      end
    end
    accepted = attempts.map(&:value).compact
    assert_equal 1, accepted.size
    accepted.first
  end
end
