require "test_helper"

# With maglevcms-snapshots in the app, the redirects are part of the site's snapshots
class SnapshotsTest < ActiveSupport::TestCase
  test "registers the redirects, not the 404 log" do
    component = MaglevSnapshots.config.components["redirects"]

    assert_equal %w[MaglevRedirects::Redirect], component.model_names
  end

  test "exports the redirects and restores them, ids and hit counts included" do
    snapshot = MaglevSnapshots.export
    assert_equal MaglevRedirects::Redirect.count, snapshot.counts.dig("redirects", "maglev_redirects")
    assert_not snapshot.components.values.any? { |tables| tables.key?("maglev_not_found_paths") }

    original = MaglevRedirects::Redirect.order(:id).map(&:attributes)
    maglev_redirects(:old_products).destroy!
    MaglevRedirects::Redirect.create!(source_path: "/new-only", target: "/products")

    MaglevSnapshots.import(snapshot, backup: false)
    assert_equal original, MaglevRedirects::Redirect.order(:id).map(&:attributes)
  end

  test "an import clears the lookup cache" do
    without_old_products = MaglevSnapshots.export.tap do |snapshot|
      snapshot.rows(:redirects, "maglev_redirects").reject! { |row| row["source_key"] == "/old-products" }
    end
    assert MaglevRedirects::Redirect.lookup("/old-products"), "cached"

    MaglevSnapshots.import(without_old_products, backup: false)
    assert_nil MaglevRedirects::Redirect.lookup("/old-products")
  end
end
