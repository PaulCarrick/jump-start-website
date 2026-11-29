// app/javascript/types/dataTypes.ts

// Types for pages and other data

export type ActionType = "edit" | "delete";
export type CellType = "text" | "image" | "blank" | null;
export type ImageType = "Images" | "Section" | "Groups" | "Videos" | "Upload" | null;
export type SectionTypes = "text-single" | "image-single" | "text-top" | "text-bottom" |
                           "text-right" | "text-left" | "header-section" | "three-column" |
                           "four-column" | "five-column" | null;
export type CellTypes = "text-single" | "image-single" | "text-right" | "text-left" | "three-column" |
                        "four-column" | "five-column" | null;

export type PageOptions = {
  availableImages?: any[];
  availableImageGroups?: any[];
  availableVideos?: any[];
  defaultPageName?: string | null;
  defaultSectionName?: string | null;
  defaultCellName?: string | null;
  returnUrl?: string | null;
  cancelUrl?: string | null;
  // Offer "Publish" beside Save (administrators who may publish).
  canPublish?: boolean;
  [key: string]: any;
}

export type CellFormatting = {
  margin_top?: string;
  margin_left?: string;
  margin_bottom?: string;
  margin_right?: string;
  background_color?: string;
  styles?: string;
  classes?: string;
}

export type Cell = {
  enabled?: boolean;
  cell_name: string;
  index?: number | null;
  id?: number | null;
  section_id?: number | null;
  section_name?: string | null;
  cell_type?: CellType;
  cell_order?: number | null;
  content?: string | null;
  options?: Record<string, any> | null;
  image?: string | null;
  link?: string | null;
  formatting?: Record<string, any>;
  width?: string | null;
};

// A section a column can be put in: saved as its id, shown by its name.
export type SectionChoice = {
  id: number;
  name: string;
};

export type Section = {
  enabled?: boolean;
  index?: number | null;
  id?: number | null;
  section_name: string;
  section_group?: string | null;
  section_order?: number | null;
  content_type?: string | null;
  image?: string | null;
  link?: string | null;
  description?: string | null;
  row_style?: string | null;
  div_ratio?: string | null;
  formatting?: object | null;
  text_attributes?: object | null;
  image_attributes?: object | null;
  cells: Cell[];
};

export type Page = {
  enabled?: boolean;
  id?: number | null;
  name?: string | null;
  title?: string | null;
  access?: string | null;
  menu_item: MenuItem | null;
  footer_item: FooterItem | null;
  sections?: Section[];
};

export type ImageFile = {
  enabled?: boolean;
  index?: number | null;
  id?: number | null;
  name: string;
  caption?: string | null;
  description?: string | null;
  mime_type?: string | null;
  group?: string | null;
  slide_order?: number | null;
  image_url?: string | null;
}

export type MenuItem = {
  enabled?: boolean;
  id?: number | null;
  label?: string | null;
  menu_type?: string | null;
  icon?: string | null;
  options?: string | null;
  link?: string | null;
  access?: string | null;
  menu_order?: number | null;
  parent_id?: number | null;
  page_id?: number | null;
  sub_items?: MenuItem[] | null;
}

export type FooterItem = {
  enabled?: boolean;
  id?: number | null;
  label?: string | null;
  icon?: string | null;
  options?: string | null;
  link?: string | null;
  access?: string | null;
  footer_order?: number | null;
  parent_id?: number | null;
  page_id?: number | null;
  sub_items?: FooterItem[] | null;
}

export type SetValueCallback = (newValue: string, attribute: string) => void | null;
export type SetErrorCallback = (error: string) => void;
export type SectionCallback = (section: Section) => void | null;
export type SectionActionCallback = (section: Section, action: ActionType) => void | null;
export type CellCallback = (cell: Cell) => void | null;
export type CellActionCallback = (cell: Cell, action: ActionType) => void | null;
export type GeneratedCellsCallback = (cells: Cell[]) => void | null;
