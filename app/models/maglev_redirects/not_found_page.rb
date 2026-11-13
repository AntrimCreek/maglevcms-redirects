module MaglevRedirects
  # The site's 404 page: a regular Maglev page at config.not_found_page_path, created hidden
  # (visible: false) so it only shows up for 404s, never at its own URL or in menus. Editors
  # lay it out and publish it in the Maglev editor like any other page.
  module NotFoundPage
    class << self
      def path
        MaglevRedirects.config.not_found_page_path.to_s.delete_prefix("/").delete_suffix("/")
      end

      # The page in the site's default locale, or nil
      def find(site = Maglev::Site.first)
        return unless site

        Maglev::Page.by_path(path, site.default_locale_prefix).first
      end

      # :missing, :unpublished (never published) or :published
      def status(site = Maglev::Site.first)
        page = find(site)
        return :missing unless page

        page.published? ? :published : :unpublished
      end

      # => the new Maglev::Page (check #persisted?), :exists or :no_site
      def create(title: I18n.t("maglev_redirects.not_found_page.default_title"))
        services = Maglev.services(context: nil)
        site = services.fetch_site.call # also sets the locales the page is translated in
        return :exists if find(site)

        services.create_page.call(attributes: { title:, path:, visible: false }, site:)
      rescue Maglev::Errors::SiteNotFound
        :no_site
      end
    end
  end
end
