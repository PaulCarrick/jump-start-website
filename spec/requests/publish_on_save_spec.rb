require 'rails_helper'

# "Publish" beside an editor's Save (PublishingRequests#publish_saved_changes).
RSpec.describe 'Publishing a change as it is saved', type: :request do
  let!(:setup) { create(:site_setup) }
  let!(:garden) { create(:page, name: 'garden', title: 'Garden') }
  let!(:kitchen) { create(:page, name: 'kitchen', title: 'Kitchen') }
  let!(:section) { create(:section, page: garden, section_name: 'intro', section_order: 10) }
  let!(:column) { create(:cell, section: section, cell_name: 'words', cell_order: 1, content: '<p>Old words</p>') }

  before { sign_in create(:user, access: 'super') }

  def live_title(page)
    Page.live_versions.find_by(id: page.id).title
  end

  it 'keeps a save as a draft when Publish is not ticked' do
    patch admin_page_path(garden), params: { page: { title: 'Our Garden' } }
    expect(live_title(garden)).to eq('Garden')
    expect(Publishing.pending.map { |draft| [ draft.class.name, draft.id ] }).to include([ 'Page', garden.id ])
  end

  it 'publishes just that save when Publish is ticked, leaving other drafts waiting' do
    patch admin_page_path(kitchen), params: { page: { title: 'Our Kitchen' } }
    patch admin_page_path(garden), params: { page: { title: 'Our Garden' }, publish: '1' }

    expect(response).to have_http_status(:see_other)
    expect(flash[:notice]).to include('Published:')
    expect(live_title(garden)).to eq('Our Garden')
    expect(live_title(kitchen)).to eq('Kitchen')
    expect(Publishing.pending.map { |draft| [ draft.class.name, draft.id ] }).to eq([ [ 'Page', kitchen.id ] ])
    expect(Deployment.last.summary).to eq('Saved and published from the editor')
  end

  it 'publishes a column saved through the editors (JSON) when asked' do
    patch "/api/v1/cells/#{column.id}", params: { cell: { content: '<p>New words</p>' }, publish: true }, as: :json
    expect(response).to have_http_status(:ok)
    expect(Cell.live_versions.find_by(id: column.id).content).to include('New words')
    expect(Publishing.pending).to be_empty
  end

  it 'publishes a new section together with its columns' do
    post '/api/v1/sections/', params: { section: { page_id: garden.id, section_name: 'more', section_order: 20,
                                                   cells_attributes: [ { cell_name: 'more-words', cell_type: 'text', cell_order: 1, content: '<p>More</p>' } ] },
                                        publish: true }, as: :json
    expect(response).to have_http_status(:success)
    added = Section.live_versions.find_by(section_name: 'more')
    expect(added).to be_present
    expect(Cell.live_versions.where(section_id: added.id).count).to eq(1)
    expect(Publishing.pending).to be_empty
  end

  it 'keeps the draft and says so when the change cannot be published' do
    allow(Publishing).to receive(:deploy!).and_raise(Publishing::Conflict, 'Page 1 changed since this draft began.')
    patch admin_page_path(garden), params: { page: { title: 'Our Garden' }, publish: '1' }
    expect(flash[:alert]).to include('Saved as a draft, but not published')
    expect(Page.find(garden.id).title).to eq('Our Garden')
    expect(live_title(garden)).to eq('Garden')
  end

  it 'never publishes for a user who may not publish' do
    sign_in create(:user, access: 'read_only')
    patch admin_page_path(garden), params: { page: { title: 'Our Garden' }, publish: '1' }
    expect(live_title(garden)).to eq('Garden')
  end
end
