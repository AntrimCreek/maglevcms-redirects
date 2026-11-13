module MaglevRedirects
  # Renders the site's 404 page: the Maglev page at config.not_found_page_path, normally hidden
  # so it never answers at its own URL, in the visitor's locale when the missing path starts
  # with one ("/fr/old-page" gets the French 404 page). Called by ExceptionsApp, not routed.
  #
  # Answers 204 when the page doesn't exist or isn't published yet, so ExceptionsApp serves
  # the static public/404.html instead.
  class NotFoundPageController < Maglev::PublishedPagePreviewController
    prepend_before_action :set_not_found_page_path

    rescue_from ActionController::RoutingError, ActiveRecord::RecordNotFound, with: :page_unavailable

    def show
      index
      response.status = :not_found if response.successful?
    end

    private

    def set_not_found_page_path
      page_path = MaglevRedirects.config.not_found_page_path.to_s.delete_prefix("/")
      locale = visitor_locale_prefix
      params[:path] = locale ? "#{locale}/#{page_path}" : page_path
    end

    # The first segment of the missing path, if it's one of the site's locales
    def visitor_locale_prefix
      segment = request.env["action_dispatch.original_path"].to_s.split("/").second
      return if segment.blank? || fetch_maglev_site.nil?

      segment if fetch_maglev_site.locale_prefixes.map(&:to_s).include?(segment)
    end

    # Like Maglev's live page lookup, but hidden pages are allowed
    def fetch_maglev_page
      @fetch_maglev_page ||= maglev_services.fetch_page.call(
        path: maglev_page_path_from_params,
        locale: content_locale,
        default_locale: default_content_locale,
        fallback_to_default_locale: false,
        only_visible: false
      )
    end

    # Maglev raises RoutingError for an unpublished page
    def content_not_found!
      page_unavailable
    end

    def page_unavailable
      head :no_content
    end
  end
end
