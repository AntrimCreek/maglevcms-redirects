# Redirects, the 404 log and the editable 404 page (maglevcms-redirects).
# Editors manage them in the Maglev editor (Redirects icon in the sidebar).
MaglevRedirects.configure do |config|
  # Path prefixes the app owns, never redirected or logged as 404s. Add your app's own
  # areas, like an admin or sign-in pages.
  # config.reserved_paths += %w[/admin /users]

  # How often each server process reloads the redirects from the database
  # config.cache_ttl = 30.seconds

  # The 404 log: on/off, paths not worth recording (bot probing by default), and how long
  # a path not seen again is kept
  # config.record_not_found = true
  # config.ignored_not_found_paths = MaglevRedirects::Configuration::DEFAULT_IGNORED_NOT_FOUND_PATHS
  # config.not_found_retention = 90.days

  # HTML 404s render the hidden Maglev page at this path once it's published (create it with
  # `bin/rails maglev_redirects:create_not_found_page` or from the editor's 404s tab).
  # Turned off automatically if your app sets its own config.exceptions_app.
  # config.not_found_page = true
  # config.not_found_page_path = "404"
end
