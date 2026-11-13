require "test_helper"

# Redirects are followed by RedirectMiddleware, ahead of every route; 404s are recorded by
# NotFoundMiddleware
module MaglevRedirects
  class RedirectsTest < ActionDispatch::IntegrationTest
    setup { create_maglev_site }

    test "follows a redirect and counts the hit" do
      assert_difference -> { maglev_redirects(:old_products).reload.hits_count } do
        get "/Old-Products/", headers: BROWSER
      end
      assert_response :moved_permanently
      assert_equal "/products", response.location
      assert_equal "no-cache", response.headers["cache-control"]
      assert_not_nil maglev_redirects(:old_products).reload.last_hit_at
    end

    test "302 to a full URL, carrying the visitor's query string" do
      get "/blog/spring-sale?utm_source=fb", headers: BROWSER
      assert_response :found
      assert_equal "https://example.com/sale?ref=blog&utm_source=fb", response.location
    end

    test "follows HEAD requests" do
      head "/old-products", headers: BROWSER
      assert_response :moved_permanently
    end

    test "wins over a published Maglev page at the same path" do
      page = Maglev.services(context: nil).create_page.call(attributes: { title: "Contact", path: "contact" })
      publish_maglev_page(page)
      get "/contact", headers: BROWSER
      assert_response :success

      Redirect.create!(source_path: "/contact", target: "/products")
      get "/contact", headers: BROWSER
      assert_response :moved_permanently
      assert_equal "/products", response.location
    end

    test "ignores inactive redirects, other methods and unknown paths" do
      assert_no_difference -> { maglev_redirects(:retired).reload.hits_count } do
        get "/retired", headers: BROWSER
      end
      assert_response :not_found

      post "/old-products", headers: BROWSER
      assert_not_equal 301, response.status

      get "/no-such-page", headers: BROWSER
      assert_response :not_found
    end

    test "never redirects reserved paths, even if a row slips past validation" do
      Redirect.insert!({ source_path: "/maglev/editor", source_key: "/maglev/editor", target: "/products" })
      get "/maglev/editor", headers: BROWSER
      assert_not_equal 301, response.status
    end

    test "logs a 404 while still showing the normal 404 page" do
      with_production_error_pages do
        assert_difference "NotFoundPath.count" do
          get "/no-such-product?ref=x", headers: BROWSER.merge("Referer" => "https://example.com/blog")
        end
        assert_response :not_found
        assert_match "The page you were looking for doesn't exist", response.body # public/404.html
        assert_equal [ "/no-such-product", "https://example.com/blog" ], NotFoundPath.last.values_at(:path, :last_referrer)

        assert_difference -> { NotFoundPath.last.hits_count } do
          get "/No-Such-Product/", headers: BROWSER
        end
      end
    end

    test "logs hidden and unpublished Maglev pages" do
      Maglev.services(context: nil).create_page.call(attributes: { title: "Draft", path: "draft" })
      get "/draft", headers: BROWSER
      assert_response :not_found
      assert NotFoundPath.exists?(path: "/draft")
    end

    test "doesn't log redirects, found pages, non-GET requests or reserved paths" do
      assert_no_difference "NotFoundPath.count" do
        get "/old-products", headers: BROWSER
        get "/", headers: BROWSER
        post "/no-such-form", headers: BROWSER
        get "/maglev/no-such-thing", headers: BROWSER
      end
    end

    test "doesn't log when the 404 log is off" do
      with_config(record_not_found: false) do
        assert_no_difference "NotFoundPath.count" do
          get "/no-such-page", headers: BROWSER
        end
      end
    end
  end
end
