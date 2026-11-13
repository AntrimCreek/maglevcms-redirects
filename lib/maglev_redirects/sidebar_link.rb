module MaglevRedirects
  # Prepended into Maglev's editor sidebar (Maglev::Uikit::AppLayout::SidebarComponent) to
  # add the Redirects link after Maglev's own. The sidebar's links are slots filled by the
  # layout's block, which ViewComponent only runs when they're first read, so the link is
  # added there (before_render would be too early).
  module SidebarLink
    ICON = "arrow_right_long".freeze

    def links
      result = super
      return result if @maglev_redirects_link_added

      @maglev_redirects_link_added = true
      return result unless helpers.respond_to?(:maglev_editing_route_context)

      with_link(
        path: helpers.editor_maglev_redirects_redirects_path(helpers.maglev_editing_route_context),
        icon: ICON,
        active: helpers.controller.is_a?(MaglevRedirects::Editor::BaseController),
        label: helpers.t("maglev_redirects.editor.sidebar_label"),
        options: { data: { controller: "prevent-same-path" } }
      )
      super
    end
  end
end
