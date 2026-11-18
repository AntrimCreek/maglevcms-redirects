module MaglevRedirects
  # Controllers in this namespace live inside the Maglev editor (and the Maglev public site),
  # so they use Maglev's routes, not the host app's: Rails binds a controller's url helpers
  # to the first namespace module answering this (see AbstractController::Railties::RoutesHelpers).
  def self.railtie_routes_url_helpers(include_path_helpers = true)
    Maglev.railtie_routes_url_helpers(include_path_helpers)
  end

  # Form params and partial names without the namespace (redirect[source_path], not
  # maglev_redirects_redirect[source_path])
  def self.use_relative_model_naming?
    true
  end

  class Engine < ::Rails::Engine
    # Follows redirects ahead of all routes, Maglev's catch-all page route included, and
    # records 404s just outside Rails' error pages, so it sees the final status
    initializer "maglev_redirects.middleware" do |app|
      require "maglev_redirects/redirect_middleware"
      require "maglev_redirects/not_found_middleware"

      app.middleware.use MaglevRedirects::RedirectMiddleware
      app.middleware.insert_before ActionDispatch::ShowExceptions, MaglevRedirects::NotFoundMiddleware
    end

    # HTML 404s render the editable 404 page. Runs after the app's initializers, so it sees
    # MaglevRedirects.configure and any exceptions_app the app set itself.
    initializer "maglev_redirects.exceptions_app", after: :load_config_initializers do |app|
      require "maglev_redirects/exceptions_app"
      next unless MaglevRedirects.config.not_found_page

      if app.config.exceptions_app.nil?
        app.config.exceptions_app = MaglevRedirects::ExceptionsApp.new
      else
        Rails.logger&.info(
          "[MaglevRedirects] config.exceptions_app is already set, so the editable 404 page is off. " \
          "To keep it, wrap your app: MaglevRedirects::ExceptionsApp.new(fallback: your_exceptions_app)"
        )
      end
    end

    # With maglevcms-snapshots, the redirects go in the site's snapshots (the 404 log doesn't:
    # it's traffic, not content). An initializer, so it runs whichever gem loads first. An
    # import skips the model's callbacks, so the lookup cache is cleared afterwards.
    initializer "maglev_redirects.snapshots" do
      next unless defined?(MaglevSnapshots)

      MaglevSnapshots.register(:redirects, models: %w[MaglevRedirects::Redirect],
                                           after_import: -> { MaglevRedirects::Redirect.clear_cache })
    end

    initializer "maglev_redirects.assets" do |app|
      if defined?(Sprockets) && app.config.respond_to?(:assets)
        app.config.assets.precompile += %w[maglev_redirects/editor.css]
      end
    end

    # The editor screens, inside Maglev's editor routes so they keep its locale/page context
    initializer "maglev_redirects.routes" do
      Maglev::Engine.routes.append do
        namespace :editor do
          scope ":locale/:page_id", as: :maglev_redirects do
            resources :redirects, controller: "/maglev_redirects/editor/redirects", except: :show do
              collection do
                get :export
                get :import, action: :import_form
                post :import
              end
            end

            resources :not_found_paths, controller: "/maglev_redirects/editor/not_found_paths",
                                        only: %i[index update destroy] do
              collection do
                delete :clear
                post :create_page
              end
            end
          end
        end
      end
    end

    # Adds the Redirects link to the editor's sidebar. to_prepare, so it's applied again to
    # the freshly loaded component class after each code reload in development.
    config.to_prepare do
      require "maglev_redirects/sidebar_link"
      sidebar = Maglev::Uikit::AppLayout::SidebarComponent
      sidebar.prepend(MaglevRedirects::SidebarLink) unless sidebar < MaglevRedirects::SidebarLink
    end
  end
end
