require "rails/generators"
require "rails/generators/active_record"

module MaglevRedirects
  # bin/rails generate maglev_redirects:install
  class InstallGenerator < Rails::Generators::Base
    include ActiveRecord::Generators::Migration

    source_root File.expand_path("templates", __dir__)

    desc "Adds the maglevcms-redirects migration, initializer and 404 log cleanup schedule"

    def copy_migration
      migration_template "create_maglev_redirects.rb.tt", "db/migrate/create_maglev_redirects.rb"
    end

    def copy_initializer
      template "initializer.rb.tt", "config/initializers/maglev_redirects.rb"
    end

    # Solid Queue's recurring tasks, when the app has them
    def schedule_cleanup_job
      recurring = "config/recurring.yml"
      return unless File.exist?(File.join(destination_root, recurring))
      return if File.read(File.join(destination_root, recurring)).include?("MaglevRedirects::NotFoundPathCleanupJob")

      entry = <<~YAML.indent(2)
        maglev_redirects_not_found_path_cleanup:
          class: MaglevRedirects::NotFoundPathCleanupJob
          schedule: every day at 4am
      YAML

      inject_into_file recurring, entry, after: /^production:[ \t]*\n/ if File.read(File.join(destination_root, recurring)).match?(/^production:/)
    end

    def show_next_steps
      say <<~TEXT

        maglevcms-redirects is installed. Next:
          bin/rails db:migrate
          bin/rails maglev_redirects:create_not_found_page   # optional: the editable 404 page

        Without Solid Queue, schedule MaglevRedirects::NotFoundPathCleanupJob daily yourself.
      TEXT
    end
  end
end
