require "test_helper"

# HTML 404s render the editable 404 page (NotFoundPageController via ExceptionsApp) once it's
# published; until then, and for anything else, the static public/ pages.
module MaglevRedirects
  class NotFoundPageTest < ActionDispatch::IntegrationTest
    STATIC_TITLE = "The page you were looking for doesn't exist (404 Not found)".freeze

    setup { create_maglev_site }

    def visit(path, headers: {})
      with_production_error_pages { get path, headers: BROWSER.merge(headers) }
      Nokogiri::HTML5(response.body)
    end

    def create_not_found_page(seo_title: "Page not found - Test")
      NotFoundPage.create.tap do |page|
        page.update!(seo_title:)
      end
    end

    test "creates the 404 page hidden, once" do
      page = NotFoundPage.create
      assert page.persisted?
      assert_equal [ "404", false, "Page not found" ], [ page.path, page.visible, page.title ]
      assert_equal :unpublished, NotFoundPage.status

      assert_equal :exists, NotFoundPage.create
      publish_maglev_page(page)
      assert_equal :published, NotFoundPage.status
    end

    test "visitors get the static 404 page until the 404 page is published" do
      assert_equal STATIC_TITLE, visit("/no-such-page").at_css("title").text
      assert_response :not_found

      create_not_found_page # only a draft
      assert_equal STATIC_TITLE, visit("/no-such-page").at_css("title").text
      assert_response :not_found
    end

    test "the published 404 page renders in the site's layout, still as a 404, and the 404 is logged" do
      publish_maglev_page(create_not_found_page)

      assert_difference "NotFoundPath.count" do
        assert_equal "Page not found - Test", visit("/no-such-product").at_css("title").text
      end
      assert_response :not_found
      assert_equal "/no-such-product", NotFoundPath.last.path
    end

    test "the hidden 404 page doesn't answer at its own path" do
      Maglev.services(context: nil).create_page.call(attributes: { title: "Help", path: "help", visible: false })
      with_config(not_found_page_path: "help") do
        publish_maglev_page(NotFoundPage.find.tap { |page| page.update!(seo_title: "Help - Test") })

        # (/404 itself is public/404.html, served by Rails' static file server.) A hidden page
        # 404s at its own path like a missing one, so it shows up there only as the 404 page.
        assert_equal "Help - Test", visit("/help").at_css("title").text
        assert_response :not_found
      end
    end

    test "covers 404s from unknown routes and hidden Maglev pages" do
      publish_maglev_page(create_not_found_page)
      Maglev.services(context: nil).create_page.call(attributes: { title: "Hidden", path: "hidden", visible: false })

      %w[/hidden /deep/unknown/route].each do |path|
        assert_equal "Page not found - Test", visit(path).at_css("title").text, path
        assert_response :not_found
      end
    end

    test "uses the visitor's locale when the missing path starts with one" do
      site = Maglev::Site.first
      site.update!(locales: [ { label: "English", prefix: "en" }, { label: "French", prefix: "fr" } ])
      page = create_not_found_page
      Maglev::I18n.with_locale(:fr) { page.update!(seo_title: "Page introuvable") }
      publish_maglev_page(page)

      assert_equal "Page introuvable", visit("/fr/vieille-page").at_css("title").text
      assert_response :not_found
      assert_equal "Page not found - Test", visit("/old-page").at_css("title").text
    end

    test "non-HTML requests keep the static responses" do
      publish_maglev_page(create_not_found_page)
      with_production_error_pages { get "/no-such-page.json" }
      assert_response :not_found
      assert_not_includes response.body, "Page not found - Test"
    end

    test "falls back to the static page if the 404 page can't render" do
      page = create_not_found_page
      publish_maglev_page(page)
      broken = { "en" => [ { "id" => "x", "type" => "no_such_section", "settings" => [], "blocks" => [] } ] }
      page.sections_content_stores.published.first.update!(sections_translations: broken)

      assert_equal STATIC_TITLE, visit("/no-such-page").at_css("title").text
      assert_response :not_found
    end

    test "turned off, every 404 gets the static page" do
      publish_maglev_page(create_not_found_page)
      with_config(not_found_page: false) do
        assert_equal STATIC_TITLE, visit("/no-such-page").at_css("title").text
      end
    end
  end
end
