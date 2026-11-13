module MaglevRedirects
  module Editor
    class NotFoundPathsController < BaseController
      SORTS = { "hits" => { hits_count: :desc, last_seen_at: :desc }, "recent" => { last_seen_at: :desc } }.freeze
      SHOWS = %w[open ignored redirected].freeze

      before_action :set_not_found_path, only: %i[update destroy]

      # GET ?q=<path text>&show=open|ignored|redirected&sort=hits|recent&page=2
      # "open": not ignored and not handled by an active redirect
      def index
        @query = params[:q].to_s.strip.presence
        scope = NotFoundPath.search(@query)
        scope = case show_filter
        when "open" then scope.not_ignored.unresolved
        when "ignored" then scope.ignored
        when "redirected" then scope.redirected
        end
        @pagy, @not_found_paths = paginate(scope.order(SORTS[sort_order]))
        @not_found_page_status = NotFoundPage.status(maglev_site)
      end

      # PATCH (ignore or restore)
      def update
        @not_found_path.update!(ignored: ActiveModel::Type::Boolean.new.cast(params.dig(:not_found_path, :ignored)))
        key = @not_found_path.ignored? ? :ignored : :restored
        redirect_to index_path, notice: notice_t(key, path: @not_found_path.path), status: :see_other
      end

      def destroy
        @not_found_path.destroy!
        redirect_to index_path, notice: notice_t(:destroyed, path: @not_found_path.path), status: :see_other
      end

      # DELETE (all of them, ignored ones included)
      def clear
        count = NotFoundPath.delete_all
        redirect_to index_path(filters: false), notice: notice_t(:cleared, count:), status: :see_other
      end

      # POST: creates the hidden Maglev page shown for 404s, then opens it in the editor
      def create_page
        page = NotFoundPage.create
        if page.is_a?(Maglev::Page) && page.persisted?
          redirect_to editor_real_root_path(maglev_editing_route_context(page:)),
                      notice: notice_t(:page_created), status: :see_other
        else
          page = NotFoundPage.find(maglev_site)
          return redirect_to(editor_real_root_path(maglev_editing_route_context(page:)), status: :see_other) if page

          redirect_to index_path, alert: notice_t(:page_not_created), status: :see_other
        end
      end

      private

      def set_not_found_path
        @not_found_path = NotFoundPath.find(params[:id])
      end

      helper_method def show_filter
        params[:show].presence_in(SHOWS) || "open"
      end

      helper_method def sort_order
        params[:sort].presence_in(SORTS.keys) || "hits"
      end

      def filter_params
        { q: params[:q].presence, show: (show_filter unless show_filter == "open"), sort: (sort_order unless sort_order == "hits") }.compact
      end

      def index_path(filters: true)
        editor_maglev_redirects_not_found_paths_path(**maglev_editing_route_context, **(filters ? filter_params : {}))
      end
    end
  end
end
