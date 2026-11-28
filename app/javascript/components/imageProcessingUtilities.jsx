import { sitePath } from "../sitePath";
// /app/javascript/components/image{processingUtilities.jsx

import {isPresent} from "./utilities";

// The video tag written in text: VideoImage:"name". The rich-text editor
// saves quote marks in text as &quot;, so either form is accepted.
export const VIDEO_IMAGE_PATTERN = /VideoImage:\s*(?:"|&quot;)\s*(.+?)\s*(?:"|&quot;)/;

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
    if (!isPresent(content?.description)) return;

    const match = content.description.match(VIDEO_IMAGE_PATTERN);

    if (match) replaceVideoImageTag(content, match[1]);
  });
}

export function handleVideoImageTag(description) {
  if (isPresent(description)) {
    const match = description.match(VIDEO_IMAGE_PATTERN);

    if (match) description = processVideoImageTag(description, match[1]);
  }

  return description;
}

function replaceVideoImageTag(content, name) {
  content.description = processVideoImageTag(content.description, name);
}

export function processVideoImageTag(description, name) {
  const imageFile = imageFileFindByName(name)
  const imageUrl = imageFile.image_url;
  let results = description;

  if (imageUrl) {
    // Captions are rich text (often "<p>…</p>"); a paragraph inside the link
    // would close the surrounding paragraph and leave the link empty, so the
    // label is the caption's plain text.
    const captionText = new DOMParser().parseFromString(imageFile.caption || "", "text/html").body.textContent.trim();
    const label = (captionText || imageFile.name || "Video")
      .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    // The player shows an MP3 in its audio element.
    const mimeType = (imageFile.mime_type || "").replace(/[^\w\/.+-]/g, "");

    const videoTag = `<a href="#" onclick="showVideoPlayer('${imageUrl}', '${mimeType}')">${label}</a>`;

    results = results.replace(VIDEO_IMAGE_PATTERN, videoTag);
  }

  return results;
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
