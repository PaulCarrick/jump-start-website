import { sitePath } from "../sitePath";
import { siteHtml } from "../sitePath";
import { captionText } from './captionText.js';
// /app/javascript/components/RenderSingleImage.jsx

// Render a single Image

import React from "react";
import PropTypes from "prop-types";
import {isPresent} from "./utilities";

const RenderSingleImage = ({
                             content = "",
                             image = "",
                             link = "",
                             options = {},
                           }) => {
  if (!image) return null; // Can't render image if it's not there.

  const isVideo        = /\.mp4(?:$|[?#])/i.test(image);
  const isAudio        = /\.mp3(?:$|[?#])/i.test(image);
  const isPdf          = /\.pdf(?:$|[?#])/i.test(image);
  const hasDescription = isPresent(content);
  // An MP3's or a PDF's link is its own file; a link around the player or the
  // viewer would open the file when its controls are clicked.
  const hasLink        = isPresent(link) && !isAudio && !isPdf;
  const hasCaption     = isPresent(options?.image_caption);
  let contents;

  if (isVideo) contents = renderVideo(image);
  else if (isAudio) contents = renderAudio(image);
  else if (isPdf) contents = renderPdf(image, options);
  else contents = renderImage(image, options);

  if (hasCaption) contents = addCaption(contents, options.image_caption, options);
  if (hasLink) contents = addLink(contents, link);
  if (hasDescription) contents = addDescription(contents, content, options);

  return contents;
};

function renderVideo(image) {
  return (
      <video id="videoElement" controls style={{ width: "100%" }} src={image}/>
  );
}

function renderAudio(image) {
  return (
      <audio controls preload="metadata" style={{ width: "100%" }} src={image}/>
  );
}

// The PDF in the browser's own viewer, with a link for browsers (most phones)
// that show only its first page or none at all.
function renderPdf(image, options) {
  const title = captionText(options?.image_caption || "") || "PDF document";

  return (
      <div className="pdf-viewer">
        <iframe src={image} title={title} loading="lazy" style={{ width: "100%", height: "75vh", border: 0, ...options?.image_styles }}/>
        <a href={image} target="_blank" rel="noopener noreferrer">Open the PDF in a new tab</a>
      </div>
  );
}

function renderImage(image, options) {
  return (
      <img src={image} alt="" className={["img-fluid", options.image_classes].filter(Boolean).join(" ")} style={options.image_styles}/>
  );
}

function addLink(content, link) {
  return <a href={sitePath(link)}>{content}</a>;
}

function addDescription(content, description, options) {
  return (
      <div className="image-container d-flex flex-column">
        {options.description_position === "top" && renderDescription(
            description,
            (options.expanding_rows ||
             options.expanding_cells),
            options.toggleId,
            options.toggleClass
        )}
        <div>{content}</div>
        {options.description_position !== "top" && renderDescription(
            description,
            (options.expanding_rows ||
             options.expanding_cells),
            options.toggleId,
            options.toggleClass
        )}
      </div>
  );
}

function renderDescription(description, expandable, toggleId, toggleClass) {
  return (
      <>
        <div className="ql-editor rich-text-content" dangerouslySetInnerHTML={{ __html: siteHtml(description) }}/>
        {expandable && (
            <div>
              <button id={toggleId} className={`btn ${toggleClass || ""}`}>
                Show More
              </button>
            </div>
        )}
      </>
  );
}

function addCaption(content, caption, options) {
  return (
      <div className="image-container d-flex flex-column">
        {options.caption_position === "top" && renderCaption(caption, options)}
        <div>{content}</div>
        {options.caption_position !== "top" && renderCaption(caption, options)}
      </div>
  );
}

function renderCaption(caption, options) {
  if (caption) {
    return <div className={options.caption_classes}>{captionText(caption)}</div>;
  }
  return null;
}

RenderSingleImage.propTypes = {
  content: PropTypes.string,
  image:   PropTypes.oneOfType([PropTypes.string, PropTypes.object]),
  link:    PropTypes.string,
  options: PropTypes.shape({
                             image_styles:         PropTypes.object,
                             image_classes:        PropTypes.string,
                             caption_classes:      PropTypes.string,
                             image_caption:        PropTypes.string,
                             caption_position:     PropTypes.oneOf(["top", "bottom", null]),
                             description_position: PropTypes.oneOf(["top", "bottom", null]),
                             expanding_rows:       PropTypes.bool,
                             expanding_cells:      PropTypes.string,
                             toggleId:             PropTypes.string,
                             toggleClass:          PropTypes.string,
                           }),
};

export default RenderSingleImage;
