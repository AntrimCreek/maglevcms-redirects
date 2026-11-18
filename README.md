# maglevcms-redirects

Redirects, a 404 log and an editable 404 page for [Maglev CMS](https://www.maglev.dev), managed
from inside the Maglev editor.

- **Redirects**: 301 (permanent) and 302 (temporary) redirects from old paths to a page on the
  site or a full URL. They're followed ahead of every route, so a redirect wins over a live page
  at the same path. Matching ignores case, trailing slashes and query strings, and the visitor's
  query string carries over to the target (campaign tags survive). Each redirect counts its visits.
  Chains (A → B → C) and loops are refused, so every redirect points straight at its final page.
- **CSV import and export**: export, edit in a spreadsheet, import back. Exports from WordPress's
  Redirection plugin import as they are. A file with any bad row changes nothing.
- **404 log**: every GET that ends in a 404 is recorded once per path, with a visit count, the
  last referrer and user agent. Bot and scanner probing (`/wp-login.php`, `/.env`...) is skipped.
  Editors can redirect a path in one click, or ignore it. Paths not seen for 90 days are cleaned up.
- **Editable 404 page**: a hidden Maglev page (`/404` by default) that editors lay out with the
  site's own sections. Once it's published, HTML 404s show it, in the visitor's locale, still with
  a 404 status. Until then, and for anything it can't answer, visitors get `public/404.html`.

Everything is in a **Redirects and 404s** panel added to the editor's sidebar.

## Requirements

- Maglev CMS 3.1 (`maglevcms ~> 3.1`), Rails 7.2 or 8.x, Ruby 3.2+
- SQLite, PostgreSQL or MySQL/MariaDB

## Installation

```ruby
# Gemfile
gem "maglevcms-redirects"
```

```bash
bundle install
bin/rails generate maglev_redirects:install
bin/rails db:migrate
bin/rails maglev_redirects:create_not_found_page   # optional: the editable 404 page
```

The generator adds the migration and `config/initializers/maglev_redirects.rb`. If the app uses
Solid Queue, it also schedules `MaglevRedirects::NotFoundPathCleanupJob` daily in
`config/recurring.yml`. Otherwise, schedule that job yourself.

The 404 page can also be created from the editor's 404s tab. Editors then add sections to it and
publish it like any other page.

## Configuration

```ruby
# config/initializers/maglev_redirects.rb
MaglevRedirects.configure do |config|
  # Path prefixes the app owns: never redirected or logged as 404s.
  # Defaults: /maglev /assets /rails /cable /up. Add your app's own areas.
  config.reserved_paths += %w[/admin /users]

  config.cache_ttl = 30.seconds             # how often each process reloads the redirects
  config.record_not_found = true            # the 404 log on/off
  config.ignored_not_found_paths = MaglevRedirects::Configuration::DEFAULT_IGNORED_NOT_FOUND_PATHS
  config.not_found_retention = 90.days
  config.not_found_page = true              # the editable 404 page on/off
  config.not_found_page_path = "404"
end
```

### Who can manage redirects

The panel is part of the Maglev editor, so it uses Maglev's own authentication
(`Maglev.config.is_authenticated`). Anyone who can edit the site can manage its redirects.

### The 404 page and `config.exceptions_app`

The editable 404 page works through Rails' `config.exceptions_app`, which the gem sets to
`MaglevRedirects::ExceptionsApp`. If your app already sets its own, the gem leaves it alone and
logs a note at boot. To keep both, wrap yours:

```ruby
config.exceptions_app = MaglevRedirects::ExceptionsApp.new(fallback: YourExceptionsApp)
```

In development, Rails shows its detailed error pages in place of the 404 page
(`consider_all_requests_local`). Try the 404 page with `RAILS_ENV=production`, or set
`config.consider_all_requests_local = false` temporarily.

### Snapshots

With [maglevcms-snapshots](https://github.com/AntrimCreek/maglevcms-snapshots) in the app, the
redirects are saved and restored with the rest of the site's content (a staging copy gets
production's redirects). The 404 log isn't: it's traffic, not content. Nothing to configure.

## How it hooks into Maglev

Maglev has no plugin API yet, so the gem uses these extension points:

- the editor screens are controllers inheriting `Maglev::Editor::BaseController`, with routes
  added to `Maglev::Engine.routes` and Maglev's own UI components
- the sidebar link is added by a module prepended to `Maglev::Uikit::AppLayout::SidebarComponent`
- the 404 page is rendered by a subclass of `Maglev::PublishedPagePreviewController`

Those are Maglev internals, so check the gem against new Maglev releases.

## Development

```bash
bundle install
bin/rails test         # against the dummy app in test/dummy (SQLite)
bundle exec rubocop
```

## License

MIT
