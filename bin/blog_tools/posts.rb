# frozen_string_literal: true

require "date"
require "digest/sha2"
require "json"
require "tempfile"
require "time"
require "uri"
require "yaml"
require_relative "history"
require_relative "recycle"

module Blog
  module Posts
    class Error < StandardError; end
    class Conflict < Error; end

    SLUG = /[\p{L}\p{Nd}][\p{L}\p{M}\p{Nd}_]*(?:-[\p{L}\p{M}\p{Nd}_]+)*/
    PATH = %r{\A(_drafts|_posts)/(\d{4}-\d{2}-\d{2})-(#{SLUG})\.md\z}
    HEADER = /\A---[ \t]*\r?\n(.*?)^---[ \t]*(?:\r?\n|\z)/m

    module_function

    def list
      %w[_drafts _posts].flat_map do |dir|
        next [] unless File.directory?(dir) && !File.symlink?(dir)
        Dir.glob("#{dir}/*.md").reverse.filter_map do |path|
          next unless PATH.match?(path)
          stat = File.lstat(path)
          next unless stat.file? && stat.nlink == 1
          read(path).except(:source)
        rescue Errno::ENOENT
          # The file moved during a list refresh.
          next
        end
      end
    end

    def read(path)
      validate_path(path)
      read_from(path, path)
    end

    def read_from(path, file)
      raise Error, "找不到文章，请刷新列表。" unless File.file?(file)
      source = File.open(file, File::RDONLY | File::NOFOLLOW, encoding: "UTF-8") do |io|
        stat = io.stat
        raise Error, "只支持独立的本地文件。" unless stat.file? && stat.nlink == 1
        io.read
      end
      raise Error, "请使用 UTF-8 编码。" unless source.valid_encoding?

      # Keep a broken front matter block editable after an external change.
      begin
        parse(path, source)
      rescue Error => e
        record(path, source, {}).merge(error: e.message)
      end
    end

    def parse(path, source)
      validate_path(path)
      record(path, source, metadata(source))
    end

    def create(title, slug: nil, date: nil, source: nil)
      title = title.to_s.strip
      raise Error, "请输入标题。" if title.empty?
      date = Date.today.iso8601 if date.to_s.empty?
      raise Error, "日期格式应为 YYYY-MM-DD。" unless /\A\d{4}-\d{2}-\d{2}\z/.match?(date.to_s)
      slug = title.downcase.gsub(/[^\p{L}\p{M}\p{Nd}]+/, "-").delete_prefix("-").delete_suffix("-") if slug.to_s.empty?
      raise Error, "请用文字、数字、短横或下划线填写网址短名。" unless /\A#{SLUG}\z/.match?(slug)
      path = "_drafts/#{date}-#{slug}.md"
      raise Error, "文件名过长，请填写更短的网址短名。" if File.basename(path).bytesize > 255
      validate_path(path)
      source ||= "---\nlayout: post\ntitle: #{JSON.generate(title)}\ndescription: \"\"\ntags: []\ncategories: []\n---\n\n"
      post = parse(path, source)
      locked do
        check_draft_name(path)
        unique_url!(post)
        Dir.mkdir("_drafts", 0o700) unless File.directory?("_drafts")
        write(post, create: true)
      end
    end

    def save(path, revision, source, mode: "manual")
      raise Error, "不支持此保存模式。" unless %w[manual auto].include?(mode)
      locked { replace(current(path, revision), source, mode) }
    end

    def history(path)
      locked do
        read(path)
        History.list(path)
      end
    end

    def version(path, id)
      locked do
        read(path)
        History.version(path, id)
      end
    end

    def restore(path, revision, id)
      locked do
        previous = current(path, revision)
        replace(previous, History.version(path, id).fetch(:source), "restore")
      end
    end

    def replace(previous, source, reason)
      post = parse(previous[:path], source)
      return previous if post[:revision] == previous[:revision]

      unique_url!(post) if previous[:url] != post[:url]
      History.archive(previous, reason)
      write(post, revision: previous[:revision])
    end

    def validate_renderable(post)
      raise Error, post[:error] if post[:error]
      source = post.fetch(:source)
      data = metadata(source)
      validate_yaml_structure(source[HEADER, 1])
      # Layouts and plugins still run when Liquid is disabled in the body.
      # Scholar accepts per-page configuration, including files and templates.
      raise Error, "写作台仅支持 layout: post。" unless data["layout"] == "post"
      field = %w[scholar redirect _styles].find { |name| data.key?(name) }
      raise Error, "请移除 YAML 中的 #{field} 字段后再预览或发布。" if field
      if data["render_with_liquid"] != false && (source.include?("{{") || source.include?("{%"))
        raise Error, "文稿含 Liquid 模板标记。请先在 YAML 中添加 render_with_liquid: false，再预览或发布。"
      end
      data
    end

    # Psych and Jekyll's SafeYAML must agree on the front matter. Check the
    # syntax tree because duplicate and merged keys are lost in the loaded Hash.
    def validate_yaml_structure(header)
      if header.match?(/^(?:---|\.\.\.)(?:\s|$)/)
        raise Error, "请只用一对 --- 包围 YAML，移除多余的分隔符。"
      end
      Psych.parse(header).root.each do |node|
        raise Error, "请移除 YAML 中的类型标签、锚点和别名。" if node.tag || node.anchor
        next unless node.mapping?

        seen = {}
        node.children.each_slice(2) do |key, _|
          unless key.scalar? && !key.value.strip.empty? && !(key.plain && key.value.match?(/\A(?:~|null)\z/i))
            raise Error, "请使用非空的 YAML 字段名。"
          end
          raise Error, "请展开 YAML 合并字段，直接填写各项属性。" if key.value == "<<"
          raise Error, "YAML 字段重复，请检查第 #{key.start_line + 2} 行。" if seen[key.value]
          seen[key.value] = true
        end
      end
    end
    private_class_method :validate_yaml_structure

    def validate_publishable(post)
      data = validate_renderable(post)
      # A last, deliberately narrow check of both metadata and text. Never
      # include a match in error messages, even in local logs.
      if post[:source].match?(/-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----|\b(?:gh[pousr]_[a-zA-Z0-9]{36,}|github_pat_[a-zA-Z0-9_]{60,}|sk-[a-zA-Z0-9_-]{40,})\b/)
        raise Error, "检测到疑似私钥或访问令牌，请先从文稿中移除。"
      end
      raise Error, "文章正文不能为空。" if post[:source].sub(HEADER, "").strip.empty?
      raise Error, "请先移除 published: false 或 draft: true。" if data["published"].to_s == "false" || data["draft"].to_s == "true"
      raise Error, "请检查文章日期，未来的文章暂不能转入正式目录。" if Time.parse((data["date"] || post[:date]).to_s) > Time.now
      unique_url!(post)
    end

    def ready(path, revision)
      locked do
        post = current(path, revision)
        raise Error, "只能将草稿移入文章目录。" unless path.start_with?("_drafts/")
        validate_publishable(post)
        change_directory(post, "_posts")
      end
    end

    def validate_path(path)
      match = PATH.match(path.to_s)
      raise Error, "请使用 _drafts/ 或 _posts/ 下的 YYYY-MM-DD-slug.md 文件。" unless match
      raise Error, "不支持符号链接。" if File.symlink?(match[1]) || File.symlink?(path)
      Date.iso8601(match[2])
    rescue Date::Error
      raise Error, "文件名中的日期无效。"
    end

    def metadata(source)
      header = source.match(HEADER)
      raise Error, "请用两行 --- 包围文件开头的 YAML。" unless header
      data = YAML.safe_load(header[1], permitted_classes: [Date, Time])
      unless data.is_a?(Hash) && %w[layout title].all? { |key| data[key].is_a?(String) && !data[key].strip.empty? }
        raise Error, "请填写 layout 和 title，标题可用双引号包围。"
      end
      data
    rescue Psych::Exception => e
      raise Error, "YAML 格式有误 · #{e.message}"
    end

    def record(path, source, data)
      _, date, slug = PATH.match(path).captures
      date = Time.parse(data["date"].to_s).to_date.iso8601 if data["date"]
      slug = data.fetch("slug", slug)
      raise Error, "请检查 slug 字段。" unless slug.is_a?(String) && /\A#{SLUG}\z/.match?(slug)
      url = "/blog/#{date[0, 4]}/#{URI::DEFAULT_PARSER.escape(slug)}/"
      raise Error, "请使用本站默认网址格式，移除 permalink 字段。" if data["permalink"] && data["permalink"] != url
      { path: path, title: data.fetch("title", slug), date: date, url: url, source: source, revision: Digest::SHA256.hexdigest(source) }
    rescue ArgumentError
      raise Error, "请检查 date 字段。"
    end

    def unique_url!(post)
      duplicate = list.find { |p| p[:path] != post[:path] && p[:url].casecmp?(post[:url]) }
      raise Error, "网址与 #{duplicate[:path]} 重复，请换一个短名。" if duplicate
    end

    def current(path, revision)
      post = read(path)
      raise Conflict, "文件已被修改，请保留当前内容后重新载入。" unless post[:revision] == revision
      post
    end

    # Serialize revision checks and writes across both the CLI and the editor.
    def locked
      File.open(".") do |lock|
        lock.flock(File::LOCK_EX)
        yield
      end
    rescue Errno::EEXIST
      raise Error, "文件已存在，请换一个短名。"
    end

    def write(post, create: false, revision: nil)
      path = post[:path]
      Tempfile.create([".blog-", ".tmp"], File.dirname(path)) do |file|
        file.write(post[:source])
        unless create
          mask = path.start_with?("_drafts/") ? 0o600 : 0o777
          file.chmod(File.lstat(path).mode & mask)
        end
        file.close
        if create
          File.link(file.path, path)
        else
          # External editors need not honor the local lock. Recheck after archiving.
          current(path, revision)
          File.rename(file.path, path)
        end
      end
      post
    end

    private_class_method :read_from, :metadata, :record, :unique_url!, :current, :locked, :write, :replace
  end
end
