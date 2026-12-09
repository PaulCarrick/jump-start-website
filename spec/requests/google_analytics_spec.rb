require 'rails_helper'

# Settings > Advanced > Google Analytics ID: the Google tag on the live site's
# public pages, page views after Turbo visits and events (analytics_controller.ts).
RSpec.describe 'Google Analytics', type: :request do
  let!(:setup) { SiteSetup.find_by(configuration_name: 'default') || create(:site_setup) }
  let!(:page_record) { create(:page, name: 'garden', section: 'garden-content', title: 'Garden') }

  def set_live(identifier)
    SiteSetup.unscoped.where(id: setup.id).update_all(google_tag_id: identifier)
  end

  def document
    Nokogiri::HTML(response.body)
  end

  def tag_scripts
    document.css('head script[src^="https://www.googletagmanager.com/"]')
  end

  context 'in production' do
    before { allow(Rails.env).to receive(:production?).and_return(true) }

    it 'adds the gtag.js snippet first in <head> for a Measurement ID' do
      set_live('G-RKHVHP05CS')
      get page_path('garden')
      expect(tag_scripts.map { |script| script['src'] }).to eq([ 'https://www.googletagmanager.com/gtag/js?id=G-RKHVHP05CS' ])
      expect(document.at('head').element_children.first['src']).to include('gtag/js')
      expect(response.body).to include(%(gtag('config', "G-RKHVHP05CS");))
      expect(document.at('body')['data-controller']).to eq('analytics')
    end

    it 'loads the container for a Tag Manager ID' do
      set_live('GTM-KWCZZW6Z')
      get new_contact_path
      expect(tag_scripts.map { |script| script['src'] }).to eq([ 'https://www.googletagmanager.com/gtm.js?id=GTM-KWCZZW6Z' ])
      expect(response.body).not_to include("gtag('config'")
    end

    it 'adds nothing without an ID' do
      set_live(nil)
      get page_path('garden')
      expect(tag_scripts).to be_empty
      expect(document.at('body')['data-controller']).to be_nil
    end

    it 'leaves out the admin screens and signed-in editors' do
      set_live('G-RKHVHP05CS')
      sign_in create(:user, access: 'super')
      get admin_root_path
      expect(tag_scripts).to be_empty
      get page_path('garden')
      expect(tag_scripts).to be_empty
    end

    it 'counts visitors who are signed in without admin access' do
      set_live('G-RKHVHP05CS')
      sign_in create(:user, access: 'regular')
      get page_path('garden')
      expect(tag_scripts.size).to eq(1)
    end

    it 'ignores an ID that is not one Google issues' do
      SiteSetup.unscoped.where(id: setup.id).update_all(google_tag_id: %(G-1"></script><script>alert(1)</script>))
      get page_path('garden')
      expect(tag_scripts).to be_empty
      expect(response.body).not_to include('alert(1)')
    end

    it 'marks a sent contact message as a lead, without showing it as a message' do
      set_live('G-RKHVHP05CS')
      allow(Recaptcha.configuration).to receive_messages(site_key: 'test-site-key', secret_key: 'test-secret-key', skip_verify_env: [])
      allow_any_instance_of(ContactsController).to receive(:verify_recaptcha).and_return(true)
      allow(ContactMailer).to receive(:contact_email).and_return(double('delivery', deliver_now: true))
      post contacts_path, params: { contact: { name: 'Visitor', email: 'visitor@example.com', message: 'Hello' } }
      follow_redirect!
      expect(document.at('body')['data-analytics-event-value']).to eq('generate_lead')
      expect(document.at('#error-area').text).not_to include('generate_lead')
    end
  end

  it 'adds nothing outside production' do
    set_live('G-RKHVHP05CS')
    get page_path('garden')
    expect(tag_scripts).to be_empty
  end

  describe 'the setting' do
    it 'accepts Google tag IDs, tidied up, and refuses anything else' do
      expect(SiteSetup.new(google_tag_id: ' g-rkhvhp05cs ').google_tag_id).to eq('G-RKHVHP05CS')
      expect(SiteSetup.new(google_tag_id: '  ').google_tag_id).to be_nil
      %w[G-RKHVHP05CS GTM-KWCZZW6Z].each do |identifier|
        setup.google_tag_id = identifier
        setup.valid?
        expect(setup.errors[:google_tag_id]).to be_empty
      end
      [ 'UA-1234-1', 'G-ABC"><script>', 'hello' ].each do |identifier|
        setup.google_tag_id = identifier
        setup.valid?
        expect(setup.errors[:google_tag_id]).to be_present
      end
    end

    it 'is saved from Settings > Advanced' do
      sign_in create(:user, access: 'super')
      get edit_admin_site_setup_path(setup, tab: 'advanced')
      expect(document.at('input[name="site_setup[google_tag_id]"]')).to be_present
      patch admin_site_setup_path(setup), params: { site_setup: { google_tag_id: 'G-RKHVHP05CS' } }
      expect(SiteSetup.find(setup.id).google_tag_id).to eq('G-RKHVHP05CS')
    end
  end
end
