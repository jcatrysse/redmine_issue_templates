# frozen_string_literal: true

# This file is copied to spec/ when you run 'rails generate rspec:install'
ENV['RAILS_ENV'] ||= 'test'
require 'active_support/dependencies'
if ActiveSupport::Dependencies.autoload_paths.frozen?
  ActiveSupport::Dependencies.autoload_paths = ActiveSupport::Dependencies.autoload_paths.dup
end
if ActiveSupport::Dependencies.autoload_once_paths.frozen?
  ActiveSupport::Dependencies.autoload_once_paths = ActiveSupport::Dependencies.autoload_once_paths.dup
end
require File.expand_path('../../../config/environment', __dir__)

abort('The Rails environment is running in production mode!') if Rails.env.production?
require File.expand_path('./spec_helper', __dir__)
require 'selenium-webdriver'
require 'capybara/selenium/driver'
require 'capybara/selenium/driver_specializations/chrome_driver'

# Capybara 3.40.0 resets a session by clearing the storage of origin "*", which Chrome 158
# and later refuse: every example after the first browser one then fails. Same workaround as
# Redmine's test/application_system_test_case.rb; without effect once Capybara stops sending "*".
module ClearStorageWithoutWildcardOrigin
  private

  def execute_cdp(cmd, params = {})
    return super unless cmd == 'Storage.clearDataForOrigin' && params[:origin] == '*'

    types = params[:storageTypes].to_s.split(',')
    super('Network.clearBrowserCookies') if types.delete('cookies')
    origin = Capybara.current_session.server&.base_url
    super(cmd, params.merge(origin: origin, storageTypes: types.join(','))) if origin && types.any?
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ClearStorageWithoutWildcardOrigin)

ActiveRecord::Migration.maintain_test_schema!

RSpec.configure do |config|
  # TestFixtures#fixture_path was removed in Rails 7.2, use fixture_paths instead.
  if config.respond_to?(:fixture_paths)
    config.fixture_paths = ["#{::Rails.root}/test/fixtures"]
  else
    config.fixture_path = "#{::Rails.root}/test/fixtures"
  end

  config.include FactoryBot::Syntax::Methods

  config.before :suite do
    Capybara.register_driver :headless_chrome do |app|
      options = Selenium::WebDriver::Chrome::Options.new
      #
      # NOTE: When using Chrome headless, default window size is 800x600.
      # In case window size is not specified, Redmine renderes its contents with responsive mode.
      #
      options.add_argument('window-size=1280,800')
      # Chrome refuses to start as root without it (containers, CI).
      options.add_argument('no-sandbox') if Process.uid.zero?
      # Chrome asks Google whether the password of each login has leaked. "password" has: its
      # warning then blocks all mouse input, and a drag never reaches the page.
      options.add_preference('profile.password_manager_leak_detection', false)
      unless ENV['HEADLESS'] == '0'
        options.add_argument('headless')
        options.add_argument('disable-gpu')
      end
      Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
    end
  end

  config.before :each, type: :feature do
    Capybara.javascript_driver = :headless_chrome
    Capybara.current_driver = :headless_chrome
    Capybara.default_max_wait_time = 30
  end

  config.include Capybara::DSL
  config.use_transactional_fixtures = false
  config.infer_spec_type_from_file_location!

  config.filter_rails_from_backtrace!

  config.before(:suite) do
    DatabaseCleaner.strategy = :truncation
    DatabaseCleaner.clean_with(:truncation)
  end

  config.before(:each) do
    DatabaseCleaner.start
    # truncation also removes Redmine's built-in groups, which core expects (User#roles for
    # anonymous, used by other plugins' menu conditions on every page)
    GroupAnonymous.load_instance
    GroupNonMember.load_instance
  end

  config.after(:each) do
    DatabaseCleaner.clean
  end
end
