module MaglevRedirects
  class Configuration
    # Bot and vulnerability-scanner probing, not worth recording as 404s. Old WordPress content
    # (/wp-content/uploads/... PDFs and images) is still recorded, since it's worth redirecting.
    DEFAULT_IGNORED_NOT_FOUND_PATHS = %r{
      \.(php\d?|aspx?|jsp|cgi|env|git|sql|bak|old|ini|log|ya?ml|config)\z |
      \A/(\.|wp-admin|wp-login|wp-includes|xmlrpc|cgi-bin|phpmyadmin|vendor/)
    }ix

    # Path prefixes the app owns. Redirecting them could lock editors out of the editor, and
    # their 404s aren't content problems. Add the host app's own areas (e.g. "/admin").
    attr_accessor :reserved_paths

    # Each server process keeps the active redirects in memory and reloads them this often,
    # so changes made in another process show up quickly. Changes in this one apply right away.
    attr_accessor :cache_ttl

    # Whether 404s are recorded in the 404 log
    attr_accessor :record_not_found

    # 404 paths matching this are not recorded (nil to record everything)
    attr_accessor :ignored_not_found_paths

    # 404 paths not seen for this long are deleted by NotFoundPathCleanupJob
    attr_accessor :not_found_retention

    # Whether HTML 404s render the Maglev page at not_found_page_path (when it's published).
    # Installs MaglevRedirects::ExceptionsApp unless the app has its own config.exceptions_app.
    attr_accessor :not_found_page

    # Path of the (hidden) Maglev page shown for 404s, without a leading "/"
    attr_accessor :not_found_page_path

    def initialize
      @reserved_paths = %w[/maglev /assets /rails /cable /up]
      @cache_ttl = 30.seconds
      @record_not_found = true
      @ignored_not_found_paths = DEFAULT_IGNORED_NOT_FOUND_PATHS
      @not_found_retention = 90.days
      @not_found_page = true
      @not_found_page_path = "404"
    end
  end
end
