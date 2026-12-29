require "selenium-webdriver"

Selenium::WebDriver.logger.level = :warn

# While a full-page navigation commits (for example a `data-turbo="false"` form), Chrome can
# report a node from the outgoing document as "unknown error: unhandled inspector error ...
# Node with given id does not belong to the document" instead of a stale element reference.
# Capybara only re-runs a waiting query for the errors listed here, so that variant failed the
# example outright about once per hundred navigations. Retrying it lets the query find the new
# document; any other unknown error still surfaces unchanged once the wait time runs out.
class NavigationTolerantChromeDriver < Capybara::Selenium::Driver
  def invalid_element_errors
    @navigation_tolerant_element_errors ||= super + [ Selenium::WebDriver::Error::UnknownError ]
  end
end

Capybara.register_driver :managed_headless_chrome do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument("--headless=new")
  options.add_argument("--window-size=1400,1400")
  options.add_argument("--disable-gpu")
  options.add_argument("--no-sandbox")

  chrome_binary = ENV["CHROME_BIN"]
  driver_binary = ENV["CHROMEDRIVER_PATH"]

  options.binary = chrome_binary if chrome_binary.present?
  service = Selenium::WebDriver::Service.chrome(path: driver_binary) if driver_binary.present?

  NavigationTolerantChromeDriver.new(app, browser: :chrome, options: options, service: service)
end

# Chrome 158 and later reject the "*" origin that Capybara 3.40.0, still its newest release,
# passes to `Storage.clearDataForOrigin` when it resets the browser, so every system spec that
# runs in Chrome failed with "invalid argument: * is not a valid URL". Until Capybara releases
# its own fix (teamcapybara/capybara#2865), fall back the way that fix does: clear all cookies,
# then local storage for the app server's origin, the only one these specs keep data on.
# Delete this module once the bundle has a Capybara newer than 3.40.0.
module ChromeResetWithoutWildcardOrigin
  private

  def execute_cdp(cmd, params = {})
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    raise unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")
    return unless clear_all_storage?

    super(cmd, params.merge(origin: session.server.base_url, storageTypes: "local_storage"))
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)

RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :rack_test
  end

  config.before(:each, type: :system, js: true) do
    driven_by :managed_headless_chrome
  end
end
