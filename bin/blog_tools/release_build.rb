# frozen_string_literal: true

require "tmpdir"
require_relative "posts"

module Blog
  module ReleaseBuild
    TARGETS = {
      pages: ["GitHub Pages", "_config.yml", "_site"],
      sites: ["Sites", "_config.yml,_config.sites.yml", "_site-sites"]
    }.freeze
    ROOT = File.expand_path("../..", __dir__)

    module_function

    # The caller owns a fresh, trusted git archive and its lifetime. Build only
    # there, without changing the writing desk's cwd, Bundler or Jekyll state.
    def check(dir, url: nil, present: nil)
      dir = File.realpath(dir)
      if File.identical?(dir, ROOT) || File.exist?(File.join(dir, ".git"))
        raise Posts::Error, "请在独立的临时发布目录里检查。"
      end
      path = URI::DEFAULT_PARSER.unescape(url.to_s)
      unless (url.nil? && present.nil?) || ([true, false].include?(present) && path.valid_encoding? && path.match?(%r{\A/blog/\d{4}/#{Posts::SLUG}/\z}))
        raise Posts::Error, "待检查的文章网址或发布状态无效。"
      end

      Dir.mktmpdir("blog-build-") do |home|
        env = {
          "PATH" => ENV["PATH"], "HOME" => home, "TMPDIR" => home, "LANG" => "en_US.UTF-8",
          "JEKYLL_ENV" => "production", "BUNDLE_GEMFILE" => File.join(dir, "Gemfile"),
          "BUNDLE_PATH" => File.expand_path(ENV.fetch("BUNDLE_PATH", "vendor/bundle"), ROOT),
          "BUNDLE_FROZEN" => "true", "BUNDLE_DISABLE_VERSION_CHECK" => "true",
          "GIT_CONFIG_NOSYSTEM" => "1", "GIT_CONFIG_GLOBAL" => File::NULL, "GIT_TERMINAL_PROMPT" => "0"
        }
        TARGETS.each_value do |name, config, output|
          dest = File.join(dir, output)
          raise Posts::Error, "发布目录需要重新生成。" if File.exist?(dest) || File.symlink?(dest)

          run = lambda do |step, *args|
            # Build log lines may include full draft text and absolute paths.
            ok = system(env, RbConfig.ruby, "-S", "bundle", "exec", *args, chdir: dir, unsetenv_others: true,
              in: File::NULL, out: File::NULL, err: File::NULL)
            raise Posts::Error, "#{name} #{step}失败，请检查本机依赖、文章和站内链接。" unless ok
          end
          run.call("构建", "jekyll", "build", "--quiet", "--disable-disk-cache", "--strict_front_matter",
            "--config", config, "--destination", dest)
          run.call("页面检查", "ruby", "test/integration_personal_site.rb", dest)
          run.call("功能检查", "ruby", "test/integration_personal_features.rb")
          next unless url

          page = File.join(dest, path, "index.html")
          found = File.file?(page)
          raise Posts::Error, "#{name} 未生成目标文章，请检查日期和发布状态。" if present && !found
          raise Posts::Error, "#{name} 仍包含待下架文章。" if !present && found
          run.call("正文安全检查", "ruby", File.join(__dir__, "article_check.rb"), page) if present
        end
      end
      { pages: true, sites: true }
    rescue SystemCallError
      raise Posts::Error, "无法读取临时发布目录或运行本机构建工具。"
    end
  end
end
