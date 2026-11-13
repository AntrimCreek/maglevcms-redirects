# Configure Rails Environment
ENV["RAILS_ENV"] = "test"

require_relative "../test/dummy/config/environment"
ActiveRecord::Migrator.migrations_paths = [ File.expand_path("../test/dummy/db/migrate", __dir__) ]
require "rails/test_help"

# A host app's own areas, as an app would add them in its initializer
MaglevRedirects.config.reserved_paths += %w[/admin /users]

class ActiveSupport::TestCase
  self.fixture_paths = [ File.expand_path("fixtures", __dir__) ]
  self.file_fixture_path = File.expand_path("fixtures/files", __dir__)
  set_fixture_class maglev_redirects: MaglevRedirects::Redirect, maglev_not_found_paths: MaglevRedirects::NotFoundPath
  fixtures :all

  setup { MaglevRedirects::Redirect.clear_cache }

  private

  # Changes MaglevRedirects.config settings for the block
  def with_config(**settings)
    config = MaglevRedirects.config
    previous = settings.keys.index_with { |name| config.public_send(name) }
    settings.each { |name, value| config.public_send("#{name}=", value) }
    yield
  ensure
    previous&.each { |name, value| config.public_send("#{name}=", value) }
  end
end

class ActionDispatch::IntegrationTest
  BROWSER = {
    "Accept" => "text/html,application/xhtml+xml",
    "User-Agent" => "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36"
  }.freeze

  private

  # The site and its home page, from the dummy app's theme, as `bin/rails maglev:create_site` makes them
  def create_maglev_site
    Maglev::GenerateSite.call(theme: Maglev.local_themes.first)
  end

  def publish_maglev_page(page)
    Maglev.services(context: nil).publish.call(site: Maglev::Site.first, page:)
    page.reload
  end

  # Production's error pages, not the test environment's detailed exception page
  def with_production_error_pages
    env_config = Rails.application.env_config
    detailed = env_config["action_dispatch.show_detailed_exceptions"]
    env_config["action_dispatch.show_detailed_exceptions"] = false
    yield
  ensure
    env_config["action_dispatch.show_detailed_exceptions"] = detailed
  end
end
