module MaglevRedirects
  module Editor
    # The Redirects and 404s screens, inside the Maglev editor: its layout, authentication
    # (Maglev.config.is_authenticated) and current locale/page context come with the parent.
    class BaseController < ::Maglev::Editor::BaseController
      include ::Pagy::Backend

      PER_PAGE = 25

      helper_method :filter_params

      rescue_from ::Pagy::OverflowError, with: :first_page

      private

      def paginate(scope)
        pagy(scope, limit: PER_PAGE)
      end

      # The list's search/filter params, kept across actions so editors land back on the same list
      def filter_params
        {}
      end

      def first_page
        redirect_to url_for(filter_params.merge(page: nil)), status: :see_other
      end

      def notice_t(key, **options)
        t("maglev_redirects.editor.flash.#{controller_name}.#{key}", **options)
      end
    end
  end
end
