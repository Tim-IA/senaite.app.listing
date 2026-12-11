# ViewSwitcher.coffee
#
# "Cards | Table" toggle built only from Bootstrap classes that the listing
# already uses (btn-group, btn, btn-outline-secondary), so it looks like the
# FilterBar buttons next to it. No custom CSS is needed.

import React from "react"

VIEW_MODES = [
  {key: "cards", label: "Cards"}
  {key: "table", label: "Table"}
]


class ViewSwitcher extends React.Component

  render: ->
    {mode, onChange} = @props

    <div className="btn-group btn-group-sm view-switcher"
         role="group" aria-label="Listing view">
      {VIEW_MODES.map (view) =>
        active = mode is view.key
        <button
          key={view.key}
          type="button"
          className={"btn btn-outline-secondary" + (if active then " active" else "")}
          aria-pressed={active}
          onClick={() => onChange(view.key)}>
          {view.label}
        </button>
      }
    </div>


export default ViewSwitcher
