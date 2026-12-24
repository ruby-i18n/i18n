# encoding: utf-8
require 'test_helper'

class I18nTest < I18n::TestCase
  def setup
    super
    store_translations(:en, :currency => { :format => { :separator => '.', :delimiter => ',', } })
    store_translations(:nl, :currency => { :format => { :separator => ',', :delimiter => '.', } })
    store_translations(:en, "true" => "Yes", "false" => "No")
  end

  test "exposes its VERSION constant" do
    assert I18n::VERSION
  end

  test "uses the simple backend by default" do
    assert I18n.backend.is_a?(I18n::Backend::Simple)
  end

  test "can set the backend" do
    begin
      assert_nothing_raised { I18n.backend = self }
      assert_equal self, I18n.backend
    ensure
      I18n.backend = I18n::Backend::Simple.new
    end
  end

  test "uses :en as a default_locale by default" do
    assert_equal :en, I18n.default_locale
  end

  test "can set the default locale" do
    begin
      assert_nothing_raised { I18n.default_locale = 'de' }
      assert_equal :de, I18n.default_locale
    ensure
      I18n.default_locale = :en
    end
  end

  test "default_locale= doesn't ignore junk" do
    assert_raises(NoMethodError) { I18n.default_locale = Class }
  end

  test "raises an I18n::InvalidLocale exception when setting an unavailable default locale" do
    begin
      I18n.config.enforce_available_locales = true
      assert_raises(I18n::InvalidLocale) { I18n.default_locale = :klingon }
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test "uses the default locale as a locale by default" do
    assert_equal I18n.default_locale, I18n.locale
  end

  test "sets the current locale to Thread.current or Fiber local" do
    assert_nothing_raised { I18n.locale = 'de' }
    assert_equal :de, I18n.locale
    if Fiber.respond_to?(:[])
      assert_equal :de, Fiber[:i18n_config].locale
    else
      assert_equal :de, Thread.current.thread_variable_get(:i18n_config).locale
    end
    I18n.locale = :en
  end

  test "locale= doesn't ignore junk" do
    assert_raises(NoMethodError) { I18n.locale = Class }
  end

  test "raises an I18n::InvalidLocale exception when setting an unavailable locale" do
    begin
      I18n.config.enforce_available_locales = true
      assert_raises(I18n::InvalidLocale) { I18n.locale = :klingon }
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test "can set the configuration object" do
    begin
      I18n.config = self
      assert_equal self, I18n.config
      if Fiber.respond_to?(:[])
        assert_equal self, Fiber[:i18n_config]
      else
        assert_equal self, Thread.current.thread_variable_get(:i18n_config)
      end
    ensure
      ::I18n::Config.new.set!
    end
  end

  test "config#with returns a copied configuration with overrides" do
    base = I18n::Config.new
    base.locale = :en

    copy = base.with(locale: :de)

    assert_equal :en, base.locale
    assert_equal :de, copy.locale
    refute_equal base.object_id, copy.object_id
  end

  test "config#with raises when an unknown attribute is passed" do
    assert_raises(NoMethodError) { I18n::Config.new.with(unknown_attribute: true) }
  end

  test "config#set! stores a frozen config and keeps I18n setters usable" do
    I18n.available_locales = [:en, :de]
    config = I18n::Config.new.with(locale: :en)

    assert_same config, config.set!
    assert_same config, I18n.config
    assert config.frozen?
    assert_raises(FrozenError) { config.locale = :de }

    I18n.locale = :de
    refute_same config, I18n.config
    assert_equal :en, config.locale
    assert_equal :de, I18n.locale
  end

  test "locale is not shared between configurations" do
    a = I18n::Config.new
    b = I18n::Config.new
    a.locale = :fr
    b.locale = :es
    assert_equal :fr, a.locale
    assert_equal :es, b.locale
    assert_equal :en, I18n.locale
  end

  test "other options are shared between configurations" do
    begin
      a = I18n::Config.new
      b = I18n::Config.new
      a.default_locale = :fr
      b.default_locale = :es
      assert_equal :es, a.default_locale
      assert_equal :es, b.default_locale
      assert_equal :es, I18n.default_locale
    ensure
      I18n.default_locale = :en
    end
  end

  test "uses a dot as a default_separator by default" do
    assert_equal '.', I18n.default_separator
  end

  test "can set the default_separator" do
    begin
      assert_nothing_raised { I18n.default_separator = "\001" }
    ensure
      I18n.default_separator = '.'
    end
  end

  test "normalize_keys normalizes given locale, keys and scope to an array of single-key symbols" do
    assert_equal [:en, :foo, :bar], I18n.normalize_keys(:en, :bar, :foo)
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, :'baz.buz', :'foo.bar')
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, 'baz.buz', 'foo.bar')
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, %w(baz buz), %w(foo bar))
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, [:baz, :buz], [:foo, :bar])
  end

  test "normalize_keys discards empty keys" do
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, :'baz..buz', :'foo..bar')
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, :'baz......buz', :'foo......bar')
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, ['baz', nil, '', 'buz'], ['foo', nil, '', 'bar'])
  end

  test "normalize_keys uses a given separator" do
    assert_equal [:en, :foo, :bar, :baz, :buz], I18n.normalize_keys(:en, :'baz|buz', :'foo|bar', '|')
  end

  test "normalize_keys normalizes given locale with separator" do
    assert_equal [:en, :foo, :bar, :baz], I18n.normalize_keys(:"en.foo", :baz, :bar)
  end

  test "can set the exception_handler" do
    begin
      previous_exception_handler = I18n.exception_handler
      assert_nothing_raised { I18n.exception_handler = :custom_exception_handler }
    ensure
      I18n.exception_handler = previous_exception_handler
    end
  end

  test "uses a custom exception handler set to I18n.exception_handler" do
    begin
      previous_exception_handler = I18n.exception_handler
      I18n.exception_handler = :custom_exception_handler
      I18n.expects(:custom_exception_handler)
      I18n.translate :bogus
    ensure
      I18n.exception_handler = previous_exception_handler
    end
  end

  test "uses a custom exception handler passed as an option" do
    I18n.expects(:custom_exception_handler)
    I18n.translate(:bogus, :exception_handler => :custom_exception_handler)
  end

  test "delegates translate calls to the backend" do
    I18n.backend.expects(:translate).with('de', :foo, {})
    I18n.translate :foo, :locale => 'de'
  end

  test "delegates localize calls to the backend" do
    I18n.backend.expects(:localize).with('de', :whatever, :default, {})
    I18n.localize :whatever, :locale => 'de'
  end

  test "translate given no locale uses the current locale" do
    I18n.backend.expects(:translate).with(:en, :foo, {})
    I18n.translate :foo
  end

  test "translate works with nested symbol keys" do
    assert_equal ".", I18n.t(:'currency.format.separator')
  end

  test "translate works with nested string keys" do
    assert_equal ".", I18n.t('currency.format.separator')
  end

  test "translate with an array as a scope works" do
    assert_equal ".", I18n.t(:separator, :scope => %w(currency format))
  end

  test "translate with an array containing dot separated strings as a scope works" do
    assert_equal ".", I18n.t(:separator, :scope => ['currency.format'])
  end

  test "translate with an array of keys and a dot separated string as a scope works" do
    assert_equal [".", ","], I18n.t(%w(separator delimiter), :scope => 'currency.format')
  end

  test "translate with an array of dot separated keys and a scope works" do
    assert_equal [".", ","], I18n.t(%w(format.separator format.delimiter), :scope => 'currency')
  end

  # def test_translate_given_no_args_raises_missing_translation_data
  #   assert_equal "Translation missing: en, no key", I18n.t
  # end

  test "translate given a bogus key returns an error message" do
    assert_equal "Translation missing: en.bogus", I18n.t(:bogus)
  end

  test "translate given multiple bogus keys returns an array of error messages" do
    assert_equal(
      ["Translation missing: en.bogus", "Translation missing: en.also_bogus"],
      I18n.t([:bogus, :also_bogus]),
    )
  end

  test "translate given an empty string as a key raises an I18n::ArgumentError" do
    assert_raises(I18n::ArgumentError) { I18n.t("") }
  end

  test "translate given an empty symbol as a key raises an I18n::ArgumentError" do
    assert_raises(I18n::ArgumentError) { I18n.t(:"") }
  end

  test "translate given an array with empty string as a key raises an I18n::ArgumentError" do
    assert_raises(I18n::ArgumentError) { I18n.t(["", :foo]) }
  end

  test "translate given an empty array as a key returns empty array" do
    assert_equal [], I18n.t([])
  end

  test "translate given nil returns nil" do
    assert_nil I18n.t(nil)
  end

  test "translate given an unavailable locale rases an I18n::InvalidLocale" do
    begin
      I18n.config.enforce_available_locales = true
      assert_raises(I18n::InvalidLocale) { I18n.t(:foo, :locale => 'klingon') }
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test "translate given true as a key works" do
    assert_equal "Yes", I18n.t(true)
  end

  test "translate given false as a key works" do
    assert_equal "No", I18n.t(false)
  end

  test "translate raises Disabled if locale is false" do
    I18n.with_locale(false) do
      assert_raises I18n::Disabled do
        I18n.t('foo')
      end

      assert_equal 'Translation missing: en.foo', I18n.t('foo', locale: :en)
    end
  end

  test "available_locales can be replaced at runtime" do
    begin
      I18n.config.enforce_available_locales = true
      assert_raises(I18n::InvalidLocale) { I18n.t(:foo, :locale => 'klingon') }
      old_locales, I18n.config.available_locales = I18n.config.available_locales, [:klingon]
      I18n.t(:foo, :locale => 'klingon')
    ensure
      I18n.config.enforce_available_locales = false
      I18n.config.available_locales = old_locales
    end
  end

  test "available_locales_set should return a set" do
    assert_equal Set, I18n.config.available_locales_set.class
    assert_equal I18n.config.available_locales.size * 2, I18n.config.available_locales_set.size
  end

  test "interpolation_keys returns an array of keys" do
    store_translations(:en, "example_two" => "Two interpolations %{foo} %{bar}")
    assert_equal ["foo", "bar"], I18n.interpolation_keys("example_two")
  end

  test "interpolation_keys returns an empty array when no interpolations " do
    store_translations(:en, "example_zero" => "Zero interpolations")
    assert_equal [], I18n.interpolation_keys("example_zero")
  end

  test "interpolation_keys returns an empty array when missing translation " do
    assert_equal [], I18n.interpolation_keys("does-not-exist")
  end

  test "interpolation_keys returns an empty array when nested translation" do
    store_translations(:en, "example_nested" => { "one" => "One %{foo}", "two" => "Two %{bar}" })
    assert_equal [], I18n.interpolation_keys("example_nested")
  end

  test "interpolation_keys returns an array of keys when translation is an Array" do
    store_translations(:en, "example_array" => ["One %{foo}", ["Two %{bar}", ["Three %{baz}"]]])
    assert_equal ["foo", "bar", "baz"], I18n.interpolation_keys("example_array")
  end

  test "interpolation_keys raises I18n::ArgumentError when non-string argument" do
    assert_raises(I18n::ArgumentError) { I18n.interpolation_keys(["bad-argument"]) }
  end

  test "exists? given nil raises I18n::ArgumentError" do
    assert_raises(I18n::ArgumentError) { I18n.exists?(nil) }
  end

  test "exists? given an existing key will return true" do
    assert_equal true, I18n.exists?(:currency)
  end

  test "exists? given a non-existing key will return false" do
    assert_equal false, I18n.exists?(:bogus)
  end

  test "exists? given an existing dot-separated key will return true" do
    assert_equal true, I18n.exists?('currency.format.delimiter')
  end

  test "exists? given a non-existing dot-separated key will return false" do
    assert_equal false, I18n.exists?('currency.format.bogus')
  end

  test "exists? given an existing key and an existing locale will return true" do
    assert_equal true, I18n.exists?(:currency, :nl)
  end

  test "exists? given an existing key and a scope will return true" do
    assert_equal true, I18n.exists?(:delimiter, scope: [:currency, :format])
  end

  test "exists? given a non-existing key and an existing locale will return false" do
    assert_equal false, I18n.exists?(:bogus, :nl)
  end

  test "exists? raises Disabled if locale is false" do
    I18n.with_locale(false) do
      assert_raises I18n::Disabled do
        I18n.exists?(:bogus)
      end

      assert_equal false, I18n.exists?(:bogus, :nl)
    end
  end

  test "localize given nil raises an I18n::ArgumentError" do
    assert_raises(I18n::ArgumentError) { I18n.l nil }
  end

  test "localize given nil and default returns default" do
    assert_nil I18n.l(nil, :default => nil)
  end

  test "localize given an Object raises an I18n::ArgumentError" do
    assert_raises(I18n::ArgumentError) { I18n.l Object.new }
  end

  test "localize given an unavailable locale rases an I18n::InvalidLocale" do
    begin
      I18n.config.enforce_available_locales = true
      assert_raises(I18n::InvalidLocale) { I18n.l(Time.now, :locale => 'klingon') }
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test "localize raises Disabled if locale is false" do
    I18n.with_locale(false) do
      assert_raises I18n::Disabled do
        I18n.l(Time.now)
      end
    end
  end

  test "can use a lambda as an exception handler" do
    begin
      previous_exception_handler = I18n.exception_handler
      I18n.exception_handler = Proc.new { |exception, locale, key, options| key }
      assert_equal :test_proc_handler, I18n.translate(:test_proc_handler)
    ensure
      I18n.exception_handler = previous_exception_handler
    end
  end

  test "can use an object responding to #call as an exception handler" do
    begin
      previous_exception_handler = I18n.exception_handler
      I18n.exception_handler = Class.new do
        def call(exception, locale, key, options); key; end
      end.new
      assert_equal :test_proc_handler, I18n.translate(:test_proc_handler)
    ensure
      I18n.exception_handler = previous_exception_handler
    end
  end

  test "I18n.with_locale temporarily sets the given locale" do
    store_translations(:en, :foo => 'Foo in :en')
    store_translations(:de, :foo => 'Foo in :de')
    store_translations(:pl, :foo => 'Foo in :pl')

    I18n.with_locale      { assert_equal [:en, 'Foo in :en'], [I18n.locale, I18n.t(:foo)] }
    I18n.with_locale(:de) { assert_equal [:de, 'Foo in :de'], [I18n.locale, I18n.t(:foo)] }
    I18n.with_locale(:pl) { assert_equal [:pl, 'Foo in :pl'], [I18n.locale, I18n.t(:foo)] }
    I18n.with_locale(:en) { assert_equal [:en, 'Foo in :en'], [I18n.locale, I18n.t(:foo)] }

    assert_equal I18n.default_locale, I18n.locale
  end

  test "I18n.with_locale resets the locale in case of errors" do
    assert_raises(I18n::ArgumentError) { I18n.with_locale(:pl) { raise I18n::ArgumentError } }
    assert_equal I18n.default_locale, I18n.locale
  end

  test "I18n.transliterate handles I18n::ArgumentError exception" do
    I18n::Backend::Transliterator.stubs(:get).raises(I18n::ArgumentError)
    I18n.exception_handler.expects(:call).raises(I18n::ArgumentError)
    assert_raises(I18n::ArgumentError) {
      I18n.transliterate("ąćó")
    }
  end

  test "I18n.transliterate raises I18n::ArgumentError exception" do
    I18n::Backend::Transliterator.stubs(:get).raises(I18n::ArgumentError)
    I18n.exception_handler.expects(:call).never
    assert_raises(I18n::ArgumentError) {
      I18n.transliterate("ąćó", :raise => true)
    }
  end

  test "transliterate given an unavailable locale rases an I18n::InvalidLocale" do
    begin
      I18n.config.enforce_available_locales = true
      assert_raises(I18n::InvalidLocale) { I18n.transliterate('string', :locale => 'klingon') }
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test "transliterate non-ASCII chars not in map with default replacement char" do
    assert_equal "???", I18n.transliterate("日本語")
  end

  test "I18n.locale_available? returns true when the passed locale is available" do
    I18n.available_locales = [:en, :de]
    assert_equal true, I18n.locale_available?(:de)
  end

  test "I18n.locale_available? returns true when the passed locale is a string and is available" do
    I18n.available_locales = [:en, :de]
    assert_equal true, I18n.locale_available?('de')
  end

  test "I18n.locale_available? returns false when the passed locale is unavailable" do
    assert_equal false, I18n.locale_available?(:klingon)
  end

  test "I18n.enforce_available_locales! raises an I18n::InvalidLocale when the passed locale is unavailable" do
    begin
      I18n.config.enforce_available_locales = true
      assert_raises(I18n::InvalidLocale) { I18n.enforce_available_locales!(:klingon) }
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test "I18n.enforce_available_locales! does nothing when the passed locale is available" do
    I18n.available_locales = [:en, :de]
    begin
      I18n.config.enforce_available_locales = true
      assert_nothing_raised { I18n.enforce_available_locales!(:en) }
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test "I18n.enforce_available_locales config can be set to false" do
    begin
      I18n.config.enforce_available_locales = false
      assert_equal false, I18n.config.enforce_available_locales
    ensure
      I18n.config.enforce_available_locales = false
    end
  end

  test 'I18n.reload! reloads the set of locales that are enforced' do
    begin
      # Clear the backend that affects the available locales and somehow can remain
      # set from the last running test.
      # For instance, it contains enough translations to cause a false positive with
      # this test when ran with --seed=50992
      I18n.backend = I18n::Backend::Simple.new

      assert !I18n.available_locales.include?(:de), "Available locales should not include :de at this point"

      I18n.enforce_available_locales = true

      assert_raises(I18n::InvalidLocale) { I18n.default_locale = :de }
      assert_raises(I18n::InvalidLocale) { I18n.locale = :de }

      store_translations(:de, :foo => 'Foo in :de')

      assert_raises(I18n::InvalidLocale) { I18n.default_locale = :de }
      assert_raises(I18n::InvalidLocale) { I18n.locale = :de }

      I18n.reload!

      store_translations(:en, :foo => 'Foo in :en')
      store_translations(:de, :foo => 'Foo in :de')
      store_translations(:pl, :foo => 'Foo in :pl')

      assert I18n.available_locales.include?(:de), ":de should now be allowed"
      assert I18n.available_locales.include?(:en), ":en should now be allowed"
      assert I18n.available_locales.include?(:pl), ":pl should now be allowed"

      assert_nothing_raised { I18n.default_locale = I18n.locale = :en }
      assert_nothing_raised { I18n.default_locale = I18n.locale = :de }
      assert_nothing_raised { I18n.default_locale = I18n.locale = :pl }
    ensure
      I18n.enforce_available_locales = false
    end
  end

  test "can reserve a key" do
    begin
      stub_const(I18n, :RESERVED_KEYS, []) do
        I18n.reserve_key(:foo)
        I18n.reserve_key("bar")

        assert I18n::RESERVED_KEYS.include?(:foo)
        assert I18n::RESERVED_KEYS.include?(:bar)
      end
    ensure
      I18n.instance_variable_set(:@reserved_keys_pattern, nil)
    end
  end

  test "I18n.locale is preserved in Fiber context" do
    I18n.available_locales = [:en, :ja]
    I18n.default_locale = :ja
    I18n.locale = :en

    fiber_locale = nil
    Fiber.new do
      fiber_locale = I18n.locale
    end.resume

    assert_equal :en, fiber_locale
  end

  test "I18n.locale is isolated between concurrent Fibers" do
    skip "Fiber storage requires Ruby 3.2+" unless Fiber.respond_to?(:[])
    I18n.available_locales = [:en, :ja]
    I18n.default_locale = :en
    I18n.locale = :en

    fiber_ja = Fiber.new do
      I18n.locale = :ja
      Fiber.yield I18n.locale
      I18n.locale
    end

    fiber_en = Fiber.new do
      I18n.locale = :en
      Fiber.yield I18n.locale
      I18n.locale
    end

    assert_equal :ja, fiber_ja.resume
    assert_equal :en, fiber_en.resume
    assert_equal :ja, fiber_ja.resume
    assert_equal :en, fiber_en.resume
  end

  test "I18n.locale write in child Fiber does not leak to parent" do
    skip "Fiber storage requires Ruby 3.2+" unless Fiber.respond_to?(:[])

    I18n.available_locales = [:en, :ja]
    I18n.default_locale = :en
    I18n.locale = :en

    parent_locale = I18n.locale
    parent_config_id = I18n.config.object_id

    child_saw_locale = nil
    child_config_id = nil

    Fiber.new do
      child_saw_locale = I18n.locale
      child_config_id = I18n.config.object_id

      I18n.locale = :ja
      assert_equal :ja, I18n.locale
    end.resume

    assert_equal parent_locale, I18n.locale
    assert_equal :en, child_saw_locale
    refute_equal parent_config_id, child_config_id
  end

  test "reserved key cache stays in sync with reserve_key and stubbed RESERVED_KEYS" do
    begin
      store_translations(:en, :hello => 'Hello %{custom_reserved}', :plain => 'Plain')
      stub_const(I18n, :RESERVED_KEYS, I18n::RESERVED_KEYS.dup) do
        I18n.reserve_key(:custom_reserved)
        assert_equal 'Plain', I18n.t(:plain, custom_reserved: 'ignored')
        assert_raises(I18n::ReservedInterpolationKey) do
          I18n.t(:hello, default: 'fallback')
        end
      end
      assert_equal 'Hello world', I18n.t(:hello, custom_reserved: 'world')
    ensure
      I18n.instance_variable_set(:@reserved_keys_pattern, nil)
      I18n.instance_variable_set(:@reserved_keys_hash_size, nil)
    end
  end

  test "lookup handles false, nil, and string-key fallback values without combined key array" do
    store_translations(:en, :nested => { :flag => false, :empty => nil, :'1' => 'one' })

    assert_equal false, I18n.t('nested.flag', default: 'fallback')
    assert_equal 'fallback', I18n.t('nested.empty', default: 'fallback')
    assert_equal 'one', I18n.t('nested.1', default: 'fallback')
  end
end
