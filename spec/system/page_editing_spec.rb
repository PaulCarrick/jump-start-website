require 'rails_helper'

RSpec.describe 'Editing a page from the public site', type: :system do
  let(:admin_user) { create(:user, access: 'super') }
  let!(:page_record) { create(:page, name: 'garden', section: 'garden-content', title: 'Garden') }
  let!(:section) { create(:section, page: page_record, content_type: 'garden-content', section_name: 'garden-intro') }
  let!(:image) { create(:image_file, name: 'rose-picture') }
  let!(:picture_column) do
    create(:cell, section: section, section_name: 'garden-intro', cell_type: 'image', cell_order: 1, width: '50%',
                  image: 'ImageFile:rose-picture', link: nil, content: nil)
  end
  let!(:text_column) do
    create(:cell, section: section, section_name: 'garden-intro', cell_type: 'text', cell_order: 2, width: '50%',
                  image: nil, link: nil, content: '<p>Roses in bloom</p>')
  end

  before do
    driven_by(:selenium_chrome_headless)
    login_as(admin_user)
  end

  # The editor opens in an overlay over the page; answer where its frame goes.
  def right_click_and_edit(element, label)
    right_click_and_choose(element, label)
    expect(page).to have_css('dialog.page-editor-overlay[open] iframe')
    source = find('dialog.page-editor-overlay iframe')[:src]
    find('.page-editor-overlay-close').click
    expect(page).to have_no_css('dialog.page-editor-overlay')
    URI.parse(source).request_uri
  end

  it 'turns Edit Page into Save Changes and Cancel, and opens the editors over the page on right-click' do
    visit page_path('garden')
    click_button 'Edit Page'
    expect(page).to have_button(text: /Editing…\s+Save Changes/)
    expect(page).to have_button('Cancel')
    expect(page).to have_content('Roses in bloom')

    expect(right_click_and_edit(find('#contents img', match: :first), 'Edit image')).to include('/admin/image_files/locate?src=')
    expect(right_click_and_edit(find('p', text: 'Roses in bloom'), 'Edit column'))
      .to eq(admin_page_editor_path(page_record, cell: text_column.id))
    expect(right_click_and_edit(find('.page-edit-hint', match: :first), 'Edit page')).to eq(admin_page_editor_path(page_record))
  end

  it 'moves a section down with its handle and back up on Cancel' do
    other = create(:section, page: page_record, content_type: 'garden-content', section_name: 'garden-later', section_order: section.section_order.to_i + 1)
    create(:cell, section: other, section_name: 'garden-later', image: nil, link: nil, content: '<p>Later section</p>')
    visit page_path('garden')
    click_button 'Edit Page'
    expect(page).to have_css('.page-edit-section-handle', count: 2, visible: :all)
    find("[data-section-id='#{section.id}']").hover
    within("[data-section-id='#{section.id}'] .page-edit-section-handle") { click_button 'Move this section down' }
    expect(page).to have_button(text: /Save Changes \(\d\)/)
    expect(page).to have_text(/Later section.*Roses in bloom/m)

    accept_confirm { click_button 'Cancel' }
    expect(page).to have_button('Edit Page')
    expect(page).to have_text(/Roses in bloom.*Later section/m)
  end

  it 'leaves the page as it was on Cancel' do
    visit page_path('garden')
    click_button 'Edit Page'
    expect(page).to have_button('Cancel')
    click_button 'Cancel'
    expect(page).to have_button('Edit Page')
    expect(page).to have_content('Nothing to discard.')
  end
end
