require 'rails_helper'

# Two live media items may not share a name. A clash is caught when the draft
# is saved, and a publish the database refuses says what to rename.
RSpec.describe 'Media items with the same name', type: :request do
  let!(:setup) { create(:site_setup) }

  before { sign_in create(:user, access: 'super') }

  def upload_draft(name, file = 'sample.jpg', type = 'image/jpeg')
    post admin_image_files_path, params: { image_file: { name: name, image: fixture_file_upload(file, type) } }
  end

  def publish_everything
    post admin_deploy_publishing_path
    follow_redirect!
  end

  it 'refuses a draft named like a published file' do
    upload_draft('Do You Know Him')
    publish_everything

    upload_draft('Do You Know Him', 'short-tune.mp3', 'audio/mpeg')
    follow_redirect!
    expect(response.body).to include('Name is already used by another file in the media library')
    expect(ImageFile.pending_versions.count).to eq(0)
  end

  it 'refuses a draft named like another draft' do
    upload_draft('Rescue Me')
    upload_draft('Rescue Me', 'short-tune.mp3', 'audio/mpeg')
    follow_redirect!
    expect(response.body).to include('Name is already used by another file in the media library')
    expect(ImageFile.pending_versions.count).to eq(1)
  end

  it 'explains a refused publish in an error box that names the file' do
    upload_draft('Do You Know Him')
    publish_everything
    upload_draft('Do You Know Him - Audio', 'short-tune.mp3', 'audio/mpeg')
    # A clash made before names were checked, like the one on the live site.
    ImageFile.pending_versions.update_all(name: 'Do You Know Him')

    publish_everything
    error = Nokogiri::HTML(response.body).at_css('#error-area .alert-danger')
    expect(error.text.squish).to eq(
      'Nothing was deployed: Image file "Do You Know Him": Name is already used by another file in the media library'
    )
    expect(ImageFile.pending_versions.count).to eq(1)
  end

  it 'explains the database refusing a clash' do
    error = ActiveRecord::ExclusionViolation.new('conflicting key value violates exclusion constraint')
    result = instance_double(PG::Result)
    allow(result).to receive(:error_field).with(PG::Result::PG_DIAG_CONSTRAINT_NAME).and_return('index_image_files_on_name_period')
    allow(error).to receive(:cause).and_return(instance_double(PG::ExclusionViolation, result: result))
    allow(Publishing).to receive(:deploy!).and_raise(error)

    publish_everything
    expect(response.body).to include('Two files in the media library would have the same name. Rename one of them, then publish again.')
  end
end

RSpec.describe 'Renaming a media file', type: :request do
  let!(:setup) { create(:site_setup) }

  before { sign_in create(:user, access: 'super') }

  def name_field
    Nokogiri::HTML(response.body).at_css('input[name="image_file[name]"]')
  end

  it 'allows a new name after publishing and rewrites the pages that use it, as drafts published together' do
    post admin_image_files_path, params: { image_file: { name: 'Do You Know Him', image: fixture_file_upload('short-tune.mp3', 'audio/mpeg') } }
    image = ImageFile.pending_versions.last
    page_record = create(:page)
    section = create(:section, page: page_record, image: 'ImageSection:Do You Know Him', description: nil)
    picture = create(:cell, section: section, image: 'ImageFile:Do You Know Him', content: nil)
    listen = create(:cell, section: section, image: nil, content: '<p>VideoImage:&quot;Do You Know Him|Listen&quot; and VideoImage:"Do You Know Him"</p>')
    list = create(:cell, section: section, image: '[Do You Know Him, Other]', content: nil)
    untouched = create(:cell, section: section, image: 'ImageFile:Do You Know Him Too', content: nil)
    post admin_deploy_publishing_path

    get edit_admin_image_file_path(image)
    expect(name_field['readonly']).to be_nil
    patch admin_image_file_path(image), params: { image_file: { name: 'Do You Know Her' } }

    expect(Cell.pending_versions.find_by(id: picture.id).image).to eq('ImageFile:Do You Know Her')
    expect(Cell.live_versions.find_by(id: picture.id).image).to eq('ImageFile:Do You Know Him')

    post admin_deploy_publishing_path
    expect(ImageFile.live_versions.find_by(id: image.id).name).to eq('Do You Know Her')
    expect(Section.live_versions.find_by(id: section.id).image).to eq('ImageSection:Do You Know Her')
    expect(Cell.live_versions.find_by(id: picture.id).image).to eq('ImageFile:Do You Know Her')
    expect(Cell.live_versions.find_by(id: listen.id).content).to eq('<p>VideoImage:&quot;Do You Know Her|Listen&quot; and VideoImage:"Do You Know Her"</p>')
    expect(Cell.live_versions.find_by(id: list.id).image).to eq('[Do You Know Her, Other]')
    expect(Cell.live_versions.find_by(id: untouched.id).image).to eq('ImageFile:Do You Know Him Too')
  end
end
