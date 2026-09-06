# frozen_string_literal: true

require "webrick"
require "securerandom"
require_relative "access"
require_relative "reader"
require_relative "release"

module Blog
  class Server
    HOST = "127.0.0.1"
    WEB = File.join(__dir__, "web")

    def initialize(preview, port)
      raise ArgumentError, "请选择 1024 到 65535 之间的端口。" unless (1024..65_535).cover?(port)
      @release = Release.new
      @origin = "http://#{HOST}:#{port}"
      settings = { BindAddress: HOST, AccessLog: [], RequestTimeout: 5, Logger: WEBrick::Log.new($stderr, WEBrick::Log::WARN) }
      @editor = WEBrick::HTTPServer.new(**settings, Port: port)
      @editor.mount_proc("/") { |req, res| handle(req, res) }
      @reader = WEBrick::HTTPServer.new(**settings, Port: 0)
      @reader_url = "http://#{HOST}:#{@reader[:Port]}"
      @pages = Reader.new(preview, @origin, @reader_url)
      @reader.mount_proc("/") do |req, res|
        private_headers(res)
        @pages.serve(req, res)
      end
      @access = Access.new
    end

    def start(selected)
      @selected = selected&.dig(:path)
      %w[INT TERM].each { |sig| Signal.trap(sig) { @editor.shutdown } }
      worker = Thread.new { @reader.start }
      puts "本地写作台  #{@origin}/   ·   用写作台.app 或 bin/blog-open --port #{@editor[:Port]} 打开   ·   Ctrl+C 停止"
      $stdout.flush
      @editor.start
    ensure
      @reader.shutdown
      worker&.join
      @access.close
    end

    private

    def private_headers(res)
      res.keep_alive = false
      res["Cache-Control"] = "no-store"
      res["Referrer-Policy"] = "no-referrer"
      res["X-Content-Type-Options"] = "nosniff"
      res["Cross-Origin-Resource-Policy"] = "same-origin"
    end

    def reject(res, status = 403, message = "本机授权已失效。请保留修改，再从写作台应用打开。")
      res.status = status
      res.body = JSON.generate(error: message)
    end

    def handle(req, res)
      private_headers(res)
      res["Content-Security-Policy"] = "default-src 'self'; script-src 'self'; object-src 'none'; frame-src #{@reader_url}; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"
      res["X-Frame-Options"] = "DENY"
      res["Content-Type"] = "application/json; charset=utf-8"
      return reject(res) unless req["host"] == @origin.delete_prefix("http://")
      if req.request_method == "GET" && %w[/ /app.js /app.css /emoji.js /publish.js /icons.svg].include?(req.path)
        file = req.path == "/" ? "index.html" : req.path.delete_prefix("/")
        res["Content-Type"] = WEBrick::HTTPUtils.mime_type(file, WEBrick::HTTPUtils::DefaultMimeTypes) + "; charset=utf-8"
        res.body = File.binread(File.join(WEB, file))
        return
      end

      return reject(res) if req["origin"] && req["origin"] != @origin
      return reject(res) if req["sec-fetch-site"] && req["sec-fetch-site"] != "same-origin"
      if req.request_method == "GET" && req.path == "/api/health"
        res.body = JSON.generate(app: "yujianli-writing-desk", version: Access::VERSION, instance: @access.instance)
        return
      end
      exchange = req.request_method == "POST" && req.path == "/api/session"
      return reject(res) unless exchange || @access.authorized?(req["x-desk-session"])
      if req.request_method == "GET" && req.path == "/api/list"
        res.body = JSON.generate(posts: Posts.list, today: Date.today.iso8601, selected: @selected)
        return
      end
      if req.request_method == "GET" && req.path == "/api/trash"
        res.body = JSON.generate(items: Posts.trashed)
        return
      end
      return reject(res) unless req.request_method == "POST" && req["origin"] == @origin && req["content-type"] == "application/json"
      return reject(res, 413, "请缩小文稿后再试。") if req["transfer-encoding"] || !(1..12 * 1024 * 1024).cover?(req.content_length)
      data = JSON.parse(req.body.to_s)
      raise Posts::Error, "请求格式有误。" unless data.is_a?(Hash) && data.values.all? { |v| v.is_a?(String) }
      if exchange
        session = @access.exchange(data["ticket"])
        return reject(res) unless session
        res.body = JSON.generate(session: session)
      else
        res.body = JSON.generate(action(req.path, data))
      end
    rescue Posts::Error => e
      reject(res, e.is_a?(Posts::Conflict) ? 409 : 422, e.message)
    rescue JSON::ParserError, KeyError
      reject(res, 422, "请求格式有误。")
    rescue SystemCallError
      reject(res, 422, "无法访问本地文件，请检查文件权限和磁盘空间。")
    end

    def action(route, data)
      case route
      when "/api/stop"
        @editor.shutdown
        { stopped: true }
      when "/api/new"
        Posts.create(data.fetch("title"), slug: data["slug"], date: data["date"], source: data["source"])
      when "/api/trash"
        @pages.clear
        Posts.trash(data.fetch("path"), data.fetch("revision"))
      when "/api/recover"
        Posts.recover(data.fetch("id"))
      when "/api/unready"
        info = @release.info(data.fetch("path"))
        raise Posts::Error, "文章已在主分支中，请使用下架。" if info[:tracked]
        @pages.clear
        Posts.unready(data.fetch("path"), data.fetch("revision"))
      when "/api/publication"
        @release.info(data.fetch("path"))
      when "/api/prepare"
        @release.prepare(data.fetch("path"), data.fetch("revision"), data.fetch("operation"))
      when "/api/release"
        @pages.clear
        @release.execute(data.fetch("token"))
      when "/api/deployment"
        @release.status(data.fetch("sha"))
      when "/api/read"
        return Posts.read(data["path"]) if data["path"]
        { title: "从一段笔记开始", source: File.read(File.join(__dir__, "example.md")) }
      when "/api/save"
        Posts.save(data.fetch("path"), data.fetch("revision"), data.fetch("source"), mode: data.fetch("mode", "manual"))
      when "/api/history"
        { versions: Posts.history(data.fetch("path")) }
      when "/api/version"
        Posts.version(data.fetch("path"), data.fetch("id"))
      when "/api/restore"
        Posts.restore(data.fetch("path"), data.fetch("revision"), data.fetch("id"))
      when "/api/preview", "/api/check", "/api/translation"
        post = if data["path"]
                 Posts.read(data["path"])
               else
                 { path: "_drafts/#{Date.today}-writing-example.md" }
               end
        post = post.merge(source: data.fetch("source"))
        @pages.render(post, check: route == "/api/check", translate: route == "/api/translation")
      when "/api/ready"
        post = Posts.read(data.fetch("path"))
        raise Posts::Conflict, "文件已变化，请重新载入。" unless data.fetch("revision") == post[:revision]
        @pages.render(post, check: true)
        @pages.clear
        Posts.ready(post[:path], post[:revision])
      else
        raise WEBrick::HTTPStatus::NotFound
      end
    end
  end
end
