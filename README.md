# Yujian Li's personal site

This repository is Yujian Li's personal homepage, built from the [al-folio](https://github.com/alshedivat/al-folio) Jekyll starter and published with GitHub Pages and a Sites mirror.

## Content map

- Homepage: `_pages/about.md`
- Archived CV data (not published as a standalone page): `_data/cv.yml`
- Homepage papers: `_bibliography/papers.bib`
- Blog posts: `_posts/YYYY-MM-DD-slug.md` with `layout: post` and a `title` in the YAML front matter
- Public links: `_data/socials.yml`
- Site identity and deployment URL: `_config.yml`
- Profile photo: `assets/img/prof_pic.jpg`

The site intentionally does not publish a phone number or the original unredacted CV PDF.

## Write a blog post locally

After installing the project dependencies, run `bin/install-blog-app` once on macOS and open **写作台** from Spotlight. The app or `bin/blog-open` opens an authorized tab. Direct visits to the local address are locked by default.
The desk edits Markdown, previews the site's Jekyll theme, and supports publishing a selected post to GitHub Pages after confirmation. The Sites mirror needs a separate release.
Use `bin/blog new "Title"` to start a draft from the terminal and `bin/blog check FILE` to validate one without publishing.
See [本地博客写作与预览](docs/BLOG.md) for drafts, updates, keyboard shortcuts and agent commands.

## Local preview

The upstream project recommends Docker:

```bash
docker compose pull
docker compose up
```

The site will be available at `http://localhost:8080/` with the root-path configuration.

## GitHub Pages

The repository must be named `bebetterest.github.io` to publish the user homepage at:

```text
https://bebetterest.github.io/
```

Enable GitHub Actions, grant workflow read/write permission, and configure Pages to publish the `gh-pages` branch produced by the included deployment workflow.

Before publishing, the workflow runs `bundle exec ruby test/integration_personal_site.rb`
against the built site. Run the same command after a local production build to
check published-file boundaries, local links, official citations, the sitemap,
and the feed. Published posts, their year, tag and category archives, and blog
pagination are checked automatically. Other new public pages still need an
explicit allowlist update. Run `bash test/integration_personal_blog.sh` to test
the empty blog, first post and pagination with temporary content.

### One canonical domain

The Pages custom domain is now `liyujian.cn`. Keep `url: https://liyujian.cn`,
`baseurl: ""`, and the Pages custom-domain setting in sync. The existing
deployment action preserves the `CNAME` file on `gh-pages`. The GitHub Pages address
redirects to the custom domain. Canonical metadata,
Open Graph URLs, sitemap entries, and the feed all use the custom domain.

Local configuration checks do not establish that repository Pages settings,
DNS, certificates, or a remote deployment are ready.

## Sites mirror

The Sites mirror uses the same homepage and assets, with `liyujian.cn` retained as
the canonical domain. Its project identity is saved in `.openai/hosting.json`.
See [Sites deployment](docs/SITES.md) for the separate snapshot workflow and checks.

## Site-specific presentation

`_plugins/personal_site.rb` composes this homepage on top of the pinned theme at
build time. It places the authored intro, portrait card, and download controls
in their final positions before the browser receives any HTML. It also adds
accessible Bib disclosures without changing the official citation text.
No installed gem files are edited or copied.

- Portrait order, labels, original images, and optional display derivatives live
  in `_data/portraits.yml`. Keep `image` as the original file; use `preview` for a
  lightweight display version. Only the first image loads without interaction.
- Math is opt-in with page front matter `math: true` (or `pseudocode: true`).
- Image zoom is opt-in with `images: { medium_zoom: true }`.
- Additional icon sets are opt-in with `icon_sets: [academicons, scholar-icons]`.
- Shared site-only color/disclosure styles live in `assets/personal-site.css`.

After changes, build and run `test/integration_personal_site.rb` and the local
browser regression tests:

```bash
JEKYLL_ENV=production bundle exec jekyll build
bundle exec ruby test/integration_personal_site.rb
bundle exec ruby test/integration_personal_features.rb
node test/personal-site-browser.cjs
node test/export-downloads.cjs
```

The browser tests expect a local preview at `http://127.0.0.1:4011/`; override it
with `SITE_TEST_URL` / `EXPORT_TEST_URL`. Install Playwright Chromium or set
`CHROME_PATH` to an existing Chrome executable. The export test verifies that
the existing single-page PDF links and long PNG exports still work.
For a deterministic local-asset check when third-party CDNs are unavailable,
set `SITE_TEST_OFFLINE=1`; also run with actual fonts and icons before visual approval.
