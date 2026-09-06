# frozen_string_literal: true

require "tmpdir"
require "open3"
require "fileutils"
require "find"
require "jekyll"
require_relative "article_check"

module Blog
  # Keep the entire preview outside the checkout, including the feed and archives.
  # Only the selected draft is staged alongside real posts, never all drafts.
  class Preview
    attr_reader :output

    def initialize(dir)
      @lock = Mutex.new
      @source = File.join(dir, "source")
      @output = File.join(dir, "site")
      @posts = File.join(@source, "_posts")
      Dir.mkdir(@source, 0o700)
      Dir.mkdir(@output, 0o700)
      copy_files(snapshot("_config.yml", "_data", "_pages", "_plugins", "_bibliography", "robots.txt"))
      ENV["JEKYLL_ENV"] = "production"
      Jekyll::PluginManager.require_from_bundler
      config = Jekyll.configuration(
        "source" => @source, "destination" => @output, "quiet" => true,
        "disable_disk_cache" => true, "strict_front_matter" => true
      )
      # The writing desk needs neither external posts nor downloads. The JSON
      # generator can also open files relative to the original checkout.
      config["external_sources"] = []
      config["jekyll_get_json"] = []
      config.fetch("third_party_libraries")["download"] = false
      @site = Jekyll::Site.new(config)
    end

    def clear
      @lock.synchronize { clear_copy }
    end

    def render(post, check: false)
      @lock.synchronize do
        clear_copy if @selected != post&.fetch(:path)
        refresh_assets
        target = stage_posts(post)
        # Future-dated drafts are previewable, but the preflight uses the real publication clock.
        @site.future = !check && post && post[:path].start_with?("_drafts/")
        @site.process
        urls = @site.posts.docs.map(&:url)
        raise Posts::Error, "有文章网址重复，请检查同年的文件名。" unless urls.uniq.size == urls.size

        url = "/blog/"
        if post
          rendered = @site.posts.docs.find { |p| p.path == target }
          raise Posts::Error, "文章未生成，请检查日期、文件名和 published 设置。" unless rendered
          url = rendered.url
          raise Posts::Error, "文章地址不符合本站格式。" unless url.match?(%r{\A/blog/\d{4}/[^/]+/\z})
          ArticleCheck.check(rendered.output) if check
          # Capture this exact render before another tab can rebuild the shared site.
          yield rendered if block_given?
        end
        validate! if check
        @selected = post&.fetch(:path)
        url
      rescue Posts::Error
        clear_copy
        raise
      rescue StandardError
        clear_copy
        raise Posts::Error, "构建失败，请检查文章格式、站点配置和本地资源。"
      end
    end

    private

    def clear_copy
      FileUtils.rm_r(@output) if File.exist?(@output)
      FileUtils.rm_r(@posts) if File.exist?(@posts)
      @selected = nil
    end

    def stage_posts(post)
      FileUtils.rm_r(@posts) if File.exist?(@posts)
      Dir.mkdir(@posts, 0o700)
      if File.exist?("_posts") || File.symlink?("_posts")
        snapshot("_posts").each_key do |path|
          next if path == post&.fetch(:path) || File.basename(path).start_with?(".")
          article = Posts.read(path)
          Posts.validate_renderable(article)
          File.write(File.join(@source, path), article.fetch(:source))
        end
      end
      return unless post

      Posts.validate_renderable(Posts.parse(post[:path], post[:source]))
      target = File.join(@posts, File.basename(post[:path]))
      raise Posts::Error, "同名文章已经存在，请更换草稿文件名。" if File.exist?(target)

      File.write(target, post[:source])
      target
    end

    # Inspect hidden descendants too. Recheck the opened file before copying.
    def snapshot(*roots)
      raise Posts::Error, "预览目录不支持符号链接。" if roots.any? { |path| File.symlink?(path) }
      files = {}
      Find.find(*roots, ignore_error: false) do |path|
        stat = File.lstat(path)
        next if stat.directory?
        files[path] = file_signature(stat)
      end
      files
    end

    def file_signature(stat)
      raise Posts::Error, "预览只支持独立的普通文件，请移除链接或特殊文件。" unless stat.file? && stat.nlink == 1
      [stat.dev, stat.ino, stat.size, stat.mtime, stat.ctime]
    end

    def copy_files(files)
      files.each do |path, signature|
        File.open(path, File::RDONLY | File::NOFOLLOW | File::NONBLOCK) do |input|
          raise Posts::Error, "站点资源在复制时已变动，请重新预览。" unless file_signature(input.stat) == signature
          target = File.join(@source, path)
          FileUtils.mkdir_p(File.dirname(target))
          File.open(target, "wb", 0o600) { |out| IO.copy_stream(input, out) }
        end
      end
    end

    def refresh_assets
      files = snapshot("assets")
      return if @assets == files
      @assets = nil
      FileUtils.rm_rf(File.join(@source, "assets"))
      copy_files(files)
      @assets = files
    end

    def validate!
      script = File.expand_path("test/integration_personal_site.rb")
      log, status = Open3.capture2e(RbConfig.ruby, "-rbundler/setup", script, @output, chdir: @source)
      return if status.success?

      error = log.lines.find { |line| line.start_with?("FAIL:") }
      raise Posts::Error, "站点检查未通过 · #{error&.strip || "请检查站点配置和本地资源。"}"
    end
  end
end
