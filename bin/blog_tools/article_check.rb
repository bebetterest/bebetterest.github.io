# frozen_string_literal: true

require "nokogiri"
require_relative "posts"

module Blog
  # Inspect the rendered article before the local reader removes active HTML.
  # Fenced code stays ordinary text. The site's own layout scripts live outside
  # the post header and Markdown content and remain the template's responsibility.
  module ArticleCheck
    module_function

    def check(html)
      doc = Nokogiri::HTML5.parse(html)
      body = doc.css("article.post-content #markdown-content")
      raise Posts::Error, "请检查文章的 HTML 结构。" unless body.size == 1
      doc.css(".post-header *, #markdown-content *").each do |element|
        active = %w[script iframe object embed base link meta style form].include?(element.name.downcase)
        active ||= element.attribute_nodes.any? do |attr|
          name = attr.name.downcase
          name.start_with?("on") || name == "srcdoc" ||
            (%w[href src action formaction].include?(name) && attr.value.delete("\u0000-\u0020").match?(/\A(?:javascript:|vbscript:|data:text\/html)/i))
        end
        raise Posts::Error, "文章含可执行内容或嵌入页面。请移除，示例代码请放入代码块。" if active
      end
    end
  end
end

Blog::ArticleCheck.check(File.read(ARGV.fetch(0))) if $PROGRAM_NAME == __FILE__
