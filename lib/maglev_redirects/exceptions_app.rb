module MaglevRedirects
  # Rails' exceptions app (config.exceptions_app). HTML 404s for GET requests render the
  # site's 404 page, a hidden Maglev page editors lay out like any other (see
  # NotFoundPageController). Every other error, and any 404 that page can't answer (missing,
  # unpublished...), gets the fallback: by default the static pages in public/.
  #
  # It never raises: Rails would answer a failing exceptions app with a plain-text 500.
  class ExceptionsApp
    def initialize(fallback: nil)
      @fallback = fallback
    end

    def call(env)
      return fallback.call(env) unless not_found_page?(env)

      # The failed request's route params (controller, action...) would leak into the controller
      response = NotFoundPageController.action(:show).call(env.merge("action_dispatch.request.path_parameters" => {}))
      response.first == 404 ? response : fallback.call(env)
    rescue StandardError => error
      Rails.logger.error("[MaglevRedirects::ExceptionsApp] #{error.class}: #{error.message}; serving the static 404 page")
      fallback.call(env)
    end

    private

    def fallback
      @fallback ||= ActionDispatch::PublicExceptions.new(Rails.public_path.to_s)
    end

    def not_found_page?(env)
      return false unless MaglevRedirects.config.not_found_page

      request = ActionDispatch::Request.new(env)
      request.path_info == "/404" && (request.get? || request.head?) && request.formats.first == Mime[:html]
    end
  end
end
