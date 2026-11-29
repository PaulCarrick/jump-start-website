require 'rails_helper'

# Editing a page in the overlay that opens over the page itself.
RSpec.describe 'The page editor overlay', type: :system do
  let(:admin_user) { create(:user, access: 'super') }
  let!(:site_setup) { SiteSetup.find_by(configuration_name: 'default') }
  let!(:page_record) { create(:page, name: 'garden', section: 'garden-content', title: 'Our Garden') }
  let!(:first_section) do
    create(:section, page: page_record, content_type: 'garden-content', section_name: 'garden-intro',
                     section_order: 10, image: nil, description: nil)
  end
  let!(:second_section) do
    create(:section, page: page_record, content_type: 'garden-content', section_name: 'garden-roses',
                     section_order: 20, image: nil, description: nil)
  end
  let!(:intro_cell) do
    create(:cell, section: first_section, section_name: 'garden-intro', cell_name: 'intro-text',
                  cell_order: 1, image: nil, link: nil, content: '<p>Welcome to the garden</p>')
  end
  let!(:roses_cell) do
    create(:cell, section: second_section, section_name: 'garden-roses', cell_name: 'roses-text',
                  cell_order: 1, image: nil, link: nil, content: '<p>Roses in bloom</p>')
  end

  before do
    driven_by(:selenium_chrome_headless)
    login_as(admin_user)
  end

  def start_editing
    visit page_path('garden')
    click_button 'Edit Page'
    expect(page).to have_button(text: /Editing…\s+Save Changes/)
  end

  it 'opens from the Pages list on the page itself, in editing mode' do
    visit admin_pages_path
    click_link 'Our Garden'
    expect(page).to have_current_path(page_path('garden', preview: 'draft', editing: 1))
    expect(page).to have_button(text: /Editing…\s+Save Changes/)
    expect(page).to have_no_link('Classic editor')
  end

  it 'covers most of the window, and closes on Cancel without reloading' do
    start_editing
    right_click_and_choose(find('p', text: 'Welcome to the garden'), 'Edit column')
    overlay = find('dialog.page-editor-overlay[open]')
    size = page.evaluate_script('[window.innerWidth, window.innerHeight]')
    box = overlay.evaluate_script('this.getBoundingClientRect().toJSON()')
    expect(box['width'] * box['height']).to be >= 0.8 * size[0] * size[1]
    page.execute_script("document.documentElement.dataset.oldPage = 'true'")
    within_page_editor do
      expect(page).to have_button('Content')
      expect(page).to have_unchecked_field('Publish')
      click_button 'Cancel'
    end
    expect_page_editor_closed
    expect(page).to have_css('html[data-old-page]')
  end

  it 'saves a column as a draft, closes, and shows the change on the page' do
    start_editing
    right_click_and_choose(find('p', text: 'Welcome to the garden'), 'Edit column')
    within_page_editor do
      enter_column_text 'A new welcome'
      click_button 'Save Column'
    end
    expect_page_editor_closed
    expect(page).to have_content('A new welcome')
    expect(page).to have_button(text: /Save Changes \(1\)/)
    expect(Cell.live_versions.find_by(id: intro_cell.id).content).not_to include('A new welcome')
  end

  it 'saves and publishes at once when Publish is ticked' do
    start_editing
    right_click_and_choose(find('p', text: 'Roses in bloom'), 'Edit column')
    within_page_editor do
      enter_column_text 'Roses all summer'
      check 'Publish'
      click_button 'Save Column'
    end
    expect_page_editor_closed
    expect(page).to have_css('.page-edit-moving', text: 'Published')
    expect(Cell.live_versions.find_by(id: roses_cell.id).content).to include('Roses all summer')
    expect(Publishing.pending).to be_empty
  end

  it "saves a section's group from its ✎ Edit button" do
    start_editing
    find("[data-section-id='#{second_section.id}']", match: :first).hover
    within("[data-section-id='#{second_section.id}'] .page-edit-section-handle") { click_button 'Edit this section' }
    within_page_editor do
      expect(page).to have_content('Section: garden-roses')
      fill_in 'Section group', with: 'flowers'
      click_button 'Save section'
    end
    expect_page_editor_closed
    expect(page).to have_css('.page-edit-moving', text: 'Section updated successfully.')
    expect(Section.find(second_section.id).section_group).to eq('flowers')
  end

  it "changes the page's title, and reorders sections in its outline" do
    start_editing
    click_button 'Page and sections'
    within_page_editor do
      expect(all('.outline-section > .outline-row .outline-label').map(&:text)).to eq(%w[garden-intro garden-roses])
      click_button 'Move section garden-roses up'
      expect(page).to have_css('.outline-section:first-child', text: 'garden-roses')
    end
    within_page_editor do
      fill_in 'Title', with: 'The Garden'
      click_button 'Save Page'
    end
    expect_page_editor_closed
    expect(page).to have_text(/Roses in bloom.*Welcome to the garden/m)
    expect(Page.find(page_record.id).title).to eq('The Garden')
  end

  it 'adds a column to a section and opens it in the overlay' do
    start_editing
    find("[data-section-id='#{first_section.id}']", match: :first).hover
    within("[data-section-id='#{first_section.id}'] .page-edit-section-handle") { click_button 'Edit this section' }
    within_page_editor do
      click_button '+ Add column'
      expect(page).to have_content('Column added.')
      expect(page).to have_button('Save Column')
    end
    expect(Cell.where(section_id: first_section.id).count).to eq(2)
  end

  it 'deletes a column and closes' do
    start_editing
    right_click_and_choose(find('p', text: 'Roses in bloom'), 'Edit column')
    within_page_editor { accept_confirm { click_button 'Delete this column' } }
    expect_page_editor_closed
    expect(page).to have_no_content('Roses in bloom')
    expect(Cell.where(id: roses_cell.id)).not_to exist
  end

  it 'adds a section through the layout chooser, and removes it again on Cancel' do
    start_editing
    click_button 'Page and sections'
    within_page_editor do
      click_link '+ Add section'
      expect(page).to have_content('Templates')
      click_button 'Cancel'
    end
    expect_page_editor_closed
    expect(Section.where(page_id: page_record.id).count).to eq(2)
  end

  it 'closes with ✕' do
    start_editing
    click_button 'Page and sections'
    within_page_editor { expect(page).to have_button('Save Page') }
    find('.page-editor-overlay-close').click
    expect_page_editor_closed
  end

  it 'opens a section or column straight away from Review and publish' do
    visit edit_admin_page_path(page_record, cell: roses_cell.id)
    within_page_editor { expect(page).to have_content('Column 1: roses-text') }
  end
end
