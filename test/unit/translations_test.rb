# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# The texts of the languages that are kept complete
class TranslationsTest < ActiveSupport::TestCase
  # Words that are not the term of Redmine, or not the term the other texts use
  OTHER_WORDS = { 'de' => /Problem/ }.freeze
  LANGUAGES = %w[nl fr de es].freeze

  def test_the_languages_have_every_english_text_with_its_interpolations
    wrong = LANGUAGES.index_with { |locale| differences(texts('en'), texts(locale)) }
    assert_equal({}, wrong.reject { |_, keys| keys.empty? })
  end

  OTHER_WORDS.each do |locale, words|
    define_method("test_#{locale}_uses_one_word_for_every_term") do
      assert_empty(texts(locale).select { |_, text| text.match?(words) })
    end
  end

  private

  # Every text of this plugin in one language: { 'label_x' => 'X', 'label_y.one' => 'Y' }
  def texts(locale)
    flatten(YAML.load_file(File.expand_path("../../config/locales/#{locale}.yml", __dir__))[locale])
  end

  def differences(english, translated)
    english.reject { |key, text| translated.key?(key) && names(text) == names(translated[key]) }.keys
  end

  def names(text)
    text.scan(/%\{\w+\}/).uniq.sort
  end

  def flatten(tree, prefix = nil)
    tree.each_with_object({}) do |(key, value), all|
      path = [prefix, key].compact.join('.')
      value.is_a?(Hash) ? all.merge!(flatten(value, path)) : all[path] = value.to_s
    end
  end
end
