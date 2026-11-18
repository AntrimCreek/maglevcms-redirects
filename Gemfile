source "https://rubygems.org"

# Specify your gem's dependencies in maglevcms-redirects.gemspec.
gemspec

gem "puma"
gem "sqlite3"
gem "propshaft"
gem "image_processing", "~> 1.2"

# Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
gem "rubocop-rails-omakase", require: false

group :development, :test do
  gem "debug", ">= 1.0.0"

  # Not a dependency: only for the test of the redirects in its snapshots (test/integration/snapshots_test.rb)
  gem "maglevcms-snapshots", path: "../maglevcms-snapshots"
end
