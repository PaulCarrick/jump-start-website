// /app/assets/javascripts/views/shared/utilities
// noinspection JSUnusedGlobalSymbols

var lastPage;

function setupScroll() {
  window.addEventListener("load", () => {
    document.body.classList.add("loaded");

    const params = new URLSearchParams(window.location.search);
    const sectionName = params.get("section_name");

    if (sectionName) {
      setTimeout(() => {
        const sectionElement = document.getElementById(sectionName);

        if (sectionElement)
          sectionElement.scrollIntoView({behavior: "smooth", block: "start"});
      }, 750); // Delay in milliseconds
    }
  });
}

function reloadPage(delay) {
  setTimeout(() => {
    sessionStorage.setItem("reloadStatus", "Reloaded");
    window.location.reload();
  }, delay);
}

function refreshPage(delay) {
  if (lastPage) return; // Everything is done. Nothing to do.

  const reloadStatus = sessionStorage.getItem("reloadStatus");

  if ((reloadStatus === "Done") && !lastPage) { // We need to clear the status
    sessionStorage.removeItem("reloadStatus");

    lastPage = window.location.href

    return;
  }
  else if (reloadStatus === "Reloaded") { // We have reloaded the page
    sessionStorage.setItem("reloadStatus", "Done");

    return;
  }

  sessionStorage.setItem("reloadStatus", "Pending");

  reloadPage(delay);
}

function incrementSessionStorage(key) {
  let originalValue = parseInt(sessionStorage.getItem(key), 10) || 0;
  const newValue    = originalValue + 1;

  sessionStorage.setItem(key, newValue);

  return newValue;
}

function handleEditorChange(content, id) {
  if (content == null || !id) return;

  const hiddenFieldName = id.replace(/-/g, "_");
  const hiddenField     = document.getElementById(hiddenFieldName);

  if (hiddenField) hiddenField.value = content;
}

function setError(errorMessage) {
  const errorArea = document.getElementById('error-area');

  if (errorArea)
    errorArea.innerHTML = '<p style="color: red;">' + errorMessage + '</p>';
}

function clearError() {
  const errorArea = document.getElementById('error-area');

  if (errorArea)
    errorArea.innerHTML = '';
}

function checkHtml(field) {
  let results      = true;
  let errorMessage = null;

  if (!field || !field.value)
    return results;

  try {
    const parser = new DOMParser();
    const doc    = parser.parseFromString(field.value, 'text/html');

    if (doc.querySelector('parsererror')) {
      errorMessage = 'The HTML content is invalid. Please correct it.';
      results      = false;

      field.classList.add('invalid');
    }
    else {
      results = true;
    }
  }
  catch (e) {
    errorMessage = `HTML Validation Errors:<br>${e.toString()}`;

    field.classList.add('invalid');

    results = false;
  }

  if (errorMessage)
    setError(errorMessage);
  else
    clearError();

  return results;
}

function checkJSON(field, jsonText) {
  let results      = true;
  let errorMessage = null;

  if (!field || !field.value)
    return results;

  try {
    JSON.parse(jsonText ? jsonText : field.value);
  }
  catch (e) {
    errorMessage = `JSON Validation Errors:<br>${e.toString()}`;

    field.classList.add('invalid');

    results = false;
  }

  if (errorMessage)
    setError(errorMessage);
  else
    clearError();

  return results;
}

// Plays a video, an MP3 in the player's audio element (a video element would
// show an empty black box above the audio controls), or shows a PDF in the
// player's PDF viewer. The type is the file's MIME type; without it, the
// address's extension decides (.mp3 is audio, .pdf a PDF).
function showVideoPlayer(src, mimeType) {
  addVideoPlayer();

  const videoPlayer  = document.getElementById('videoPlayer');
  const videoElement = document.getElementById('videoElement');
  const audioElement = document.getElementById('audioElement');
  const pdfElement   = document.getElementById('pdfElement');
  const pdfLink      = document.getElementById('pdfLink');

  if (!(videoPlayer && videoElement))
    return;

  const isPdf   = pdfElement && (mimeType ? mimeType === 'application/pdf' : /\.pdf(?:$|[?#])/i.test(src));
  const isAudio = !isPdf && audioElement && (mimeType ? mimeType.startsWith('audio/') : /\.mp3(?:$|[?#])/i.test(src));
  const playerElement = isPdf ? pdfElement : (isAudio ? audioElement : videoElement);

  videoElement.style.display = (isAudio || isPdf) ? 'none' : '';
  if (audioElement) audioElement.style.display = isAudio ? '' : 'none';
  if (pdfElement) pdfElement.style.display = isPdf ? '' : 'none';
  if (pdfLink) {
    pdfLink.style.display = isPdf ? '' : 'none';
    pdfLink.href          = isPdf ? src : '#';
  }

  playerElement.src         = src;
  videoPlayer.style.display = 'block';
}

// The player is part of a page's layout (_page_contents.erb). A screen
// without it, such as the column editor's preview, gets one the first time a
// video link is clicked, so the link never does nothing.
function addVideoPlayer() {
  if (document.getElementById('videoPlayer'))
    return;

  const videoPlayer = document.createElement('div');

  videoPlayer.id            = 'videoPlayer';
  videoPlayer.style.cssText = 'display: none; position: fixed; top: 0; left: 0; width: 100%; height: 100%; background-color: rgba(0,0,0,0.8); z-index: 3000;';
  videoPlayer.innerHTML     =
    '<div style="position: relative; width: 80%; max-width: 800px; margin: 50px auto; background: #fff; padding: 20px; border-radius: 10px;">' +
    '<video id="videoElement" controls style="width: 100%;"></video>' +
    '<audio id="audioElement" controls style="width: 100%; display: none;"></audio>' +
    '<iframe id="pdfElement" title="PDF viewer" style="width: 100%; height: 70vh; border: 0; display: none;"></iframe>' +
    '<a id="pdfLink" href="#" target="_blank" rel="noopener" style="display: none;">Open the PDF in a new tab</a>' +
    '<button type="button" class="btn btn-danger" onclick="closeVideoPlayer()" style="display: block; margin: 20px auto;">Close</button>' +
    '</div>';
  document.body.appendChild(videoPlayer);
}

// A link made from a VideoImage:"name" tag goes to the file itself and names
// its type in data-media-player. Clicking it opens the player over the page
// instead; if this script is not on the page, the browser opens the file in
// a new tab rather than jumping to the top of the page.
if (!window.mediaPlayerLinksReady) {
  window.mediaPlayerLinksReady = true;
  document.addEventListener('click', event => {
    const link = event.target.closest && event.target.closest('a[data-media-player]');

    if (!link || event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey)
      return;

    event.preventDefault();
    showVideoPlayer(link.getAttribute('href'), link.dataset.mediaPlayer);
  });
}

function closeVideoPlayer() {
  const videoPlayer = document.getElementById('videoPlayer');

  if (!videoPlayer)
    return;

  [ document.getElementById('videoElement'), document.getElementById('audioElement') ].forEach(element => {
    if (!element) return;

    element.pause();
    element.removeAttribute('src');
    element.load();
  });

  const pdfElement = document.getElementById('pdfElement');

  if (pdfElement) pdfElement.removeAttribute('src');

  videoPlayer.style.display = 'none';
}

function clearSort() {
  const currentUrl   = new URL(window.location.href);
  const params       = currentUrl.searchParams;
  const new_params   = {};
  let existingParams = false;

  for (const key of params.keys()) {
    if (!key.startsWith('sort') && !key.startsWith('direction') && !key.startsWith('clear_sort')) {
      new_params[key] = params[key];
      existingParams  = true
    }
  }

  if (existingParams)
    document.location.href = `${currentUrl.pathname}?${new_params.toString()}&clear_sort=true`;
  else
    document.location.href = currentUrl.pathname + "?clear_sort=true";
}

function clearSearch() {
  const currentUrl   = new URL(window.location.href);
  const params       = currentUrl.searchParams;
  const new_params   = {};
  let existingParams = false;

  for (const key of params.keys()) {
    if (!key.startsWith('q[') && !key.startsWith('clear_search')) {
      new_params[key] = params[key];
      existingParams  = true
    }
  }

  if (existingParams)
    document.location.href = `${currentUrl.pathname}?${new_params.toString()}&clear_search=true`;
  else
    document.location.href = currentUrl.pathname + "?clear_search=true";
}

function clearForm(formId) {
  const form = document.getElementById(formId);

  if (!form) {
    console.error(`Form with ID "${formId}" not found.`);
    return;
  }

  Array.from(form.elements).forEach(element => {
    switch (element.type) {
      case 'text':
      case 'search':
      case 'email':
      case 'number':
      case 'password':
      case 'textarea':
        element.value = ''; // Clear text inputs and textareas
        break;
      case 'checkbox':
      case 'radio':
        element.checked = false; // Uncheck checkboxes and radio buttons
        break;
      case 'select-one':
      case 'select-multiple':
        element.selectedIndex = -1; // Deselect options
        break;
      default:
        // For other input types like buttons, files, etc., do nothing
        break;
    }
  });
}

function setSelectedForArray(group, fields) {
  const selectedRadio = document.querySelector(`input[name="${group}"]:checked`);

  if (!selectedRadio) return;

  fields.forEach((fieldId) => {
    const hiddenField = document.getElementById(fieldId);

    if (hiddenField)
      hiddenField.value = (fieldId === selectedRadio.value).toString();
    else
      console.warn(`Hidden field with ID "${fieldId}" not found.`);
  });
}

function setupRadioGroupArray(group, fields) {
  let selectedField = null;

  fields.forEach((fieldId) => {
    const hiddenField = document.getElementById(fieldId);

    if (hiddenField && hiddenField.value === "true")
      selectedField = fieldId;
  });

  if (!selectedField) {
    console.warn("No hidden field is set to true.");
    return;
  }

  const radioToSelect = document.querySelector(`input[name="${group}"][value="${selectedField}"]`);

  if (radioToSelect)
    radioToSelect.checked = true;
  else
    console.warn(`Radio button with value "${selectedField}" not found in group "${group}".`);
}

function focusOnFields(shortcutMap) {
  document.removeEventListener("keydown", handleKeyPress);

  function handleKeyPress(event) {
    if (event.altKey && shortcutMap[event.key]) {
      event.preventDefault();

      let inputField = document.getElementById(shortcutMap[event.key]);

      if (inputField)
        inputField.focus();
    }
  }

  document.addEventListener("keydown", handleKeyPress);
}
