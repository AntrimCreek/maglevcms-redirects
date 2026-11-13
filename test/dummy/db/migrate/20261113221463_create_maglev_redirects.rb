class CreateMaglevRedirects < ActiveRecord::Migration[8.1]
  def change
    create_table :maglev_redirects do |t|
      # The old path, stored normalized: a leading "/", no trailing "/" (except the root) and no
      # query string. source_key is the same, downcased, for matching ignoring case.
      t.string :source_path, null: false, limit: 2000
      t.string :source_key, null: false, limit: 2000
      # Where to send visitors: a site path ("/new-page") or a full URL ("https://...").
      # target_key is the normalized, downcased path of a site target (nil for a URL), used to
      # catch chained redirects.
      t.string :target, null: false, limit: 2000
      t.string :target_key, limit: 2000
      t.integer :status_code, null: false, default: 301
      # Inactive redirects are kept but not followed
      t.boolean :active, null: false, default: true
      t.text :notes

      t.integer :hits_count, null: false, default: 0
      t.datetime :last_hit_at

      t.timestamps

      t.check_constraint "status_code IN (301, 302)", name: "maglev_redirects_status_code_allowed"
      t.check_constraint "substr(source_path, 1, 1) = '/'", name: "maglev_redirects_source_path_is_path"
      t.check_constraint "hits_count >= 0", name: "maglev_redirects_hits_count_not_negative"
    end

    # One redirect per old path, ignoring case
    add_index :maglev_redirects, :source_key, unique: true
    add_index :maglev_redirects, :target_key

    # One row per missing path (not per request), counted up on each 404, so editors can see
    # which old URLs still get traffic and redirect them
    create_table :maglev_not_found_paths do |t|
      # Normalized like maglev_redirects.source_path; path_key is the same, downcased
      t.string :path, null: false, limit: 2000
      t.string :path_key, null: false, limit: 2000
      t.integer :hits_count, null: false, default: 1
      t.datetime :first_seen_at, null: false
      t.datetime :last_seen_at, null: false

      # From the latest hit, to see where the broken link lives (truncated to 500 characters)
      t.string :last_referrer, limit: 500
      t.string :last_user_agent, limit: 500

      # Dismissed by an editor: still counted, but hidden from the list by default
      t.boolean :ignored, null: false, default: false

      t.timestamps

      t.check_constraint "substr(path, 1, 1) = '/'", name: "maglev_not_found_paths_path_is_path"
      t.check_constraint "hits_count > 0", name: "maglev_not_found_paths_hits_count_positive"
    end

    add_index :maglev_not_found_paths, :path_key, unique: true
    # List sorts, and the cleanup job's "not seen since" sweep
    add_index :maglev_not_found_paths, :last_seen_at
    add_index :maglev_not_found_paths, :hits_count
  end
end
