require "maglev"
require "maglev_redirects/version"
require "maglev_redirects/configuration"
require "maglev_redirects/engine"

# Redirects, a 404 log and an editable 404 page for Maglev CMS.
#
#   MaglevRedirects.configure do |config|
#     config.reserved_paths += %w[/admin /users]
#   end
module MaglevRedirects
  class << self
    def config
      @config ||= Configuration.new
    end

    def configure
      yield config
      config
    end

    # A leading "/", no query string or fragment, no trailing "/" (except the root),
    # percent-decoded and with repeated slashes squeezed. A full URL is reduced to its path,
    # so "https://old.site/a/?b=1" is "/a".
    def normalize_path(value)
      return value if value.blank?

      path = value.to_s.strip
      path = URI.parse(path).path.to_s if path.match?(%r{\A[a-z][a-z0-9+.-]*://}i)
      path = path.split(/[?#]/, 2).first.to_s
      path = Rack::Utils.unescape_path(path).scrub
      path = "/#{path}" unless path.start_with?("/")
      path = path.squeeze("/")
      path.length > 1 ? path.delete_suffix("/") : path
    rescue URI::InvalidURIError
      value
    end

    # The lookup key for a path: normalized and downcased, so matching ignores case
    def path_key(value)
      normalize_path(value)&.downcase
    end

    # Whether a path belongs to the app itself (the Maglev editor, assets...) and so must never
    # be redirected or logged as a 404
    def reserved_path?(path)
      key = path.to_s.downcase
      config.reserved_paths.any? do |prefix|
        prefix = prefix.downcase
        key == prefix || key.start_with?("#{prefix}/")
      end
    end
  end
end
