require 'rails_helper'

RSpec.describe Cell, type: :model do
  include_context "debug setup"

  describe "validations" do
    it "adds an error for invalid HTML in content" do
      cell = build(:cell, content: "<html><body><p>Invalid HTML")
      cell.valid?
      expect(cell.errors[:content]).to include("Invalid HTML in Content.")
      expect(cell.errors[:content]).to include("Invalid HTML in Content.")
    end

    it "does not add an error for valid HTML in content" do
      cell = build(:cell, cell_name: "Test", section_name: "Test", content: "<html><body><p>Valid HTML</p></body></html>")
      expect(cell.valid?).to be true
    end

    it "skips HTML validation if content starts with <title>" do
      cell = build(:cell, cell_name: "Test", section_name: "Test", content: "<title>Valid Title</title>")
      expect(cell.valid?).to be true
    end
  end

  describe "callbacks" do
    describe "#verify_checksum" do
      it "does not raise an error if checksum matches content" do
        cell = Cell.create!(section: create(:section), cell_name: 'Test', section_name: 'Test',
                                content:      "<html><body><p>Valid HTML</p></body></html>",
                                formatting:   '{"key":"value"}')
        checksum = cell.send(:generate_checksum, cell.content)
        cell.update!(checksum: checksum)
        expect { cell.reload }.not_to raise_error
        expect { cell.reload }.not_to raise_error
      end
    end
  end

  describe "scopes" do
    let(:section) { create(:section, section_name: "type1") }
    let!(:cell_1) { create(:cell, section: section, cell_name: "Test 1", section_name: "type1", content: "Cell 1", cell_order: 1) }
    let!(:cell_2) { create(:cell, section: section, cell_name: "Test 2", section_name: "type1", content: "Cell 2", cell_order: 2) }
    let!(:cell_3) { create(:cell, cell_name: "Test 3", content: "Cell 3", cell_order: 3) }

    describe ".for_section" do
      it "returns the section's columns by id, ordered by cell_order" do
        result = Cell.for_section(section.id)
        expect(result).to eq([ cell_1, cell_2 ])
        expect(result).not_to include(cell_3)
      end
    end

    describe "#section_name" do
      it "is the section's current name, also after the section is renamed" do
        section.update!(section_name: "renamed")
        cell = Cell.find(cell_1.id)
        expect(cell.section_name).to eq("renamed")
        expect(cell.as_json["section_name"]).to eq("renamed")
      end

      it "finds the section by name when no section is given" do
        cell = Cell.create!(section_name: "type1", cell_name: "by-name", content: "By name", cell_order: 4)
        expect(cell.section_id).to eq(section.id)
      end
    end
  end

  describe ".ransackable_attributes" do
    it "returns ransackable attributes" do
      expect(Cell.ransackable_attributes).to eq([ "cell_name", "section_name", "image", "link", "content" ])
    end
  end

  describe ".ransackable_associations" do
    it "allows searching by section" do
      expect(Cell.ransackable_associations).to eq([ "section" ])
    end
  end
end
