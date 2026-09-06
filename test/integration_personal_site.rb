# Run after Jekyll builds: bundle exec ruby test/integration_personal_site.rb [destination]
require "jekyll"
require "nokogiri"
require "uri"

root = File.expand_path(ARGV.fetch(0, "_site"))
def check(condition, message)
  abort "FAIL: #{message}" unless condition
end

def check_optional_assets(doc, file, data)
  unless data["math"] || data["pseudocode"]
    check(doc.css('script#MathJax-script, script[src*="/al_math/js/mathjax-setup.js"]').empty?, "unused math assets on #{file}")
  end
  unless data.dig("images", "medium_zoom")
    check(doc.css('script[src*="medium-zoom"], script[src*="/al_img_tools/js/zoom.js"]').empty?, "unused zoom assets on #{file}")
  end
  (%w[academicons scholar-icons] - Array(data["icon_sets"])).each do |name|
    check(doc.css(%(link[href*="#{name}"])).empty?, "unused #{name} on #{file}")
  end
end

# Let Jekyll apply its publication dates, front matter and slugs. Never derive the
# allowlist from the output being checked, including the generated sitemap.
site = Jekyll::Site.new(Jekyll.configuration("quiet" => true, "disable_disk_cache" => true, "destination" => root))
site.read
posts = site.posts.docs.sort_by(&:date).reverse
post_data = posts.to_h { |post| [post.url, post.data] }
check(post_data.size == posts.size, "multiple posts share a permalink")
posts.each do |post|
  check(post.url.match?(%r{\A/blog/\d{4}/[^/]+/\z}), "unexpected post permalink: #{post.url}")
end

pages = site.pages.to_h { |page| [page.url, page.data] }
per_page = pages.fetch("/blog/").fetch("pagination").fetch("per_page")
listed = posts.reject { |post| post.data["hidden"] }
indexes = ["/blog/"] + (2..listed.size.fdiv(per_page).ceil).map { |n| "/blog/page/#{n}/" }
archives = posts.map { |post| "/blog/#{post.date.year}/" }
{ "tag" => site.tags, "category" => site.categories }.each do |type, groups|
  groups.each_key { |name| archives << "/blog/#{type}/#{Jekyll::URL.escape_path(Jekyll::Utils.slugify(name))}/" }
end

urls = ["/", "/404.html"] + indexes + archives.uniq + post_data.keys
paths = urls.to_h do |url|
  path = Jekyll::URL.unescape_path(url).delete_prefix("/")
  [url, url.end_with?("/") ? "#{path}index.html" : path]
end
files = Dir.glob("**/*", File::FNM_DOTMATCH, base: root).select { |p| !p.start_with?("assets/") && File.file?(File.join(root, p)) }
extra = files - paths.values - %w[feed.xml sitemap.xml robots.txt CNAME .nojekyll]
missing = paths.values - files
check(extra.empty?, "unexpected published files: #{extra.join(', ')}")
check(missing.empty?, "missing pages: #{missing.join(', ')}")

home = Nokogiri::HTML(File.read("#{root}/index.html"))
rss = home.at_css('a[aria-label="RSS"]')&.[]("href")
check(rss&.match?(%r{\A/(?:[^/]+/)*feed\.xml\z}), "missing or invalid site-relative RSS link")
base = rss.delete_suffix("/feed.xml")
origin = "https://liyujian.cn#{base}"
description = site.config.fetch("description")
check(!description.empty? && !description.match?(/playthings/i), "missing or outdated site description")
['meta[name="description"]', 'meta[property="og:description"]', 'meta[name="twitter:description"]'].each do |selector|
  check(home.at_css(selector)&.[]("content") == description, "homepage #{selector} mismatch")
end

blog_links = []
paths.each do |url, file|
  doc = url == "/" ? home : Nokogiri::HTML(File.read(File.join(root, file)))
  if indexes.include?(url)
    empty = doc.at_css(".blog-empty")
    if posts.empty?
      check(empty&.text&.strip == "No posts yet. Notes will appear here.", "blog empty state missing")
    else
      check(!empty, "blog empty state still present on #{url}")
    end
    blog_links.concat(doc.css(".post-list a.post-title").map { |a| a["href"].to_s })
  end

  check_optional_assets(doc, file, post_data[url] || pages[url] || {})
  check(doc.at_css('link[rel="canonical"]')&.[]("href") == "#{origin}#{url}", "canonical domain mismatch on #{file}")
  check(doc.at_css('meta[property="og:url"]')&.[]("content") == "#{origin}#{url}", "Open Graph domain mismatch on #{file}")
  doc.css("[src],[data-src],[data-original],a[href],link[href]").each do |node|
    link = node["src"] || node["data-src"] || node["data-original"] || node["href"]
    next unless link&.start_with?("#{base}/") && !link.start_with?("//")
    relative = URI::DEFAULT_PARSER.unescape(link.delete_prefix("#{base}/").split(/[?#]/).first.to_s)
    target = File.expand_path(relative, root)
    check(target == root || target.start_with?("#{root}/"), "local link escapes site")
    check(File.file?(target) || File.file?(File.join(target, "index.html")), "missing local target on #{file}: #{relative}")
  end
end

expected_links = listed.map { |post| post.data["redirect"] || "#{base}#{post.url}" }
check(blog_links.sort == expected_links.sort, "blog listing must link to every listed post exactly once across all pages")

greeting = "Happy to meet c, wang, tensor, peixin, ziv... (Doomed without you all 💣)."
rainbow = home.at_css(".happy-rainbow")
check(home.css(".happy-rainbow").size == 1 && rainbow.text == greeting, "the complete Tencent greeting must be rainbow-colored")
check(rainbow.css("span").map(&:text).join == greeting, "rainbow characters must preserve the greeting, spaces and emoji")
check(rainbow.parent.text.include?("(Doomed without you all 💣). We contributed"), "the greeting needs a sentence break before the next sentence")
check(rainbow.parent.text.end_with?("We contributed to an llm-powered chat npc in a game and it's online."), "Tencent description suffix changed")

site.data.fetch("official_bibtex").each do |key, source|
  code = home.at_css("##{key} .bibtex code")
  check(code && code.text == source.fetch("bibtex"), "official citation mismatch: #{key}")
end
check(home.css(".publications a").none? { |a| a.text.strip == "DOI" }, "DOI button reappeared")
spell_title = home.at_css("#li2023spell .title")
check(spell_title&.text == "SPELL: Semantic Prompt Evolution based on a LLM", "SPELL title wording must remain intact")
check(spell_title.css("s").map(&:text) == ["a"], "only the article a in the displayed SPELL title should be struck through")
check(home.css(".publications .title s").size == 1, "strikethrough must not affect other publication titles")

check(home.css(".post > header.profile-header [data-portrait-card]").size == 1, "portrait must be in the initial header")
check(home.css(".post > header.profile-header .profile-intro .intro-links").size == 1, "intro must be in the initial header")
motto = home.at_css(".post > header.profile-header .profile-intro .personal-motto")
check(motto && motto.css("a").map { |a| [a.text, a["href"]] } == [
  ["we are all trying here", "https://en.wikipedia.org/wiki/We_Are_All_Trying_Here"],
  ["do not let your fire go out, spark by irreplaceable spark", "https://plato.stanford.edu/entries/ayn-rand/"]
], "the original linked mottos must remain in the initial intro")
check(motto.element_children.map(&:name) == %w[p p], "the two quotes must be separate paragraphs with independent borders")
check(motto.css("br").empty?, "quote spacing must not depend on a line break")
check(home.css("#navbar > .container > .about-download").size == 1, "downloads must be in the initial navigation")
check(home.at_css("head style[data-personal-style]"), "homepage styles must precede body rendering")
portraits = home.css(".portrait-panel img")
portrait_count = site.data.fetch("portraits").size
check(portraits.size == portrait_count && portraits.count { |img| img["src"] } == 1, "only the default portrait should load initially")
check(portraits.drop(1).all? { |img| img["data-src"] && !img["srcset"] }, "secondary portraits must load on interaction")
check(home.at_css(".portrait-expand")["href"].end_with?("/prof_pic_pixel.png"), "initial original-image link mismatch")
check(home.at_css('.portrait-panel[data-label="GPT Image"]')["data-original"].end_with?("/prof_pic_gpt_image.png"), "original image must remain accessible")
check(File.size("#{root}/assets/img/prof_pic_gpt_image-preview.jpg") < 100_000, "display image is unexpectedly large")
home.css("div.bibtex.hidden").each do |panel|
  check(panel.has_attribute?("hidden") && panel.has_attribute?("inert") && panel["aria-hidden"] == "true", "collapsed Bib is not hidden from focus/AT")
  button = home.at_css("button[aria-controls='#{panel['id']}']")
  check(button && button["aria-expanded"] == "false" && button["type"] == "button", "Bib needs a native disclosure button")
end

sitemap = Nokogiri::XML(File.read("#{root}/sitemap.xml")) { |c| c.strict }
locations = sitemap.xpath('//*[local-name()="loc"]').map(&:text)
indexed = urls.reject { |url| url == "/404.html" || post_data.dig(url, "sitemap") == false }
check(locations.sort == indexed.map { |url| "#{origin}#{url}" }.sort, "sitemap must match the public, indexable pages")
feed = Nokogiri::XML(File.read("#{root}/feed.xml")) { |c| c.strict }
feed.remove_namespaces!
check(feed.at_xpath("/feed/title")&.text == "Yujian Li", "feed title mismatch")
check(feed.at_xpath("/feed/subtitle")&.text == description, "feed description mismatch")
check(feed.at_xpath('/feed/link[@rel="self"]')&.[]("href") == "#{origin}/feed.xml", "feed canonical URL mismatch")
entries = feed.xpath("/feed/entry").map { |entry| entry.at_xpath('link[@rel="alternate"]')&.[]("href") }
limit = site.config.dig("feed", "posts_limit") || 10
# Posts with identical timestamps may be ordered differently by the feed and paginator.
dates = posts.reject { |post| post.data["draft"] }.to_h { |post| ["#{origin}#{post.url}", post.date] }
check(entries.uniq == entries, "duplicate posts in feed")
check(entries.map { |url| dates[url] } == dates.values.first(limit), "feed must link to the latest posts in order")
puts "PASS: publish boundaries, links, citations, layout, optional assets, metadata, sitemap and feed. Published posts: #{posts.size}."
