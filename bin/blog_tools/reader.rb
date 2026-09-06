# frozen_string_literal: true

require "nokogiri"
require "securerandom"
require "webrick"
require "digest/sha2"
require_relative "translation_page"

module Blog
  # Separate origin, no file server, no editor credentials. Each link grants
  # temporary access to one snapshot, never to a subsequent draft.
  class Reader
    TTL = 15 * 60
    ASSET = %r{\Aassets/.+\.(?:css|png|webp|avif|jpe?g|gif|svg|ico|woff2?|ttf|mp[34]|webm|ogg|wav)\z}i
    MIME = WEBrick::HTTPUtils::DefaultMimeTypes.merge("woff2" => "font/woff2", "woff" => "font/woff",
      "avif" => "image/avif", "webp" => "image/webp", "svg" => "image/svg+xml").freeze

    def initialize(preview, origin, url)
      @preview = preview
      @origin = origin
      @url = url
      @lock = Mutex.new
    end

    def clear
      @lock.synchronize do
        revoke
        @preview.clear
      end
    end

    def render(post, check: false, translate: false)
      @lock.synchronize do
        identity = [post[:path], Digest::SHA256.hexdigest(post[:source])]
        revoke if @identity != identity
        page = @preview.render(post, check: check) do |rendered|
          @translation = ["/translate/#{SecureRandom.hex(24)}", TranslationPage.build(rendered), Time.now + TTL] if translate
        end
        @identity = identity
        @prefix = "/preview/#{SecureRandom.hex(24)}/" unless @prefix && Time.now < @expires
        @expires = Time.now + TTL
        return { url: @url + @translation.first } if translate
        { url: @url + @prefix + page.delete_prefix("/"), blog: @url + @prefix + "blog/" }
      rescue StandardError
        revoke
        raise
      end
    end

    def serve(req, res)
      res["X-DNS-Prefetch-Control"] = "off"
      res["X-Robots-Tag"] = "noindex, nofollow"
      res["Content-Security-Policy"] = "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"
      return missing(res) unless %w[GET HEAD].include?(req.request_method) && req["host"] == @url.delete_prefix("http://")

      @lock.synchronize do
        @translation = nil if @translation && Time.now >= @translation.last
        if @translation && req.path == @translation.first
          res["Content-Type"] = "text/html; charset=utf-8"
          res.body = @translation[1]
          return
        end
        return missing(res) unless @prefix && Time.now < @expires && req.path.start_with?(@prefix)
        path = req.path.delete_prefix(@prefix)
        path += "index.html" if path.empty? || path.end_with?("/")
        html = path == "index.html" || (path.start_with?("blog/") && path.end_with?("/index.html"))
        return missing(res) unless (html || ASSET.match?(path)) && !path.split("/").intersect?(%w[. ..])
        root = File.realpath(@preview.output)
        file = File.join(root, path)
        return missing(res) unless File.realpath(file).start_with?(root + "/")
        bytes = File.open(file, File::RDONLY | File::NOFOLLOW | File::NONBLOCK) do |io|
          return missing(res) unless io.stat.file? && io.stat.nlink == 1
          io.binmode.read
        end
        if html
          res["Content-Type"] = "text/html; charset=utf-8"
          nonce = SecureRandom.hex(24)
          res["Content-Security-Policy"] = "default-src 'none'; script-src 'nonce-#{nonce}'; " \
            "style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self' data:; media-src 'self'; " \
            "form-action 'none'; base-uri 'none'; frame-ancestors #{@origin}"
          res.body = local_html(bytes, nonce)
        else
          res["Content-Type"] = WEBrick::HTTPUtils.mime_type(file, MIME)
          res.body = bytes
        end
      end
    rescue SystemCallError, ArgumentError
      missing(res)
    end

    private

    def revoke
      @identity = @prefix = @translation = nil
    end

    def missing(res)
      res.status = 404
      res["Content-Type"] = "text/plain; charset=utf-8"
      res.body = "本地预览已失效，请回到写作台重新预览。"
    end

    def local_html(bytes, nonce)
      doc = Nokogiri::HTML5.parse(bytes, nil, "UTF-8")
      doc.css("script, iframe, object, embed, base, meta[http-equiv], link:not([rel=stylesheet]), noscript").remove
      doc.css("*").each do |element|
        element.attribute_nodes.each do |attr|
          case attr.name.downcase
          when /\Aon/, "srcset", "action", "formaction", "ping", "nonce", "autofocus", "download"
            attr.remove
          when "href", "src", "poster"
            value = attr.value.strip
            if value.start_with?("/") && !value.start_with?("//")
              attr.value = @prefix + value.delete_prefix("/")
            elsif !value.start_with?("#", "data:image/", "./", "../") && value.match?(%r{\A/|:})
              attr.remove
            end
          end
        end
      end
      script = Nokogiri::XML::Node.new("script", doc)
      script["nonce"] = nonce
      script.content = <<~JS
        if (parent !== window) {
          const desk = "#{@origin}";
          const range = () => document.documentElement.scrollHeight - innerHeight;
          addEventListener("message", event => {
            const position = event.data?.previewPosition;
            if (event.source === parent && event.origin === desk && Number.isFinite(position))
              scrollTo({top: position * range(), behavior: "instant"});
          });
          addEventListener("scroll", () => {
            if (range() > 0) parent.postMessage({previewPosition: scrollY / range()}, desk);
          }, {passive: true});
        }
      JS
      doc.at_css("body").add_child(script)
      doc.to_html
    end
  end
end
