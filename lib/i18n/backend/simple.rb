# frozen_string_literal: true

require 'i18n/backend/base'

module I18n
  module Backend
    # A simple backend that reads translations from YAML files and stores them in
    # an in-memory hash. Relies on the Base backend.
    #
    # The implementation is provided by a Implementation module allowing to easily
    # extend Simple backend's behavior by including modules. E.g.:
    #
    #     module I18n::Backend::Pluralization
    #       def pluralize(*args)
    #         # extended pluralization logic
    #         super
    #       end
    #     end
    #     
    #     I18n::Backend::Simple.include(I18n::Backend::Pluralization)
    class Simple
      module Implementation
        include Base
        
        # Mutex to ensure that concurrent translations loading will be thread-safe
        MUTEX = Mutex.new

        def initialized?
          @initialized ||= false
        end

        # Stores translations for the given locale in memory.
        # This uses a deep merge for the translations hash, so existing
        # translations will be overwritten by new ones only at the deepest
        # level of the hash.
        def store_translations(locale, data, options = EMPTY_HASH)
          if I18n.enforce_available_locales &&
            I18n.available_locales_initialized? &&
            !I18n.locale_available?(locale)
            return data
          end
          locale = locale.to_sym
          translations[locale] ||= Concurrent::Hash.new
          data = Utils.deep_symbolize_keys(data) unless options.fetch(:skip_symbolize_keys, false)
          MUTEX.synchronize { Utils.deep_merge!(translations[locale], data) }
        end

        # Get available locales from the translations hash
        def available_locales
          init_translations unless initialized?
          translations.inject([]) do |locales, (locale, data)|
            locales << locale unless data.size <= 1 && (data.empty? || data.has_key?(:i18n))
            locales
          end
        end

        # Clean up translations hash and set initialized to false on reload!
        def reload!
          @initialized = false
          @translations = nil
          super
        end

        def eager_load!
          init_translations unless initialized?
          super
        end

        def translations(do_init: false)
          # To avoid returning empty translations,
          # call `init_translations`
          init_translations if do_init && !initialized?

          @translations ||= Concurrent::Hash.new do |h, k|
            MUTEX.synchronize do
              h[k] = Concurrent::Hash.new
            end
          end
        end

      protected

        def init_translations
          load_translations
          @initialized = true
        end

        # Looks up a translation from the translations hash. Returns nil if
        # either key is nil, or locale, scope or key do not exist as a key in the
        # nested translations hash. Splits keys or scopes containing dots
        # into multiple keys, i.e. <tt>currency.format</tt> is regarded the same as
        # <tt>%w(currency format)</tt>.
        def lookup(locale, key, scope = [], options = EMPTY_HASH)
          init_translations unless initialized?
          separator = options[:separator] || I18n.default_separator

          result = lookup_segment(translations, I18n.normalized_key_parts(locale, separator), locale, options)
          return nil if result.nil?

          unless scope.nil? || (scope.is_a?(Array) && scope.empty?)
            result = lookup_segment(result, I18n.normalized_key_parts(scope, separator), locale, options)
            return nil if result.nil?
          end

          lookup_segment(result, I18n.normalized_key_parts(key, separator), locale, options)
        end

        private

        def lookup_segment(result, keys, locale, options)
          i = 0
          len = keys.length
          while i < len
            return nil unless result.is_a?(Hash)
            _key = keys[i]
            value = result[_key]
            if value.nil? && !result.key?(_key)
              _key = _key.to_s.to_sym
              value = result[_key]
              return nil if value.nil? && !result.key?(_key)
            end
            result = value.is_a?(Symbol) ? resolve_entry(locale, _key, value, Utils.except(options.merge(:scope => nil), :count)) : value
            i += 1
          end
          result
        end
      end

      include Implementation
    end
  end
end
