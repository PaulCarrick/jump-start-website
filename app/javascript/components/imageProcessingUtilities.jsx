import { sitePath } from "../sitePath";
// /app/javascript/components/image{processingUtilities.jsx

import {isPresent} from "./utilities";

// The video tag written in text: VideoImage:"name", or VideoImage:"name|link text"
// to choose the link's words. The rich-text editor saves quote marks in text as
// &quot;, so either form is accepted. Styling inside the quotes (a pasted
// <span style="...">) is read as whole tags, so the quote marks in its
// attributes do not end the name; videoLink drops the tags.
export const VIDEO_IMAGE_PATTERN = /VideoImage:\s*(?:"|&quot;)\s*((?:<[^>]*>|[^<])+?)\s*(?:"|&quot;)/;
const ALL_VIDEO_IMAGE_TAGS = new RegExp(VIDEO_IMAGE_PATTERN.source, "g");

export function handleImageGroup(group, formatting) {
  const imageFiles = imageFilesFindByGroup(group)

  if (imageFiles && (imageFiles.length > 0)) {
    const newFormatting = addImagesToFormatting(formatting, imageFiles);

    return [null, newFormatting];
  } else {
    return [missingImageUrl(), formatting];
  }
}

export function handleImageArray(imageList, formatting) {
  const images = imageList.split(",").map(imageName => imageFileFindByName(imageName.trim()));

  return [null, addImagesToFormatting(formatting, images)];
}

export function processVideoImages(contents) {
  contents.forEach(content => {
    if (isPresent(content?.description)) content.description = handleVideoImageTag(content.description);
  });
}

// Turns every VideoImage tag in the text into a link that opens the file in
// the player over the page.
export function handleVideoImageTag(text) {
  if (!isPresent(text)) return text;

  return text.replace(ALL_VIDEO_IMAGE_TAGS, (tag, reference) => videoLink(reference));
}

function plainText(html) {
  return new DOMParser().parseFromString(html || "", "text/html").body.textContent.trim();
}

function escapeHtml(text) {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

function videoLink(reference) {
  const separator = reference.indexOf("|");
  const name = plainText(separator >= 0 ? reference.slice(0, separator) : reference);
  const linkText = separator >= 0 ? plainText(reference.slice(separator + 1)) : "";
  const imageData = getImageFiles(`q[name_eq]=${encodeURIComponent(name)}`);
  const imageFile = imageData.find(file => file.name === name);

  // A file that is not in Media shows its words without a link.
  if (!imageFile?.image_url) return escapeHtml(linkText || name);

  // Captions are rich text (often "<p>…</p>"); a paragraph inside the link
  // would close the surrounding paragraph and leave the link empty, so the
  // label is plain text.
  const label = escapeHtml(linkText || plainText(imageFile.caption) || imageFile.name || "Video");
  // The player shows an MP3 in its audio element and a PDF in its viewer.
  // The link goes to the file itself; utilities.js opens it in the player
  // over the page (data-media-player names its type), and without that
  // script the file opens in a new tab.
  const mimeType = (imageFile.mime_type || "").replace(/[^\w\/.+-]/g, "");
  const imageUrl = imageFile.image_url.replace(/['"\\<>]/g, encodeURIComponent);

  return `<a href="${imageUrl}" data-media-player="${mimeType}" target="_blank" rel="noopener">${label}</a>`;
}

export function addImagesToFormatting(formatting, images) {
  formatting.slide_show_images = images.map(image => ({
    image_url: image.image_url,
    caption: image.caption,
    description: image.description
  }));

  return formatting;
}

export function imageFilesFindByGroup(group) {
  const imageData = getImageFiles(`q[group_eq]=${group}`);

  if (imageData && (imageData.length > 0))
    return imageData;
  else
    return missingImageFile();
}

export function imageFileFindByName(name) {
  const imageData = getImageFiles(`q[name_eq]=${name}`);

  if (imageData && (imageData.length > 0))
    return imageData[0];
  else
    return missingImageFile();
}

export function missingImageFile(name = "Unknown") {
  const imageFile = {
    name: "Missing File",
    caption: "Missing File",
    description: `We could not find an image named: ${name}.`,
    mime_type: "image/jpeg",
    group: null,
    image_url: missingImageUrl(),
  }

  return imageFile;
}

export function missingImageUrl() {
  const rootPath = `${location.protocol}//${location.host}`;

  return `${rootPath}/images/missing-image.jpg`;
}

export function getImageFiles(query) {
  try {
    const xhr = new XMLHttpRequest();

    xhr.open("GET", sitePath(`/api/v1/image_files?${query}`), false);
    xhr.send();

    if (xhr.status === 200)
      return (JSON.parse(xhr.responseText));
    else
      return [missingImageFile("Unknown")];
  } catch (err) {
    return [missingImageFile("Unknown")];
  }
}
