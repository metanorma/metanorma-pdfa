# frozen_string_literal: true

require "metanorma-taste"

module Metanorma
  # The PDF Association ("PDFa") document class: a data-only Metanorma
  # taste over the Ribose base flavor, owned by this gem.
  module Pdfa
    autoload :VERSION, "metanorma/pdfa/version"

    # The taste data directory shipped by this gem: the taste config,
    # PDF/HTML stylesheets, theme and site profiles, templates, i18n and
    # brand assets.
    DATA_DIR = File.expand_path("../../data/pdfa", __dir__)

    class << self
      # Register the gem-owned taste and its theme home. Called at gem
      # load; idempotent.
      def register!
        return if @registered

        Metanorma::TasteRegister.register_taste_directory(DATA_DIR)
        register_flavor_entry
        register_theme_home
        @registered = true
      end

      private

      # Register the :pdfa taste entry in the metanorma-core flavor table
      # so resolution maps it to its ribose base flavor.
      def register_flavor_entry
        return unless defined?(Metanorma::Taste::FlavorRegistration)

        Metanorma::Taste::FlavorRegistration.register!
      rescue LoadError
        # metanorma-core unavailable; the lazy table pull registers it.
        nil
      end

      # Register the taste data directory as a complete HTML theme home
      # so Metanorma::Html::Theme.load("pdfa") resolves here.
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
