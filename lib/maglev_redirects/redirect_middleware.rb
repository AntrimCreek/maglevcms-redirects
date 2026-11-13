module MaglevRedirects
  # Follows Redirects before the request reaches the routes, so they win over every route,
  # Maglev's catch-all page route included. Only GET and HEAD requests outside the reserved
  # paths (the editor, assets...) are looked up. The visitor's query string carries over to
  # the target, so campaign tags survive the redirect.
  #
  # Not reloaded in development; it looks up `Redirect` on each request, so changes to the
  # model still apply.
  class RedirectMiddleware
    def initialize(app)
      @app = app
    end

    def call(env)
      request = Rack::Request.new(env)
      redirect = find_redirect(request)
      return @app.call(env) unless redirect

      MaglevRedirects::Redirect.record_hit(redirect[:id])
      headers = { "location" => location(redirect[:target], request.query_string), "cache-control" => "no-cache" }
      [ redirect[:status_code], headers, [] ]
    end

    private

    def find_redirect(request)
      return unless request.get? || request.head?
      return if MaglevRedirects.reserved_path?(request.path_info)

      MaglevRedirects::Redirect.lookup(request.path_info)
    end

    # The visitor's query string is appended to the target's own (before any #fragment)
    def location(target, query_string)
      return target if query_string.blank?

      path, fragment = target.split("#", 2)
      path = path.include?("?") ? "#{path}&#{query_string}" : "#{path}?#{query_string}"
      fragment ? "#{path}##{fragment}" : path
    end
  end
end
