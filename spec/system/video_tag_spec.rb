require 'rails_helper'

# The rich-text editor saves quote marks in text as &quot;, so a column's
# VideoImage:"name" tag can reach the page as VideoImage:&quot;name&quot;.
RSpec.describe 'Video tags in a column', type: :system do
  let!(:site_setup) { SiteSetup.find_by(configuration_name: 'default') }
  let!(:page_record) { create(:page, name: 'wedding', section: 'wedding-content', title: 'Wedding') }
  let!(:section) { create(:section, page: page_record, content_type: 'wedding-content', section_name: 'wedding-text') }
  let!(:video) { create(:image_file, name: 'joy-ryan-wedding', caption: '<p>Joy and Ryan’s wedding</p>', mime_type: 'video/mp4') }

  before { driven_by(:selenium_chrome_headless) }

  [ '"', '&quot;' ].each do |quote|
    it "turns VideoImage:#{quote}name#{quote} into a link to the video" do
      create(:cell, section: section, section_name: 'wedding-text', image: nil, link: nil,
                    content: "<p>This is a video of their wedding: VideoImage:#{quote}joy-ryan-wedding#{quote}</p>")
      visit page_path('wedding')
      expect(page).to have_link('Joy and Ryan’s wedding')
      expect(page).to have_no_content('VideoImage')
    end
  end

  it 'opens the player over the page when the link is clicked, without leaving the page' do
    create(:cell, section: section, section_name: 'wedding-text', image: nil, link: nil,
                  content: '<p>Their song: <span class="ql-size-large">VideoImage:"joy-ryan-wedding"</span></p>')
    visit page_path('wedding')
    click_link 'Joy and Ryan’s wedding'

    expect(page).to have_css('#videoPlayer', visible: :visible)
    expect(page).to have_current_path(page_path('wedding'))
    expect(page.windows.size).to eq(1)
  end

  it 'links every tag in a column and uses the words after | as the link text' do
    create(:image_file, name: 'first-dance', caption: '', mime_type: 'video/mp4')
    create(:cell, section: section, section_name: 'wedding-text', image: nil, link: nil,
                  content: '<ol><li>VideoImage:"joy-ryan-wedding|The ceremony"</li>' \
                           '<li>VideoImage:&quot;first-dance&quot;</li>' \
                           '<li>VideoImage:"no-such-file|The toasts"</li></ol>')
    visit page_path('wedding')
    expect(page).to have_link('The ceremony')
    expect(page).to have_link('first-dance')
    expect(page).to have_content('The toasts')
    expect(page).to have_no_link('The toasts')
    expect(page).to have_no_content('VideoImage')
  end
end
