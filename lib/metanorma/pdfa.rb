# frozen_string_literal: true

module Metanorma
  # The PDF Association ("PDFa") document class: a direct Metanorma flavor
  # over the Ribose base flavor, owned by this gem.
  module Pdfa
    autoload :VERSION, "#{__dir__}/pdfa/version"
    autoload :Configuration, "#{__dir__}/pdfa/configuration"
    autoload :Processor, "#{__dir__}/pdfa/processor"
    autoload :Document, "#{__dir__}/pdfa/document"

    # The data directory shipped by this gem: the flavor config,
    # PDF/HTML stylesheets, theme and site profiles, templates, i18n and
    # brand assets.
    DATA_DIR = File.expand_path("../../data/pdfa", __dir__)

    class << self
      # Register the gem-owned processor and direct flavor entry (in
      # Metanorma::Pdfa::Document) and the data directory as the PDFA
      # HTML theme home. Called at gem load; idempotent.
      def register!
        return if @registered

        # Autoloads document.rb, which registers the PDFA processor and
        # direct flavor-table entry.
        Metanorma::Pdfa::Document
        register_theme_home
        @registered = true
      end

      private

      # Register the data directory as a complete HTML theme home so
      # Metanorma::Html::Theme.load("pdfa") resolves here.
      def register_theme_home
        require "metanorma/html"
        return unless defined?(Metanorma::Html::Theme)
        return unless Metanorma::Html::Theme.respond_to?(:register_theme_dir)

        Metanorma::Html::Theme.register_theme_dir(DATA_DIR)
      rescue LoadError
        # metanorma-document unavailable; the theme home stays inert.
        nil
      end
    end
  end
end
