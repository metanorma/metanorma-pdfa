Encoding.default_external = Encoding::UTF_8
Encoding.default_internal = Encoding::UTF_8

source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}" }

gemspec

# Site build dependencies for the PDFA collection pipeline. The sources in
# rendering.yml are checked out by the workflow (or supplied locally with
# --source-root) and compiled with the metanorma CLI libraries.
gem "metanorma-plugin-lutaml", "~> 0.7.116"
gem "metanorma-plugin-plantuml", "~> 1.0.17"

# The config-driven collection pipeline (`metanorma-document collection
# validate|plan|build`) — released in 0.5.42.
gem "metanorma-document", "~> 0.5.42"
