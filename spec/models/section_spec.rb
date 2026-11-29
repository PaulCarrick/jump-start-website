require 'rails_helper'

RSpec.describe Section, type: :model do
  include_context "debug setup"

  describe "validations" do
    it "requires a page" do
      section = build(:section, page: nil)
      expect(section).not_to be_valid
      expect(section.errors[:page]).to include("must exist")
    end

    it "requires a section name" do
      section = build(:section, section_name: nil)
      expect(section).not_to be_valid
      expect(section.errors[:section_name]).to include("can't be blank")
    end

    it "allows multiple sections to share a group" do
      first = create(:section, section_group: "Introduction")
      second = create(:section, section_group: "Introduction")
      expect(Section.where(section_group: "Introduction")).to contain_exactly(first, second)
    end

    it "allows ungrouped sections" do
      expect(build(:section, section_group: nil)).to be_valid
    end

    it "accepts an empty section before columns are added" do
      section = build(:section, image: nil, link: nil, description: nil)
      expect(section.valid?).to be true
    end

    it "rejects duplicate section names" do
      existing = create(:section)
      section = build(:section, section_name: existing.section_name)
      expect(section.valid?).to be false
      expect(section.errors[:section_name]).to include("has already been taken")
    end
  end

  describe "callbacks" do
    describe "#verify_checksum" do
      it "does not raise an error if checksum matches description" do
        section = create(:section, content_type: 'Test', section_name: "Test", description: "<html><body><p>Valid HTML</p></body></html>", formatting: '{"key":"value"}')
        checksum = section.send(:generate_checksum, section.description)
        section.update!(checksum: checksum)
        expect { section.reload }.not_to raise_error
      end
    end
  end

  describe "scopes" do
    let(:page_record) { create(:page) }
    let!(:section_2) { create(:section, page: page_record, section_name: "section2", description: "Section 2", section_order: 2) }
    let!(:section_1) { create(:section, page: page_record, section_name: "section1", description: "Section 1", section_order: 1) }
    let!(:section_3) { create(:section, section_name: "section3", description: "Section 3", section_order: 3) }

    describe ".for_page" do
      it "returns the page's sections by id, ordered by section_order" do
        result = Section.for_page(page_record.id)
        expect(result).to eq([ section_1, section_2 ])
        expect(result).not_to include(section_3)
      end
    end

    describe ".choices" do
      it "lists every section by name with its id" do
        expect(Section.choices).to include({ id: section_1.id, name: "section1" })
      end
    end
  end

  describe ".ransackable_attributes" do
    it "returns ransackable attributes" do
      expect(Section.ransackable_attributes).to eq([ "page_id", "section_name", "section_group", "image", "link", "description" ])
    end
  end

  describe ".ransackable_associations" do
    it "allows searching by page" do
      expect(Section.ransackable_associations).to eq([ "page" ])
    end
  end
end
