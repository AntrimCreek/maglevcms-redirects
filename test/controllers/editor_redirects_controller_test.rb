require "test_helper"

module MaglevRedirects
  class EditorRedirectsControllerTest < ActionDispatch::IntegrationTest
    # The titles of the list's rows
    def listed_titles = css_select("[data-maglev-redirects-list] div.truncate").map { |title| title.text.strip }

    setup do
      create_maglev_site
      @context = { locale: "en", page_id: Maglev::Page.home.first.id }
    end

    test "lists redirects in the editor, with the Redirects link added to Maglev's sidebar" do
      get maglev.editor_maglev_redirects_redirects_path(**@context)
      assert_response :success

      assert_select "#app-layout-sidebar a[href=?][aria-current=page]", maglev.editor_maglev_redirects_redirects_path(**@context)
      # Maglev's own links are still there
      assert_select "#app-layout-sidebar a[href=?]", maglev.editor_pages_path(**@context)
      assert_includes listed_titles, "/old-products"
      assert_select "div.text-xs", text: "→ /products · 301 · 3 visits"
      assert_select "a[href=?]", maglev.new_editor_maglev_redirects_redirect_path(**@context)
    end

    test "Maglev's own editor screens get the Redirects link too, not active" do
      get maglev.editor_pages_path(**@context)
      assert_response :success
      assert_select "#app-layout-sidebar a[href=?]:not([aria-current])", maglev.editor_maglev_redirects_redirects_path(**@context)
    end

    test "searches redirects" do
      get maglev.editor_maglev_redirects_redirects_path(**@context, q: "spring")
      assert_includes listed_titles, "/blog/Spring-Sale"
      assert_not_includes listed_titles, "/old-products"
    end

    # The Save and Import buttons sit in the page footer, outside their forms, so they only
    # submit through the form attribute.
    test "every footer submit button points at its form" do
      redirect = Redirect.first
      [ maglev.new_editor_maglev_redirects_redirect_path(**@context),
        maglev.edit_editor_maglev_redirects_redirect_path(redirect, **@context),
        maglev.import_editor_maglev_redirects_redirects_path(**@context) ].each do |path|
        get path
        assert_response :success
        buttons = css_select("[type=submit][form]")
        assert_equal 1, buttons.size, path
        assert_select "form##{buttons.first["form"]}", 1, path
      end
    end

    test "screens using the gem's own CSS classes link its stylesheet" do
      [ maglev.editor_maglev_redirects_redirects_path(**@context),
        maglev.import_editor_maglev_redirects_redirects_path(**@context),
        maglev.editor_maglev_redirects_not_found_paths_path(**@context) ].each do |path|
        get path
        assert_select "link[rel=stylesheet][href*='maglev_redirects/editor']", 1, path
      end
    end

    test "creates a redirect, prefilled from a 404 path" do
      get maglev.new_editor_maglev_redirects_redirect_path(**@context, source_path: "/About-Us-Old")
      assert_response :success
      assert_select "input[name='redirect[source_path]'][value='/About-Us-Old']"

      assert_difference "Redirect.count" do
        post maglev.editor_maglev_redirects_redirects_path(**@context),
             params: { redirect: { source_path: "/About-Us-Old", target: "/about", status_code: "302", active: "1" } }
      end
      assert_redirected_to maglev.editor_maglev_redirects_redirects_path(**@context)
      assert_equal [ "/about", 302 ], Redirect.find_by!(source_key: "/about-us-old").values_at(:target, :status_code)
      assert_equal "/About-Us-Old now redirects.", flash[:notice]
    end

    test "shows errors on an invalid redirect" do
      assert_no_difference "Redirect.count" do
        post maglev.editor_maglev_redirects_redirects_path(**@context),
             params: { redirect: { source_path: "/old-products", target: "nowhere", status_code: "301" } }
      end
      assert_response :unprocessable_content
      assert_match "already has a redirect", response.body
      assert_match "must be a path on this site", response.body
    end

    test "updates a redirect, keeping the list's search" do
      redirect = maglev_redirects(:old_products)
      get maglev.edit_editor_maglev_redirects_redirect_path(redirect, **@context)
      assert_response :success

      patch maglev.editor_maglev_redirects_redirect_path(redirect, **@context),
            params: { q: "old", redirect: { source_path: "/old-products", target: "/catalog", status_code: "301", active: "0" } }
      assert_redirected_to maglev.editor_maglev_redirects_redirects_path(**@context, q: "old")
      assert_equal [ "/catalog", false ], redirect.reload.values_at(:target, :active)
    end

    test "deletes a redirect" do
      assert_difference "Redirect.count", -1 do
        delete maglev.editor_maglev_redirects_redirect_path(maglev_redirects(:retired), **@context)
      end
      assert_redirected_to maglev.editor_maglev_redirects_redirects_path(**@context)
    end

    test "exports and imports CSV" do
      get maglev.export_editor_maglev_redirects_redirects_path(**@context)
      assert_response :success
      assert_equal "text/csv", response.media_type
      assert_match "/old-products,/products,301,true", response.body

      get maglev.import_editor_maglev_redirects_redirects_path(**@context)
      assert_response :success

      file = Rack::Test::UploadedFile.new(StringIO.new("source,target\n/imported,/products\n"), "text/csv", original_filename: "r.csv")
      assert_difference "Redirect.count" do
        post maglev.import_editor_maglev_redirects_redirects_path(**@context), params: { file: }
      end
      assert_redirected_to maglev.editor_maglev_redirects_redirects_path(**@context)
      assert_equal "Import done: 1 created, 0 updated, 0 unchanged.", flash[:notice]
    end

    test "lists a failed import's bad lines" do
      file = Rack::Test::UploadedFile.new(StringIO.new("source,target\n/,/products\n"), "text/csv", original_filename: "r.csv")
      post maglev.import_editor_maglev_redirects_redirects_path(**@context), params: { file: }
      assert_response :unprocessable_content
      assert_select ".maglev-redirects-errors li", text: /Line 2: Old path can't be the home page/
    end

    test "requires the editor's authentication" do
      authenticated = Maglev.config.is_authenticated
      Maglev.config.is_authenticated = ->(_site) { false }

      assert_no_difference "Redirect.count" do
        post maglev.editor_maglev_redirects_redirects_path(**@context),
             params: { redirect: { source_path: "/sneaky", target: "/products" } }
      rescue Maglev::Errors::NotAuthorized
        nil
      end
      assert_not response&.successful?
    ensure
      Maglev.config.is_authenticated = authenticated
    end
  end
end
