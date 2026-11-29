require 'rails_helper'

# A link written in a column is followed by Turbo, which swaps in the new
# page's body without a page load. The new page's React parts must still be
# drawn, not left empty.
RSpec.describe 'A link in a column to another page', type: :system do
  let!(:site_setup) { SiteSetup.find_by(configuration_name: 'default') }
  let!(:first_page) { create(:page, name: 'hobby', section: 'hobby-content', title: 'Hobbies') }
  let!(:second_page) { create(:page, name: 'album', section: 'album-content', title: 'The Album') }
  let!(:first_section) { create(:section, page: first_page, content_type: 'hobby-content', section_name: 'hobby-text') }
  let!(:second_section) { create(:section, page: second_page, content_type: 'album-content', section_name: 'album-text') }

  before do
    driven_by(:selenium_chrome_headless)
    create(:cell, section: first_section, section_name: 'hobby-text', image: nil, link: nil,
                  content: '<p>You can hear them at <a href="/album">the album page</a>.</p>')
    create(:cell, section: second_section, section_name: 'album-text', image: nil, link: nil,
                  content: '<p>Track one of the album</p>')
  end

  it 'draws the linked page' do
    visit page_path('hobby')
    click_link 'the album page'
    expect(page).to have_current_path('/album')
    expect(page).to have_content('Track one of the album')
  end

  it 'draws the first page again after going back' do
    visit page_path('hobby')
    click_link 'the album page'
    expect(page).to have_content('Track one of the album')
    page.go_back
    expect(page).to have_content('You can hear them at')
  end
end
