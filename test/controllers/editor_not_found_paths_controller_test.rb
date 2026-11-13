require "test_helper"

module MaglevRedirects
  class EditorNotFoundPathsControllerTest < ActionDispatch::IntegrationTest
    # The titles of the list's rows
    def listed_titles = css_select("[data-maglev-redirects-list] div.truncate").map { |title| title.text.strip }

    setup do
      create_maglev_site
      @context = { locale: "en", page_id: Maglev::Page.home.first.id }
    end

    def index_path(**params) = maglev.editor_maglev_redirects_not_found_paths_path(**@context, **params)

    test "lists open 404s, most visited first, with a link to redirect each" do
      get index_path
      assert_response :success

      assert_equal [ "/wp-content/uploads/2019/brochure.pdf", "/long-gone", "/About-Us-Old" ], listed_titles
      assert_not_includes listed_titles, "/random-junk" # ignored
      assert_select "a[href=?]", maglev.new_editor_maglev_redirects_redirect_path(**@context, source_path: "/About-Us-Old")
    end

    test "filters ignored and redirected paths, and sorts by most recent" do
      get index_path(show: "ignored")
      assert_includes listed_titles, "/random-junk"
      assert_not_includes listed_titles, "/About-Us-Old"

      Redirect.create!(source_path: "/about-us-old", target: "/about")
      get index_path(show: "redirected")
      assert_includes listed_titles, "/About-Us-Old"
      get index_path
      assert_not_includes listed_titles, "/About-Us-Old"

      get index_path(show: "ignored", sort: "recent", q: "junk")
      assert_includes listed_titles, "/random-junk"
    end

    test "ignores and restores a path, keeping the filters" do
      path = maglev_not_found_paths(:about_old)
      patch maglev.editor_maglev_redirects_not_found_path_path(path, **@context, sort: "recent"),
            params: { not_found_path: { ignored: "true" } }
      assert_redirected_to index_path(sort: "recent")
      assert path.reload.ignored?

      patch maglev.editor_maglev_redirects_not_found_path_path(path, **@context), params: { not_found_path: { ignored: "false" } }
      assert_not path.reload.ignored?
    end

    test "deletes a path, or clears them all" do
      assert_difference "NotFoundPath.count", -1 do
        delete maglev.editor_maglev_redirects_not_found_path_path(maglev_not_found_paths(:noise), **@context)
      end

      delete maglev.clear_editor_maglev_redirects_not_found_paths_path(**@context, show: "ignored")
      assert_redirected_to index_path
      assert_equal 0, NotFoundPath.count
      assert_equal "3 paths were removed from the 404 list.", flash[:notice]
    end

    test "offers to create the 404 page, then to publish it" do
      get index_path
      assert_select ".maglev-redirects-notice", text: /Create a 404 page \(\/404\)/

      assert_difference "Maglev::Page.count" do
        post maglev.create_page_editor_maglev_redirects_not_found_paths_path(**@context)
      end
      page = NotFoundPage.find
      assert_redirected_to maglev.editor_real_root_path(locale: "en", page_id: page.id)
      assert_not page.visible?

      get index_path
      assert_select ".maglev-redirects-notice", text: /isn't published yet/
      assert_select ".maglev-redirects-notice a[href=?]", maglev.editor_real_root_path(locale: "en", page_id: page.id)

      # Already there: opens it
      assert_no_difference "Maglev::Page.count" do
        post maglev.create_page_editor_maglev_redirects_not_found_paths_path(**@context)
      end
      assert_redirected_to maglev.editor_real_root_path(locale: "en", page_id: page.id)

      publish_maglev_page(page)
      get index_path
      assert_select ".maglev-redirects-notice", count: 0
    end
  end
end
