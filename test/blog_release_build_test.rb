# frozen_string_literal: true

require "minitest/autorun"
require_relative "../bin/blog_tools/release_build"

class BlogReleaseBuildTest < Minitest::Test
  Build = Blog::ReleaseBuild
  Error = Blog::Posts::Error
  URL = "/blog/2024/%E7%AC%94%E8%AE%B0/"

  def with_candidate
    Dir.mktmpdir("release-test-") do |tmp|
      site = File.join(tmp, "candidate source")
      Dir.mkdir(site)
      archive = File.join(tmp, "source.tar")
      system("git", "-c", "credential.helper=", "archive", "-o", archive, "HEAD", "--", ".", ":(exclude)_posts",
        chdir: Build::ROOT, exception: true)
      system("tar", "-xf", archive, "-C", site, exception: true)
      Dir.mkdir(File.join(site, "_posts"))
      yield site
    end
  end

  def test_chinese_post_in_both_production_builds
    with_candidate do |dir|
      File.write("#{dir}/_posts/2024-03-22-笔记.md", "---\nlayout: post\ntitle: 候选\n---\n\n试写\n")
      assert_equal({ pages: true, sites: true }, Build.check(dir, url: URL, present: true))
      assert_includes File.read("#{dir}/_site/index.html"), "GitHub Pages"
      assert_includes File.read("#{dir}/_site-sites/index.html"), "hosted on Sites"
      %w[_site _site-sites].each do |output|
        assert_includes File.read("#{dir}/#{output}/blog/2024/笔记/index.html"), "试写"
        refute File.exist?("#{dir}/#{output}/_posts")
      end
      assert_raises(Error) { Build.check(dir) } # Refuse to overwrite existing output.
    end
  end

  def test_removal_and_unexpected_missing_article
    with_candidate do |dir|
      assert_equal({ pages: true, sites: true }, Build.check(dir, url: URL, present: false))
    end
    with_candidate do |dir|
      error = assert_raises(Error) { Build.check(dir, url: URL, present: true) }
      assert_includes error.message, "未生成目标文章"
    end
  end

  def test_build_failure_does_not_leak_article_text
    with_candidate do |dir|
      File.write("#{dir}/_posts/2024-03-22-笔记.md", "---\nlayout: post\ntitle: 标题\n---\n\n[引用](/private-filename/)\n")
      error = assert_raises(Error) { Build.check(dir) }
      assert_includes error.message, "页面检查"
      refute_includes error.message, "private-filename"
      refute_includes error.message, dir
    end
  end

  def test_rejects_unsafe_targets_before_building
    assert_raises(Error) { Build.check(Build::ROOT) }
    Dir.mktmpdir do |tmp|
      assert_raises(Error) { Build.check(tmp, url: "/blog/2024/%2e%2e/", present: false) }
      assert_raises(Error) { Build.check(tmp, url: URL) }
      assert_empty Dir.children(tmp)
    end
  end
end
