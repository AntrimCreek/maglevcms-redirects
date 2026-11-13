module MaglevRedirects
  module Editor
    class RedirectsController < BaseController
      before_action :set_redirect, only: %i[edit update destroy]
      before_action :maglev_disable_turbo_cache, only: %i[new create edit update import_form import]

      # GET ?q=<path or URL text>&page=2
      def index
        @query = params[:q].to_s.strip.presence
        @pagy, @redirects = paginate(Redirect.search(@query).ordered)
      end

      # GET ?source_path=/old-page (prefilled from the 404s tab)
      def new
        @redirect = Redirect.new(source_path: params[:source_path])
      end

      def edit
      end

      def create
        @redirect = Redirect.new(redirect_params)

        if @redirect.save
          redirect_to index_path, notice: notice_t(:created, path: @redirect.source_path), status: :see_other
        else
          render :new, status: :unprocessable_content
        end
      end

      def update
        if @redirect.update(redirect_params)
          redirect_to index_path, notice: notice_t(:updated, path: @redirect.source_path), status: :see_other
        else
          render :edit, status: :unprocessable_content
        end
      end

      def destroy
        @redirect.destroy!
        redirect_to index_path, notice: notice_t(:destroyed, path: @redirect.source_path), status: :see_other
      end

      # All redirects, as a CSV download
      def export
        send_data RedirectCsv.export, filename: "redirects-#{Date.current.iso8601}.csv", type: "text/csv"
      end

      def import_form
      end

      def import
        @result = RedirectCsv.new(params[:file]).import

        if @result.success?
          redirect_to index_path, notice: notice_t(:imported, **@result.to_h.slice(:created, :updated, :unchanged)),
                                  status: :see_other
        else
          render :import_form, status: :unprocessable_content
        end
      end

      private

      def set_redirect
        @redirect = Redirect.find(params[:id])
      end

      def redirect_params
        params.require(:redirect).permit(:source_path, :target, :status_code, :active, :notes)
      end

      def filter_params
        { q: @query || params[:q].presence }.compact
      end

      def index_path
        editor_maglev_redirects_redirects_path(**maglev_editing_route_context, **filter_params)
      end
    end
  end
end
