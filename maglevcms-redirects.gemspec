require_relative "lib/maglev_redirects/version"

Gem::Specification.new do |spec|
  spec.name        = "maglevcms-redirects"
  spec.version     = MaglevRedirects::VERSION
  spec.authors     = [ "Eric R Cochran" ]
  spec.email       = [ "eric.r.cochran@gmail.com" ]
  spec.summary     = "301/302 redirects, a 404 log and an editable 404 page for Maglev CMS"
  spec.description = "Manage redirects and track 404s from inside the Maglev editor, import and export " \
                     "redirects as CSV (WordPress Redirection exports included), and lay out the 404 page " \
                     "as a regular Maglev page."
  spec.homepage    = "https://github.com/AntrimCreek/maglevcms-redirects"
  spec.metadata["source_code_uri"] = spec.homepage
  # Private for now: blocks an accidental `gem push` to rubygems.org. Remove to publish there.
  spec.metadata["allowed_push_host"] = "https://rubygems.pkg.github.com/AntrimCreek"
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,lib}/**/*", "MIT-LICENSE", "Rakefile", "README.md"]
  end

  spec.add_dependency "csv"
  spec.add_dependency "maglevcms", "~> 3.1"
  spec.add_dependency "rails", ">= 7.2", "< 9"
end
