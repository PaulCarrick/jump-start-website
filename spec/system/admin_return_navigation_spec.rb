require "rails_helper"

RSpec.describe "Returning from admin editors", type: :system do
  let!(:record) { create(:page) }
  let!(:section) { create(:section, page: record, content_type: record.section) }
  let!(:column) { create(:cell, section: section, content: '<p>Original column</p>', image: nil, link: nil) }

  before do
    driven_by(:selenium_chrome_headless)
    login_as(create(:user, access: 'super'))
    visit admin_pages_path
  end

  it "uses the sidebar index when opening an editor there" do
    within('#admin-sidebar') { click_link 'Sections', exact: false }
    expect(page).to have_current_path(admin_sections_path)
    click_link 'Edit', href: edit_admin_section_path(section)
    click_button 'Cancel'
    expect(page).to have_current_path(admin_sections_path)
    click_link 'Edit', href: edit_admin_section_path(section)
    click_button 'Save Section'
    expect(page).to have_current_path(admin_sections_path)
  end
end
