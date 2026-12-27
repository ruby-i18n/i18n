require 'test_helper'

class I18nBackendPluralizationFallbackTest < I18n::TestCase
  class Backend < I18n::Backend::Simple
    include I18n::Backend::Pluralization
    include I18n::Backend::Fallbacks
  end

  def setup
    super
    I18n.default_locale = :'en'
    I18n.backend = Backend.new

    store_translations('en', cat: { zero: 'cat', one: 'cat', other: 'cats' })
    store_translations('en-US', cat: { zero: 'no cat', one: nil, other: 'lots of cats' })

    store_translations('ru', cat: { one: 'кот', few: 'кошек', many: 'кошка', other: 'кошек' })
    # probably not a real locale but just to demonstrate
    store_translations('ru-US', cat: { one: nil, few: nil, many: nil, other: nil })
    store_translations('ru', i18n: { plural: { rule: russian_rule }})
  end

  test "fallbacks: nils are ignored and fallback is applied" do
    assert_equal "no cat", I18n.t("cat", count: 0, locale: "en-US")
    assert_equal "cat", I18n.t("cat", count: 0, locale: "en")

    assert_equal "cat", I18n.t("cat", count: 1, locale: "en-US")
    assert_equal "cat", I18n.t("cat", count: 1, locale: "en")

    assert_equal "lots of cats", I18n.t("cat", count: 2, locale: "en-US")
    assert_equal "cats", I18n.t("cat", count: 2, locale: "en")
  end

  test "fallbacks: nils are ignored and fallback is applied, with custom rule" do
    # more specs: https://github.com/svenfuchs/rails-i18n/blob/master/spec/unit/pluralization/east_slavic.rb
    assert_equal "кошка", I18n.t("cat", count: 0, locale: "ru")
    assert_equal "кошка", I18n.t("cat", count: 0, locale: "ru-US")

    assert_equal "кот", I18n.t("cat", count: 1, locale: "ru")
    assert_equal "кот", I18n.t("cat", count: 1, locale: "ru-US")

    assert_equal "кошек", I18n.t("cat", count: 2, locale: "ru")
    assert_equal "кошек", I18n.t("cat", count: 2, locale: "ru-US")

    assert_equal "кошек", I18n.t("cat", count: 1.5, locale: "ru")
    assert_equal "кошек", I18n.t("cat", count: 1.5, locale: "ru-US")
  end

  test "an English translation does not use the default Russian plural rule" do
    I18n.default_locale = :ru
    I18n.fallbacks = [I18n.default_locale]
    store_translations(:en, messages: { one: '%{count} message', other: '%{count} messages' })

    assert_equal "21 messages", I18n.t(:messages, locale: :en, count: 21)
  end

  test "the built-in plural rule works with a strict exception handler" do
    previous_handler = I18n.exception_handler
    I18n.exception_handler = ->(exception, *) { raise exception.to_exception }
    I18n.default_locale = :ru
    I18n.fallbacks = [I18n.default_locale]

    assert_equal "cats", I18n.t(:cat, locale: :en, count: 2)
    assert_raises(I18n::MissingTranslationData) { I18n.t(:missing, locale: :en) }
    assert_raises(I18n::MissingTranslationData) do
      I18n.t(:'i18n.plural.rule', locale: :en, resolve: false, fallback: false)
    end
  ensure
    I18n.exception_handler = previous_handler
  end

  test "a plural rule can be added after the first translation" do
    previous_handler = I18n.exception_handler
    I18n.exception_handler = ->(*) { nil }
    I18n.fallbacks = []
    [:fr, :'fr-CA'].each do |locale|
      store_translations(locale, items: { one: 'article', other: 'articles' })
      assert_equal "articles", I18n.t(:items, locale: locale, count: 0)
    end

    store_translations(:fr, i18n: { plural: { rule: ->(n) { n < 2 ? :one : :other } } })
    assert_equal "article", I18n.t(:items, locale: :fr, count: 0)
    assert_equal "article", I18n.t(:items, locale: :'fr-CA', count: 0)
  ensure
    I18n.exception_handler = previous_handler
  end

  test "a fallback translation inherits the plural rule of its parent locale" do
    I18n.fallbacks = I18n::Locale::Fallbacks.new(en: :'ru-RU')
    store_translations(:'ru-RU', messages: { one: '%{count} сообщение', other: '%{count} сообщений' })

    assert_equal "21 сообщение", I18n.t(:messages, locale: :en, count: 21)
  end

  test "a missing plural rule can be added to another backend in a chain" do
    I18n.fallbacks = []
    store_translations(:fr, items: { one: 'article', other: 'articles' })
    assert_equal "articles", I18n.t(:items, locale: :fr, count: 0)

    rules = I18n::Backend::Simple.new
    I18n.backend = I18n::Backend::Chain.new(I18n.backend, rules)
    assert_equal "articles", I18n.t(:items, locale: :fr, count: 0)

    rules.store_translations(:fr, i18n: { plural: { rule: ->(n) { n < 2 ? :one : :other } } })
    assert_equal "article", I18n.t(:items, locale: :fr, count: 0)
  end

  test "a backend can supply a rule after a miss without a local write" do
    rules = {}
    I18n.backend.define_singleton_method(:translate) do |locale, key, options = {}|
      key == :'i18n.plural.rule' ? rules[locale] : super(locale, key, options)
    end
    store_translations(:fr, items: { one: 'article', other: 'articles' })
    assert_equal "articles", I18n.t(:items, locale: :fr, count: 0)

    rules[:fr] = ->(n) { n < 2 ? :one : :other }
    assert_equal "article", I18n.t(:items, locale: :fr, count: 0)
  end

  test "a separator change can make a nested plural rule visible" do
    previous_separator = I18n.default_separator
    previous_handler = I18n.exception_handler
    I18n.exception_handler = ->(*) { nil }
    I18n.default_separator = '/'
    assert_equal "кошек", I18n.t(:cat, locale: :ru, count: 21)

    I18n.default_separator = '.'
    assert_equal "кот", I18n.t(:cat, locale: :ru, count: 21)
  ensure
    I18n.default_separator = previous_separator
    I18n.exception_handler = previous_handler
  end

  test "a backend can provide a read-only table of plural rules" do
    backend = Class.new(Backend) do
      def initialize
        super
        @pluralizers = { fr: ->(n) { n < 2 ? :one : :other } }.freeze
      end

      protected

      attr_reader :pluralizers
    end
    I18n.backend = backend.new
    items = { one: 'article', other: 'articles' }
    assert_equal "article", I18n.t(nil, locale: :fr, count: 0, default: items)

    I18n.reload!
    assert_equal "article", I18n.t(nil, locale: :fr, count: 0, default: items)
  end

  test "reload discards cached plural rules" do
    I18n.fallbacks = []
    assert_equal "кот", I18n.t(:cat, locale: :ru, count: 21)

    I18n.reload!
    cats = { one: 'кот', other: 'кошек' }
    assert_equal "кошек", I18n.t(:cat, locale: :ru, count: 21, default: cats)
  end

  test "rule lookup skips other languages but keeps mapped regions of the same language" do
    I18n.fallbacks = []
    store_translations(:'fr-CA', messages: { one: '%{count} message', other: '%{count} messages' })
    store_translations(:'fr-FR', i18n: { plural: { rule: ->(n) { n < 2 ? :one : :other } } })
    assert_equal "0 messages", I18n.t(:messages, locale: :'fr-CA', count: 0)

    I18n.fallbacks = I18n::Locale::Fallbacks.new(:'fr-CA' => [:ru, :'fr-FR'])
    assert_equal "0 message", I18n.t(:messages, locale: :'fr-CA', count: 0)
  end

  private

  # copied from https://github.com/svenfuchs/rails-i18n/blob/master/lib/rails_i18n/common_pluralizations/east_slavic.rb
  def russian_rule
    lambda do |n|
      n ||= 0
      mod10 = n % 10
      mod100 = n % 100

      if mod10 == 1 && mod100 != 11
        :one
      elsif (2..4).include?(mod10) && !(12..14).include?(mod100)
        :few
      elsif mod10 == 0 || (5..9).include?(mod10) || (11..14).include?(mod100)
        :many
      else
        :other
      end
    end
  end
end
