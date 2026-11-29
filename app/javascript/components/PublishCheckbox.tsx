// app/javascript/components/PublishCheckbox.tsx

import React, { useId } from "react";

// "Publish" beside an editor's Save: ticked, the save is also published, so
// the change is on the site at once. Unticked (the default), it stays a draft
// for Review and publish. The server side is in PublishingRequests.
export default function PublishCheckbox({ checked, onChange }: { checked: boolean; onChange: (checked: boolean) => void }) {
  const id = useId();
  return (
    <span className="form-check form-check-inline publish-on-save" title="Publish this change as soon as it is saved">
      <input id={id} type="checkbox" className="form-check-input" checked={checked} onChange={event => onChange(event.target.checked)} />
      <label htmlFor={id} className="form-check-label">Publish</label>
    </span>
  );
}
