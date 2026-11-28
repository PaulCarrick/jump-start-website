require 'rails_helper'
RSpec.describe 'Temporal draft image uploads', type: :request do
  it 'saves an uploaded draft image' do
    create(:site_setup)
    sign_in create(:user, access: 'super')
    post admin_image_files_path, params: { image_file: {
      name: 'Draft upload', image: fixture_file_upload('sample.jpg', 'image/jpeg'), mime_type: 'image/jpeg'
    } }
    expect(ImageFile.count).to eq(1)
    image = ImageFile.first
    expect(image).to be_draft
    expect(image.image).to be_attached
    expect(ActiveStorage::Attachment.where(blob_id: image.attachment_blob_id)).to exist
    PublishingContext.live = true
    expect(ImageFile.find_by(id: image.id)).to be_nil
  end

  it 'takes the type from the uploaded file, as the form no longer asks for it' do
    create(:site_setup)
    sign_in create(:user, access: 'super')
    get new_admin_image_file_path
    expect(response.body).not_to include('image_file[mime_type]')

    post admin_image_files_path, params: { image_file: {
      name: 'Draft tune', image: fixture_file_upload('short-tune.mp3', 'audio/mpeg')
    } }
    expect(ImageFile.find_by!(name: 'Draft tune').mime_type).to eq('audio/mpeg')

    post admin_image_files_path, params: { image_file: {
      name: 'Draft notes', image: fixture_file_upload('short-notes.pdf', 'application/pdf')
    } }
    expect(ImageFile.find_by!(name: 'Draft notes').mime_type).to eq('application/pdf')
  end
end
