require "test_helper"

module MaglevRedirects
  class RedirectTest < ActiveSupport::TestCase
    test "normalizes paths" do
      assert_equal "/about-us", MaglevRedirects.normalize_path("https://old.example.com/about-us/?utm=x#team")
      assert_equal "/blog/post", MaglevRedirects.normalize_path("blog//post/")
      assert_equal "/café", MaglevRedirects.normalize_path("/caf%C3%A9")
      assert_equal "/", MaglevRedirects.normalize_path("/")

      redirect = Redirect.create!(source_path: " /Old-Page/ ", target: " /Products/ ")
      assert_equal [ "/Old-Page", "/old-page", "/Products/", "/products" ],
                   redirect.values_at(:source_path, :source_key, :target, :target_key)
      assert_nil Redirect.create!(source_path: "/x", target: "https://example.com/x").target_key
    end

    test "allows one redirect per old path, ignoring case" do
      redirect = Redirect.new(source_path: "/OLD-PRODUCTS", target: "/x")
      assert_not redirect.valid?
      assert redirect.errors.of_kind?(:source_path, :taken)
    end

    test "requires a path or http(s) URL target" do
      [ "/new", "https://example.com/new", "http://example.com" ].each do |target|
        assert Redirect.new(source_path: "/a", target:).valid?, target
      end
      [ "new-page", "//evil.example.com", "javascript:alert(1)", "ftp://example.com/x", "https://" ].each do |target|
        redirect = Redirect.new(source_path: "/a", target:)
        assert_not redirect.valid?, target
        assert redirect.errors.of_kind?(:target, :invalid_target), target
      end
    end

    test "only allows 301 and 302" do
      assert_not Redirect.new(source_path: "/a", target: "/b", status_code: 307).valid?
    end

    test "rejects the home page and reserved paths" do
      assert Redirect.new(source_path: "/", target: "/b").tap(&:valid?).errors.of_kind?(:source_path, :root)
      %w[/maglev /Maglev/editor /admin /Admin/users /users/sign_in /assets/app.css /up].each do |source_path|
        assert Redirect.new(source_path:, target: "/b").tap(&:valid?).errors.of_kind?(:source_path, :reserved), source_path
      end
      assert Redirect.new(source_path: "/administration", target: "/b").valid?
    end

    test "rejects a redirect to itself" do
      assert Redirect.new(source_path: "/a", target: "/A/?x=1").tap(&:valid?).errors.of_kind?(:target, :itself)
    end

    test "rejects chains in either direction" do
      # /old-products → /products exists
      assert Redirect.new(source_path: "/older", target: "/Old-Products/?x=1").tap(&:valid?).errors.of_kind?(:target, :chained)
      assert Redirect.new(source_path: "/products", target: "/stock").tap(&:valid?).errors.of_kind?(:source_path, :chained)
      # Editing a redirect doesn't chain with itself
      assert maglev_redirects(:old_products).valid?
    end

    test "looks up active redirects, ignoring case, query and trailing slash" do
      assert_equal({ id: maglev_redirects(:old_products).id, target: "/products", status_code: 301 },
                   Redirect.lookup("/OLD-products/?a=1"))
      assert_equal 302, Redirect.lookup("/blog/spring-sale")[:status_code]
      assert_nil Redirect.lookup("/retired")
      assert_nil Redirect.lookup("/nope")
    end

    test "saving a redirect clears the lookup cache" do
      assert_nil Redirect.lookup("/new-old")
      Redirect.create!(source_path: "/new-old", target: "/products")
      assert_not_nil Redirect.lookup("/new-old")
      maglev_redirects(:retired).update!(active: true)
      assert_not_nil Redirect.lookup("/retired")
    end

    test "reloads the lookup table after the cache TTL" do
      assert_nil Redirect.lookup("/from-elsewhere")
      # Another process adds a redirect: this one only sees it once its cache expires
      Redirect.insert!({ source_path: "/from-elsewhere", source_key: "/from-elsewhere", target: "/products" })
      assert_nil Redirect.lookup("/from-elsewhere")
      travel(MaglevRedirects.config.cache_ttl + 1.second) do
        assert_not_nil Redirect.lookup("/from-elsewhere")
      end
    end

    test "records hits without touching updated_at" do
      redirect = maglev_redirects(:old_products)
      assert_no_changes -> { redirect.reload.updated_at } do
        Redirect.record_hit(redirect.id)
      end
      assert_equal 4, redirect.hits_count
      assert_not_nil redirect.last_hit_at
    end

    test "searches source paths and targets" do
      assert_equal [ maglev_redirects(:spring_sale) ], Redirect.search("SPRING").to_a
      assert_equal [ maglev_redirects(:spring_sale) ], Redirect.search("example.com").to_a
      assert_empty Redirect.search("100%")
    end

    test "database enforces the code, path and uniqueness rules" do
      insert = ->(attributes) do
        Redirect.transaction(requires_new: true) { Redirect.insert!({ target: "/b", **attributes }) }
      end
      assert_raises(ActiveRecord::CheckViolation) { insert.(source_path: "/a", source_key: "/a", status_code: 307) }
      assert_raises(ActiveRecord::CheckViolation) { insert.(source_path: "a", source_key: "a") }
      assert_raises(ActiveRecord::RecordNotUnique) { insert.(source_path: "/OLD-PRODUCTS", source_key: "/old-products") }
    end
  end
end
