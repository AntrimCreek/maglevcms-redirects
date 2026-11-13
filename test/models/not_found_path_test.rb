require "test_helper"

module MaglevRedirects
  class NotFoundPathTest < ActiveSupport::TestCase
    test "records a new path, then counts repeat hits on the same path" do
      assert_difference "NotFoundPath.count" do
        NotFoundPath.record("/Missing/Page/?utm=x", referrer: "https://google.com/", user_agent: "Browser 1")
      end
      path = NotFoundPath.find_by!(path: "/Missing/Page")
      assert_equal [ 1, "/missing/page" ], path.values_at(:hits_count, :path_key)

      assert_no_difference "NotFoundPath.count" do
        NotFoundPath.record("/missing/page", user_agent: "Browser 2")
      end
      path.reload
      assert_equal 2, path.hits_count
      # A hit without a referrer keeps the last one seen
      assert_equal [ "https://google.com/", "Browser 2" ], path.values_at(:last_referrer, :last_user_agent)
      assert_operator path.last_seen_at, :>=, path.first_seen_at
    end

    test "counts a hit when another request created the row first" do
      raced = false
      # The first update misses, as if the row didn't exist yet when this request checked
      NotFoundPath.define_singleton_method(:where) do |*args, **kwargs|
        next super(*args, **kwargs) if raced || !kwargs.key?(:path_key)

        raced = true
        none
      end
      NotFoundPath.record("/about-us-old")

      assert raced
      assert_equal 3, maglev_not_found_paths(:about_old).reload.hits_count
    ensure
      NotFoundPath.singleton_class.remove_method(:where)
    end

    test "skips bot probing, reserved paths and the home page" do
      paths = %w[/wp-login.php /wp-admin/setup /xmlrpc.php /.env /.git/config /cgi-bin/x /backup.sql
                 /maglev/editor/nope /admin/nope /assets/x.css /]
      assert_no_difference "NotFoundPath.count" do
        paths.each { |path| NotFoundPath.record(path) }
      end
    end

    test "records old WordPress uploads" do
      assert_difference "NotFoundPath.count" do
        NotFoundPath.record("/wp-content/uploads/2020/spec-sheet.pdf")
      end
    end

    test "records everything when the ignore pattern is turned off" do
      with_config(ignored_not_found_paths: nil) do
        assert_difference "NotFoundPath.count" do
          NotFoundPath.record("/wp-login.php")
        end
      end
    end

    test "never raises, and trims long details" do
      assert_nothing_raised { NotFoundPath.record("/bad\u0000path", user_agent: "x" * 2000) }
      assert_equal 500, NotFoundPath.find_by!(path: "/badpath").last_user_agent.length
      assert_nil NotFoundPath.record("/#{"a" * 3000}")
    end

    test "splits paths an active redirect now handles, ignoring case" do
      redirect = Redirect.create!(source_path: "/about-us-OLD", target: "/about")
      assert_includes NotFoundPath.redirected, maglev_not_found_paths(:about_old)
      assert_not_includes NotFoundPath.unresolved, maglev_not_found_paths(:about_old)
      assert_equal redirect, maglev_not_found_paths(:about_old).redirect

      redirect.update!(active: false)
      assert_includes NotFoundPath.unresolved, maglev_not_found_paths(:about_old)
    end

    test "cleanup job deletes paths not seen within the retention period" do
      assert_difference "NotFoundPath.count", -1 do
        NotFoundPathCleanupJob.perform_now
      end
      assert_nil NotFoundPath.find_by(path: "/long-gone")
    end
  end
end
