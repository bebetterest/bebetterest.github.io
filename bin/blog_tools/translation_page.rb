# frozen_string_literal: true

require "cgi"
require "nokogiri"

module Blog
  # An extension-friendly, top-level article. Copy text and basic typography only.
  # Never embed the editor, site navigation, remote assets or scripts from the Markdown.
  module TranslationPage
    TAGS = %w[p div h1 h2 h3 h4 h5 h6 blockquote ul ol li dl dt dd strong em b i del s mark sup sub
              table thead tbody tfoot tr th td caption figure figcaption].freeze
    MATH = /\\\(.*?\\\)|\\\[.*?\\\]|\$\$.*?\$\$|\$(?!\s)[^$\n]+?(?<!\s)\$/m
    SKIP = 'class="notranslate" translate="no"'

    module_function

    def build(post)
      doc = Nokogiri::HTML5.parse(post.output)
      body = doc.at_css("#markdown-content")
      raise Posts::Error, "没有找到文章正文，请检查文章布局。" unless body

      title = CGI.escapeHTML(doc.at_css("h1.post-title")&.text || post.data["title"])
      # The site defaults to English even for Chinese articles. Let the extension
      # detect the text unless the author explicitly specified a language.
      lang = post.data["lang"].to_s
      lang_attr = %Q( lang="#{lang}") if lang.match?(/\A[a-zA-Z]{2,8}(?:-[a-zA-Z0-9]{1,8})*\z/)
      <<~HTML
        <!doctype html>
        <html#{lang_attr} dir="auto">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>#{title}</title>
          <style>
            :root { color-scheme: light dark; }
            body { margin: 0; background: #faf9f6; color: #272321; }
            main { max-width: 41rem; margin: auto; padding: clamp(2rem, 7vw, 5rem) 6vw 6rem; }
            article { font: 1.125rem/1.85 Georgia, "Songti SC", serif; overflow-wrap: anywhere; }
            h1, h2, h3, h4 { line-height: 1.35; margin: 1.7em 0 .65em; }
            h1 { font-size: clamp(1.9rem, 5vw, 2.75rem); margin-top: 0; }
            blockquote { border-left: 3px solid #913f4f; margin: 1.6em 0; padding-left: 1.1em; }
            pre, code { font: .9em/1.6 ui-monospace, monospace; background: #8881; }
            pre { padding: 1em; overflow: auto; }
            pre code { font-size: inherit; background: none; }
            table { display: block; overflow: auto; border-collapse: collapse; }
            td, th { padding: .4em .7em; border: 1px solid #8886; }
            hr { margin: 2em 0; border: 0; border-top: 1px solid #8886; }
            @media (prefers-color-scheme: dark) { body { background: #211f1e; color: #eeeae4; } }
          </style>
        </head>
        <body><main><article id="translation-article" translate="yes">
          <h1>#{title}</h1>
          #{content(body)}
        </article></main></body>
        </html>
      HTML
    end

    def content(node)
      return CGI.escapeHTML(node.text).gsub(MATH) { |m| "<span #{SKIP}>#{m}</span>" } if node.text?
      return "" unless node.element?
      return "" if node["hidden"] || node["aria-hidden"] == "true"
      return "" if %w[script style noscript template iframe object svg form nav button].include?(node.name)
      return "<#{node.name}>" if %w[br hr].include?(node.name)
      if %w[pre code kbd samp].include?(node.name)
        return "<#{node.name} #{SKIP}>#{CGI.escapeHTML(node.text)}</#{node.name}>"
      end

      inner = node.children.map { |child| content(child) }.join
      tag = TAGS.include?(node.name) ? node.name : "span"
      skip = node["translate"] == "no" || node.classes.include?("notranslate") || node.name == "math"
      return inner if tag == "span" && !skip
      "<#{tag}#{skip ? " #{SKIP}" : ""}>#{inner}</#{tag}>"
    end
  end
end
