# frozen_string_literal: true

require "minitest/autorun"
require "open3"
require "tmpdir"
require_relative "../bin/blog_tools/release"

class BlogReleaseTest < Minitest::Test
  Posts = Blog::Posts
  OTHER = "_posts/2023-04-02-older.md"
  OLD = "---\nlayout: post\ntitle: Older\n---\n\nAlready published.\n"
  AUTHOR = "Test Writer <writer@example.invalid>"

  # Exercise the real release code against a disposable local bare repository.
  # The production build and its output checks have a separate integration test.
  class LocalRelease < Blog::Release
    attr_reader :candidate, :target

    private

    def expected_remote
      File.expand_path("../origin.git")
    end

    def check_build(dir, url, present)
      @target = [url, present]
      @candidate = Dir.glob("**/*", File::FNM_DOTMATCH, base: dir).filter_map do |path|
        file = File.join(dir, path)
        [path, File.read(file)] if File.file?(file)
      end.to_h
      { pages: true, sites: true }
    end
  end

  def run
    inherited = ENV.select { |key, _| key.start_with?("GIT_") }
    inherited.each_key { |key| ENV.delete(key) }
    ENV.update("GIT_CONFIG_GLOBAL" => File::NULL, "GIT_CONFIG_NOSYSTEM" => "1",
      "GIT_ALLOW_PROTOCOL" => "file", "GIT_TERMINAL_PROMPT" => "0")
    Dir.mktmpdir("blog-release-") do |tmp|
      repo = File.join(tmp, "writing desk")
      Dir.mkdir(repo)
      Dir.chdir(repo) { super }
    end
  ensure
    ENV.delete_if { |key, _| key.start_with?("GIT_") }
    ENV.update(inherited)
  end

  def setup
    @remote = File.expand_path("../origin.git")
    git("init", "-q", "-b", "main", "--bare", @remote)
    git("init", "-q", "-b", "main")
    git("config", "user.name", "Test Writer")
    git("config", "user.email", "writer@example.invalid")
    git("remote", "add", "origin", @remote)
    Dir.mkdir("_posts")
    File.write(OTHER, OLD)
    File.write(".gitignore", "/_drafts/\n")
    git("add", "--", ".gitignore", OTHER)
    git("commit", "-qm", "Baseline")
    git("push", "-qu", "origin", "main")
    @base = remote("rev-parse", "main")
    @original = { ".gitignore" => "/_drafts/\n", OTHER => OLD }

    # Staging a different article must never publish it or discard either edit.
    File.write(OTHER, "unrelated staged text")
    git("add", "--", OTHER)
    File.write(OTHER, "unrelated unstaged text")
    @private = Posts.create("Another private draft", date: "2024-01-02")
    draft = Posts.create("笔记", date: "2024-01-01")
    @draft = Posts.save(draft[:path], draft[:revision], draft[:source] + "第一版\n")
    @path = @draft[:path].sub("_drafts/", "_posts/")
    @release = LocalRelease.new
  end

  def test_publish_update_and_unpublish_only_selected_post
    first = prepare(@draft, "publish")
    result = @release.execute(first[:token])
    assert_equal @draft.merge(path: @path), result[:post]
    refute File.exist?(@draft[:path])
    assert_published(result, @base)
    assert_raises(Posts::Error) { @release.execute(first[:token]) }

    post = result[:post]
    assert_raises(Posts::Error) { @release.prepare(@path, post[:revision], "publish") }
    updated = Posts.save(@path, post[:revision], post[:source].sub("第一版", "新版本"))
    update = @release.execute(prepare(updated, "update")[:token])
    assert_equal updated, update[:post]
    assert_published(update, result[:sha])

    removal = @release.execute(prepare(updated, "unpublish")[:token])
    refute File.exist?(@path)
    assert_equal updated.merge(path: @draft[:path]), removal[:post]
    assert_equal removal[:post], Posts.read(@draft[:path])
    assert_published(removal, update[:sha], present: false)
    assert_equal post[:source], Posts.version(@draft[:path], post[:revision])[:source]
  end

  def test_changed_draft_invalidates_prepared_token
    plan = prepare(@draft, "publish")
    changed = Posts.save(@draft[:path], @draft[:revision], @draft[:source] + "late edit")
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_not_pushed(changed)
  end

  def test_local_replacement_tree_and_implicit_push_configuration_are_ignored
    replacement = git("commit-tree", git("write-tree"), "-m", "Local staged tree")
    git("replace", @base, replacement)
    git("branch", "scratch", replacement)
    git("tag", "-a", "local-only", "-m", "Private tag", @base)
    git("config", "push.followTags", "true")
    git("config", "remote.origin.push", "refs/heads/scratch:refs/heads/scratch")
    git("config", "remote.origin.mirror", "true")
    git("config", "push.pushOption", "local-only")
    result = @release.execute(prepare(@draft, "publish")[:token])
    assert_published(result, @base)
    assert_equal "refs/heads/main", remote("for-each-ref", "--format=%(refname)")
  end

  def test_deleted_remote_branch_cannot_be_recreated_during_push
    plan = prepare(@draft, "publish")
    delete_branch = -> { remote("update-ref", "-d", "refs/heads/main") }
    @release.define_singleton_method(:commit) do |prepared, post|
      sha = super(prepared, post)
      delete_branch.call
      sha
    end
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_empty remote("for-each-ref", "--format=%(refname)")
    assert_equal @base, git("rev-parse", "HEAD")
    assert_equal @draft, Posts.read(@draft[:path])
    assert_unrelated_changes_preserved
  end

  def test_lease_cannot_push_a_non_child_commit
    plan = prepare(@draft, "publish")
    unrelated = git("commit-tree", git("write-tree"), "-m", "Unrelated root")
    @release.define_singleton_method(:commit) { |_, _| unrelated }
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_not_pushed(@draft)
  end

  def test_successful_push_without_remote_confirmation_keeps_local_draft
    plan = prepare(@draft, "publish")
    @release.define_singleton_method(:remote_head) do
      raise Posts::Error, "Read-back unavailable" if @checked
      @checked = true
      super()
    end
    error = assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_match(/推送未确认/, error.message)
    assert_equal @draft[:source].strip, remote("show", "main:#{@path}")
    assert_equal @base, git("rev-parse", "HEAD")
    assert_equal @draft, Posts.read(@draft[:path])
    refute File.exist?(@path)
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_unrelated_changes_preserved
  end

  def test_remote_advance_cannot_be_overwritten
    plan = prepare(@draft, "publish")
    git("clone", "-q", @remote, "../other")
    git("-C", "../other", "-c", "user.name=Another writer", "-c", "user.email=other@example.invalid",
      "commit", "--allow-empty", "-qm", "Another writer advanced main")
    git("-C", "../other", "push", "-q", "origin", "main")
    tip = remote("rev-parse", "main")
    refute_equal @base, tip
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_not_pushed(@draft, tip)
  end

  def test_push_rejection_does_not_lose_draft
    plan = prepare(@draft, "publish")
    reject_pushes
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_not_pushed(@draft)
  end

  def test_conflicting_push_url_invalidates_plan
    plan = prepare(@draft, "publish")
    elsewhere = File.expand_path("../elsewhere.git")
    git("clone", "-q", "--bare", @remote, elsewhere)
    git("remote", "set-url", "--push", "origin", elsewhere)
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_equal @base, git("--git-dir=#{elsewhere}", "rev-parse", "main")
    assert_not_pushed(@draft)
  end

  def test_even_duplicate_push_destinations_are_rejected
    plan = prepare(@draft, "publish")
    2.times { git("remote", "set-url", "--add", "--push", "origin", @remote) }
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_not_pushed(@draft)
  end

  def test_transport_allowlist_cannot_be_widened
    plan = prepare(@draft, "publish")
    ENV["GIT_ALLOW_PROTOCOL"] = ""
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_not_pushed(@draft)
  end

  def test_remote_helper_override_is_rejected
    plan = prepare(@draft, "publish")
    git("config", "remote.origin.vcs", "custom")
    error = assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_match(/origin/, error.message)
    assert_not_pushed(@draft)
  end

  def test_user_stages_selected_article_after_check
    local = Posts.ready(@draft[:path], @draft[:revision])
    plan = prepare(local, "publish")
    git("add", "--", @path)
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_equal @base, remote("rev-parse", "main")
    assert_equal local, Posts.read(@path)
    assert_equal local[:source].strip, git("show", ":#{@path}")
    assert_equal "unrelated staged text", git("show", ":#{OTHER}")
  end

  def test_local_edit_during_push_reports_accepted_commit_and_preserves_newer_draft
    plan = prepare(@draft, "publish")
    hook = File.join(@remote, "hooks", "post-receive")
    File.write(hook, "#!/bin/sh\nprintf 'late edit' >> '../writing desk/#{@draft[:path]}'\n")
    File.chmod(0o700, hook)
    result = @release.execute(plan[:token])
    refute_empty result[:warning]
    assert_equal result[:sha], remote("rev-parse", "main")
    assert_equal @draft[:source].strip, remote("show", "main:#{@path}")
    assert_equal @draft[:source] + "late edit", File.read(@draft[:path])
    refute File.exist?(@path)
    assert_unrelated_changes_preserved
  end

  def test_failed_unpublication_keeps_original_file
    published = @release.execute(prepare(@draft, "publish")[:token])
    plan = prepare(published[:post], "unpublish")
    reject_pushes
    assert_raises(Posts::Error) { @release.execute(plan[:token]) }
    assert_equal published[:post], Posts.read(@path)
    refute File.exist?(@draft[:path])
    assert_published(published, @base)
  end

  private

  def git(*args)
    out, err, status = Open3.capture3("git", "-c", "credential.helper=", *args)
    raise "Local test git failed: #{err}" unless status.success?
    out.strip
  end

  def remote(*args)
    git("--git-dir=#{@remote}", *args)
  end

  def reject_pushes
    hook = File.join(@remote, "hooks", "pre-receive")
    File.write(hook, "#!/bin/sh\nexit 1\n")
    File.chmod(0o700, hook)
  end

  def prepare(post, action)
    present = action != "unpublish"
    plan = @release.prepare(post[:path], post[:revision], present ? "publish" : "unpublish")
    assert_equal action, plan[:action]
    refute_empty plan[:token]
    assert_equal [post[:url], present], @release.target
    assert_equal present ? @original.merge(@path => post[:source]) : @original, @release.candidate
    assert_equal post, Posts.read(post[:path])
    plan
  end

  def assert_unrelated_changes_preserved
    assert_equal OTHER, git("diff", "--cached", "--name-only")
    assert_equal "unrelated staged text", git("show", ":#{OTHER}")
    assert_equal "unrelated unstaged text", File.read(OTHER)
    assert_equal @private, Posts.read(@private[:path])
  end

  def assert_published(result, parent, present: true)
    assert_equal result[:sha], remote("rev-parse", "main")
    assert_equal result[:sha], git("rev-parse", "HEAD")
    assert_equal parent, remote("rev-parse", "main^")
    assert_equal AUTHOR, remote("log", "-1", "--format=%an <%ae>", "main")
    assert_match(/Co-Authored-By: GPT [\d.]+ <codex@openai.com>\z/, remote("log", "-1", "--format=%B", "main"))
    assert_equal @path, remote("-c", "core.quotePath=false", "diff", "--name-only", parent, "main")
    assert_equal OLD.strip, remote("show", "main:#{OTHER}")
    if present
      assert_equal result[:post][:source].strip, remote("show", "main:#{@path}")
      assert_equal result[:post], Posts.read(@path)
    else
      assert_empty remote("ls-tree", "main", "--", @path)
    end
    assert_unrelated_changes_preserved
  end

  def assert_not_pushed(post, tip = @base)
    assert_equal tip, remote("rev-parse", "main")
    assert_equal @base, git("rev-parse", "HEAD")
    assert_equal post, Posts.read(post[:path])
    refute File.exist?(@path)
    assert_unrelated_changes_preserved
  end
end
