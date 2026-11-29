require 'rails_helper'

RSpec.describe Admin::PagesController, type: :controller do
  include_context "debug setup"


  let!(:admin_user) { create_admin_user }
  let(:valid_attributes) { { name: "Test Page", title: "Test Page", section: "test" } }
  let(:invalid_attributes) { { name: nil, title: nil, section: nil } }
  let!(:page) { create(:page, valid_attributes) }
  let!(:section) {
    create(:section,
           page:          page,
           content_type:  "test",
           section_order: 1,
           description:   "<b>Test Description</b>",
           section_name:  "section")
  }

  before do
    allow(controller).to receive(:controller_name).and_return("pages")
  end

  describe "Initialization" do
    it "inherits from Admin::AbstractAdminController" do
      expect(controller).to be_a_kind_of(Admin::AbstractAdminController)
    end

    it "sets the correct default attributes" do
      get :index
      expect(controller.instance_variable_get(:@page_limit)).to eq(20)
      expect(controller.instance_variable_get(:@default_column)).to eq('name')
      expect(controller.instance_variable_get(:@has_query)).to be(true)
      expect(controller.instance_variable_get(:@has_sort)).to be(true)
      expect(controller.instance_variable_get(:@model_class)).to eq(Page)
    end
  end

  describe "GET #index" do
    it "assigns @results and paginates records" do
      get :index
      expect(assigns(:results)).to include(page)
      expect(assigns(:pagy)).to be_present
    end

    it "sorts records by the default cell" do
      get :index, params: { sort: 'name asc' }
      expect(assigns(:results).first).to eq(page)
    end
  end

  describe "GET #new" do
    it "assigns a new instance of the model" do
      get :new
      expect(assigns(:_page)).to be_a_new(Page)
    end
  end

  describe "POST #create" do
    context "with valid attributes" do
      it "creates a new record and redirects to index" do
        expect {
          post :create, params: { page: valid_attributes.merge(name: "New Page", section: "new-page") }
        }.to change(Page, :count).by(1)
        expect(response).to redirect_to(action: :index)
        expect(flash[:notice]).to eq("Page created successfully.")
      end
    end

    context "with invalid attributes" do
      it "does not create a new record and redirects to new" do
        expect {
          post :create, params: { page: invalid_attributes }
        }.not_to change(Page, :count)

        expect(flash[:error]).to be_present
        expect(response).to redirect_to(action: :new)
      end
    end
  end

  describe "GET #add_section_to_page" do
    it "creates a named section belonging to the page and opens its editor" do
      expect {
        get :add_section_to_page, params: { id: page.id }
      }.to change { page.sections.count }.by(1)

      added_section = page.sections.order(:id).last
      expect(added_section.section_name).to be_present
      expect(added_section.page_id).to eq(page.id)
      expect(added_section.section_order).to eq(section.section_order + 1)
      expect(response).to redirect_to(edit_admin_section_path(added_section,
        read_only_content_type: true, new_section: true,
        return_url: admin_page_editor_done_path(page),
        cancel_url: admin_page_editor_done_path(page), turbo: false))
    end

    it "uses distinct names for repeated additions" do
      2.times { get :add_section_to_page, params: { id: page.id } }

      names = page.sections.pluck(:section_name)
      expect(names.uniq).to eq(names)
      expect(page.sections.order(:section_order).pluck(:section_order)).to eq([ 1, 2, 3 ])
    end

    it "removes the newly added section when editing is canceled" do
      get :add_section_to_page, params: { id: page.id }
      added_section = page.sections.order(:id).last

      expect {
        get :editor_done, params: { id: page.id, canceled: "true",
                                   new_section: "true", section_id: added_section.id }
      }.to change { page.sections.count }.by(-1)
      expect(Section.exists?(section.id)).to be(true)
    end
  end

  describe "GET #edit" do
    it "opens the page itself in editing mode" do
      get :edit, params: { id: page.id }
      expect(assigns(:_page)).to eq(page)
      expect(response).to redirect_to(page_path(page.name, preview: "draft", editing: 1))
      expect(session[:page_editing]["page_id"]).to eq(page.id)
    end
  end

  describe "PATCH #update" do
    context "with valid attributes" do
      it "updates the record and redirects to index" do
        patch :update, params: { id: page.id, page: { name: "Updated Page" } }
        expect(Page.find(page.id).name).to eq("Updated Page")
        expect(response).to redirect_to(action: :index)
        expect(flash[:notice]).to eq("Page updated successfully.")
      end
    end

    context "with invalid attributes" do
      it "does not update the record and returns to the page editor" do
        patch :update, params: { id: page.id, page: invalid_attributes }
        expect(page.name).to eq("Test Page")
        expect(flash[:error]).to be_present
        expect(response).to redirect_to(admin_page_editor_path(page.id))
      end
    end
  end

  describe "GET #show" do
    it "assigns the requested record" do
      get :show, params: { id: page.id }
      expect(assigns(:_page)).to eq(page)
    end
  end

  describe "DELETE #destroy" do
    it "destroys the record and redirects to index" do
      expect {
        delete :destroy, params: { id: page.id }
      }.to change(Page, :count).by(-1)

      expect(response).to redirect_to(action: :index)
      expect(flash[:notice]).to eq("Page deleted successfully.")
    end
  end
end
