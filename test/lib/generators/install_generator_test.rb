require "test_helper"
require "generators/maglev_redirects/install_generator"

module MaglevRedirects
  class InstallGeneratorTest < Rails::Generators::TestCase
    tests MaglevRedirects::InstallGenerator
    destination File.expand_path("../../../tmp/generators", __dir__)
    setup :prepare_destination

    RECURRING = <<~YAML
      production:
        clear_solid_queue_finished_jobs:
          command: "SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)"
          schedule: every hour at minute 12
    YAML

    test "adds the migration, the initializer and the cleanup schedule, once" do
      mkdir_p("config")
      File.write(File.join(destination_root, "config/recurring.yml"), RECURRING)

      run_generator
      assert_migration "db/migrate/create_maglev_redirects.rb", /create_table :maglev_redirects/
      assert_file "config/initializers/maglev_redirects.rb", /MaglevRedirects.configure/
      assert_file "config/recurring.yml" do |content|
        recurring = YAML.safe_load(content)
        assert_equal "MaglevRedirects::NotFoundPathCleanupJob",
                     recurring.dig("production", "maglev_redirects_not_found_path_cleanup", "class")
        assert recurring.dig("production", "clear_solid_queue_finished_jobs")
      end

      run_generator [ "--skip" ]
      assert_equal 1, File.read(File.join(destination_root, "config/recurring.yml")).scan("NotFoundPathCleanupJob").size
    end

    test "works without Solid Queue" do
      run_generator
      assert_no_file "config/recurring.yml"
    end

    private

    def mkdir_p(path) = FileUtils.mkdir_p(File.join(destination_root, path))
  end
end
