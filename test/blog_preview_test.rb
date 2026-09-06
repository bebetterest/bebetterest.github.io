# frozen_string_literal: true

require "minitest/autorun"
require "open3"
require "fileutils"
require "tmpdir"

class BlogPreviewTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  # Keep Bundler, Jekyll's global plugin registry and the test checkout isolated
  # from the Ruby-only editor tests. Never copy the author's posts or drafts.
  def with_preview(script)
    Dir.mktmpdir("blog-preview-test-") do |dir|
      inputs = %w[_config.yml _data _pages _plugins _bibliography robots.txt assets test/integration_personal_site.rb]
      FileUtils.mkdir_p(File.join(dir, "test"))
      inputs.each { |path| FileUtils.cp_r(File.join(ROOT, path), File.join(dir, path)) }
      Dir.mkdir(File.join(dir, "_posts"))
      env = { "BUNDLE_GEMFILE" => File.join(ROOT, "Gemfile"), "BUNDLE_FROZEN" => "true" }
      log, status = Open3.capture2e(env, RbConfig.ruby, "-rbundler/setup", "-I#{ROOT}/bin", "-rblog_tools/posts",
        "-rblog_tools/preview", "-e", script, chdir: dir)
      assert status.success?, log
    end
  end

  def test_one_selected_draft_at_a_time_and_explicit_clear
    with_preview <<~'RUBY'
      desk = Blog::Preview.new(Dir.pwd)
      config = desk.instance_variable_get(:@site).config
      abort "external generators active" unless config["external_sources"] == [] && config["jekyll_get_json"] == [] &&
        config.dig("third_party_libraries", "download") == false

      first = Blog::Posts.create("One", date: "2024-01-01")
      second = Blog::Posts.create("Two", date: "2024-01-02")
      first[:source] += "第一篇正文"
      second[:source] += "第二篇正文"
      first_page = "site/blog/2024/one/index.html"
      second_page = "site/blog/2024/two/index.html"
      desk.render(first, check: true)
      abort "wrong draft" unless File.read(first_page).include?("第一篇正文")
      abort "unselected draft staged" if File.exist?(second_page) || File.exist?("source/_posts/2024-01-02-two.md")

      desk.render(second)
      abort "stale preview" if File.exist?(first_page) || File.read("site/blog/index.html").include?("One")
      abort "missing replacement" unless File.read(second_page).include?("第二篇正文")
      desk.clear
      abort "preview retained" if File.exist?("site") || File.exist?("source/_posts")
    RUBY
  end

  def test_literal_examples_and_other_local_posts_are_checked
    with_preview <<~'RUBY'
      desk = Blog::Preview.new(Dir.pwd)
      draft = Blog::Posts.create("Two", date: "2024-01-02")
      draft[:source] += "{{ page.title }}"
      literal = draft.merge(source: draft[:source].sub("layout: post", "layout: post\nrender_with_liquid: false"))
      desk.render(literal)
      abort "template expanded" unless File.read("site/blog/2024/two/index.html").include?("{{ page.title }}")

      [draft, nil].each do |selected|
        File.write("_posts/2024-01-01-one.md", draft[:source]) unless selected
        begin
          desk.render(selected)
          abort "unchecked Liquid"
        rescue Blog::Posts::Error => e
          raise unless e.message.include?("render_with_liquid")
        end
        abort "failed render retained a copy" if File.exist?("site") || File.exist?("source/_posts")
      end
      File.write("_posts/2024-01-01-one.md", literal[:source])
      desk.render(nil)
      abort "failed to recover" unless File.exist?("site/blog/2024/one/index.html")
    RUBY
  end

  def test_embedded_content_fails_final_check_but_code_samples_pass
    with_preview <<~'RUBY'
      desk = Blog::Preview.new(Dir.pwd)
      post = Blog::Posts.create("Local", date: "2024-02-01")
      markup = "<iframe title='example'></iframe>"
      desk.render(post.merge(source: post[:source] + "~~~html\n#{markup}\n~~~\n"), check: true)
      begin
        desk.render(post.merge(source: post[:source] + markup), check: true)
        abort "unchecked embed"
      rescue Blog::Posts::Error => e
        raise unless e.message.include?("嵌入页面")
      end
    RUBY
  end

  def test_rejects_links_even_in_hidden_subdirectories
    with_preview <<~'RUBY'
      def expect_link_error
        yield
        abort "link accepted"
      rescue Blog::Posts::Error => e
        raise unless e.message.include?("链接")
      end

      File.write("fixture.txt", "test only")
      File.symlink(File.expand_path("fixture.txt"), "_data/extra.yml")
      Dir.mktmpdir { |tmp| expect_link_error { Blog::Preview.new(tmp) } }
      File.unlink("_data/extra.yml")
      desk = Blog::Preview.new(Dir.pwd)
      desk.render(nil)
      %w[assets _posts].each do |dir|
        folder = "#{dir}/.hidden"
        Dir.mkdir(folder)
        path = "#{folder}/extra.txt"
        File.symlink(File.expand_path("fixture.txt"), path)
        expect_link_error { desk.render(nil) }
        File.unlink(path)
        File.link("fixture.txt", path)
        expect_link_error { desk.render(nil) }
        File.unlink(path)
      end
      abort "old preview retained" if File.exist?("site")
    RUBY
  end

  def test_reader_only_serves_current_links_and_expires_even_when_idle
    with_preview <<~'RUBY'
      require "blog_tools/reader"
      preview = Blog::Preview.new(Dir.pwd)
      reader = Blog::Reader.new(preview, "http://127.0.0.1:4020", "http://127.0.0.1:4021")
      request = Struct.new(:request_method, :path, :host)
      response = Struct.new(:status, :body) do
        def []=(name, value)
          (@headers ||= {})[name] = value
        end
      end
      read = lambda do |url, host = "127.0.0.1:4021"|
        res = response.new(200)
        reader.serve(request.new("GET", URI(url).path, host), res)
        res
      end
      post = Blog::Posts.create("One", date: "2024-01-01")
      post[:source] += "A paragraph.\n\n![external](https://example.invalid/photo.png)\n\n<iframe title='example'></iframe>"
      page = reader.render(post)
      translation = reader.render(post, translate: true)
      html = read.call(page[:url])
      abort "reader not available" unless html.status == 200 && html.body.include?("A paragraph.")
      abort "unexpected active content" if html.body.include?("<iframe") || html.body.include?('src="https:')
      abort "translation not available" unless read.call(translation[:url]).status == 200
      abort "host mismatch accepted" unless read.call(page[:url], "localhost:4021").status == 404
      now = Time.now
      Time.define_singleton_method(:now) { now + Blog::Reader::TTL + 1 }
      [page[:url], page[:blog], translation[:url]].each do |url|
        abort "stale link accepted" unless read.call(url).status == 404
      end
      latest = reader.render(post)
      abort "expired link revived" if latest[:url] == page[:url]
      reader.clear
      abort "cleared link accepted" unless read.call(latest[:url]).status == 404
    RUBY
  end
end
