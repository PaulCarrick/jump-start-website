require "selenium-webdriver"
require "capybara/selenium/driver"

# Bootstrap enables smooth scrolling when reduced motion is not requested.
# Chrome can then click/type while WebDriver's automatic scroll is still moving.
# Request reduced motion so native form interactions target settled coordinates.
{ selenium_chrome: false, selenium_chrome_headless: true }.each do |name, headless|
  Capybara.register_driver name do |app|
    options = Selenium::WebDriver::Chrome::Options.new
    options.add_argument("--headless=new") if headless
    options.add_argument("--disable-site-isolation-trials")
    options.add_argument("--force-prefers-reduced-motion")
    Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
  end
end

# Capybara 3.40 clears cookies and local storage after each test with
# Storage.clearDataForOrigin and the origin "*". Chrome 158 rejects "*"
# ("* is not a valid URL"), so every browser test ended in an error.
# Clear the cookies of every site, and the storage of the site the test
# was on, instead.
module ChromeStorageResetForAnyOrigin
  def reset!
    @origin_to_clear = (current_origin if @browser)
    super
  end

  private

  def current_origin
    uri = URI.parse(current_url.to_s)
    "#{uri.scheme}://#{uri.host}:#{uri.port}" if %w[http https].include?(uri.scheme)
  rescue StandardError
    nil
  end

  def execute_cdp(command, parameters = {})
    return super unless command == "Storage.clearDataForOrigin" && parameters[:origin] == "*"

    super("Network.clearBrowserCookies")
    super(command, parameters.merge(origin: @origin_to_clear)) if @origin_to_clear
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeStorageResetForAnyOrigin)
