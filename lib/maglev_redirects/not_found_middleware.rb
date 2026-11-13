module MaglevRedirects
  # Records GET requests that end in a 404 (NotFoundPath), whatever produced it: an unknown
  # route, a missing or hidden Maglev page, or the host app's own records. It sits just
  # outside Rails' error pages, so it sees the final status, and it only watches: visitors
  # still get the normal 404 page.
  #
  # Not reloaded in development; it looks up `NotFoundPath` on each request.
  class NotFoundMiddleware
    def initialize(app)
      @app = app
    end

    def call(env)
      status, headers, body = @app.call(env)

      if status.to_i == 404 && env["REQUEST_METHOD"] == "GET" && MaglevRedirects.config.record_not_found
        request = ActionDispatch::Request.new(env)
        MaglevRedirects::NotFoundPath.record(request.path_info, referrer: request.referer, user_agent: request.user_agent)
      end

      [ status, headers, body ]
    end
  end
end
