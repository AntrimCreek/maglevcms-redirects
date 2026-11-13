namespace :maglev_redirects do
  desc "Creates the hidden Maglev page shown for 404s (config.not_found_page_path)"
  task create_not_found_page: :environment do
    result = MaglevRedirects::NotFoundPage.create
    case result
    when :exists then puts "The 404 page (/#{MaglevRedirects::NotFoundPage.path}) already exists."
    when :no_site then abort "No Maglev site yet: run bin/rails maglev:create_site first."
    else
      puts "Created the 404 page (/#{MaglevRedirects::NotFoundPage.path}). Lay it out and publish it in the Maglev editor."
    end
  end
end
