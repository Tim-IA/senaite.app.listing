# ContainerizedView.coffee
#
# Card layout for the analyses listing, Bootstrap classes only:
#
#   [x] Title                                   [state] [remarks]
#   Interim field   Interim field   Interim field      <- editable inputs
#   +--------------------------------------------+
#   | RESULT                  Calculated automatically |
#   | result  +-  unit                              |
#   +--------------------------------------------+
#   Details  Method, instrument & capture info      Retested: No
#
# Three cards per row on wide screens (xl), two on medium, one on small. Every field is drawn by the existing
# cell component, so editing, selection and save/submit use the table's
# handlers. Categories and remarks use the controller's own handlers.

import React from "react"
import TableCell from "./TableCell.coffee"
import TableRemarksRow from "./TableRemarksRow.coffee"

# Left of the title
LEAD_COLUMNS = ["Pos", "Priority"]
# Card title
TITLE_COLUMNS = ["Service", "Title", "getId"]
# State badge, top right
STATE_COLUMN = "state_title"
# Result panel (Unit only with unit choices or a default value)
RESULT_COLUMNS = ["Result", "Uncertainty"]
UNIT_COLUMN = "Unit"
# More interim fields than this: the card spans the full width, the interim
# fields are shown in a compact multi-column grid and start collapsed
INTERIM_MANY = 6

# Meta strip at the bottom of the card (icon, label, value)
META_COLUMNS = [
  {key: "DueDate", icon: "far fa-calendar"}
  {key: "Analyst", icon: "far fa-user"}
  {key: "Attachments", icon: "fas fa-paperclip"}
]
# Details: only offered when the row has a list of choices ...
CHOICE_COLUMNS = ["Method", "Instrument"]
# ... or a value
VALUE_COLUMNS = ["Calculation"]
# Columns that belong to every analysis: always listed under Details.
# Interim fields (defined in the analysis service, item.interimfields) go on
# top of the card. Any other column, e.g. a newly developed one, goes to
# Details, only on the rows where it applies.
STANDARD_COLUMNS = [
  "Specification", "Submitter", "Captured", "ResultCaptureDate",
  "Retested", "Hidden", "Partition"
]


hasValue = (item, key) ->
  value = item[key]
  return no unless value?
  return no if value is ""
  return no if Array.isArray(value) and value.length is 0
  yes

hasChoices = (item, key) ->
  choices = item.choices?[key]
  Array.isArray(choices) and choices.length > 0


# Error boundary: if a child throws while rendering (e.g. the remarks widget
# misses a prop), show the message here instead of unmounting the whole
# listing. The error is also logged to the browser console.
class SafePanel extends React.Component

  constructor: (props) ->
    super(props)
    @state = {error: null}

  @getDerivedStateFromError: (error) ->
    {error: error}

  componentDidCatch: (error, info) ->
    console.error "ContainerizedView: #{@props.label} failed to render", error, info

  render: ->
    if @state.error
      return (
        <div className="alert alert-warning small mb-0">
          {@props.label} failed to render: {String(@state.error?.message or @state.error)}
        </div>
      )
    @props.children


class ContainerizedView extends React.Component

  constructor: (props) ->
    super(props)
    # uid -> true when the "Details" section of that card is open
    # uid -> true/false when the user opened/closed the "Interim Values"
    # section of that card (no entry: default, collapsed only for many fields)
    @state = {details: {}, interims_open: {}}

  toggleDetails: (uid) ->
    @setState (prev) ->
      next = Object.assign {}, prev.details
      next[uid] = not prev.details[uid]
      {details: next}

  toggleInterims: (uid, currently_open) ->
    @setState (prev) ->
      next = Object.assign {}, prev.interims_open
      next[uid] = not currently_open
      {interims_open: next}

  # Is this column visible in the current column configuration?
  isVisible: (key, columns) ->
    return no unless columns[key]
    visible = @props.visible_columns
    if Array.isArray(visible) and visible.length > 0
      return key in visible
    columns[key].toggle isnt no

  # Draw one cell through the existing cell component
  renderCell: (item, key, columns) ->
    <TableCell
      {...@props}
      item={item}
      column_key={key}
      column={columns[key]} />

  # ONE labelled column of ONE row
  renderField: (item, key, columns) ->
    column = columns[key]
    return null unless column

    <div className="col-6 mb-2" key={key}>
      <div className="small text-muted">{column.title}</div>
      {@renderCell(item, key, columns)}
    </div>

  # One interim field as a form row: label left, input right, unit at the end.
  # Multi types (multiple selection / choices) get the class "interim-multi".
  renderInterim: (item, key, columns, field) ->
    column = columns[key]
    return null unless column
    multi = /multi/i.test(String(field?.result_type or ""))

    <div className={"form-row align-items-start mb-1 interim-field" + (if multi then " interim-multi" else "")} key={key}>
      <label className="col-4 col-form-label-sm small mb-0 pt-1 text-left">{column.title}</label>
      <div className="col-6">{@renderCell(item, key, columns)}</div>
      <div className="col-2 small text-muted pt-1">{field?.unit or ""}</div>
    </div>

  # Compact variant for analyses with many interim fields: label above the
  # input, 2 / 3 / 4 columns depending on the width ("wide" fields: full row)
  renderInterimCompact: (item, key, columns, field) ->
    column = columns[key]
    return null unless column
    multi = /multi/i.test(String(field?.result_type or ""))
    size = if field?.wide then "col-12" else "col-6 col-md-4 col-xl-3"
    title = column.title + (if field?.unit then " (#{field.unit})" else "")

    <div className={size + " mb-2 interim-field" + (if multi then " interim-multi" else "")} key={key}>
      <div className="small text-muted text-truncate" title={title}>{title}</div>
      {@renderCell(item, key, columns)}
    </div>

  renderCard: (item, columns) ->
    uid = item.uid
    selected = uid in (@props.selected_uids or [])
    details_open = !!@state.details[uid]

    lead = LEAD_COLUMNS.filter (key) -> columns[key]?
    titles = TITLE_COLUMNS.filter (key) -> columns[key]?
    has_state = columns[STATE_COLUMN]?

    # a column applies to this row when it has a value, choices or is editable
    applies = (key) ->
      hasValue(item, key) or hasChoices(item, key) or key in (item.allow_edit or [])

    # result panel
    result_keys = RESULT_COLUMNS.filter (key) => @isVisible(key, columns)
    show_unit = @isVisible(UNIT_COLUMN, columns) and
      (hasChoices(item, UNIT_COLUMN) or hasValue(item, UNIT_COLUMN))
    result_keys = result_keys.concat([UNIT_COLUMN]) if show_unit

    # remarks: the column defined with type "remarks" in the listing columns
    remarks_key = Object.keys(columns).find (key) -> columns[key]?.type is "remarks"
    has_remarks = remarks_key? and
      (item[remarks_key]? or remarks_key in (item.allow_edit or []))
    remarks_open = has_remarks and uid in (@props.expanded_remarks or [])

    # interim fields: only the ones defined in the analysis service of THIS
    # analysis (item.interimfields), shown as inputs on top of the card
    interim_meta = {}
    interims = []
    for field in (item.interimfields or [])
      continue unless field? and not field.hidden
      continue unless @isVisible(field.keyword, columns)
      interim_meta[field.keyword] = field
      interims.push field.keyword

    meta = META_COLUMNS.filter (entry) => @isVisible(entry.key, columns)
    meta_keys = META_COLUMNS.map (entry) -> entry.key

    known = [].concat(["select"], LEAD_COLUMNS, TITLE_COLUMNS, [STATE_COLUMN],
                      RESULT_COLUMNS, [UNIT_COLUMN], meta_keys,
                      CHOICE_COLUMNS, VALUE_COLUMNS, STANDARD_COLUMNS,
                      interims, [remarks_key])

    many = interims.length > INTERIM_MANY
    interims_open = @state.interims_open[uid] ? not many

    # a non-editable result with interim fields is computed from them
    editable_result = "Result" in (item.allow_edit or [])
    calculated = not editable_result and interims.length > 0
    detail_keys = []
    for key in CHOICE_COLUMNS when @isVisible(key, columns) and hasChoices(item, key)
      detail_keys.push key
    for key in VALUE_COLUMNS when @isVisible(key, columns) and hasValue(item, key)
      detail_keys.push key
    for key in STANDARD_COLUMNS when @isVisible(key, columns)
      detail_keys.push key
    # every other (newly developed) column goes to Details, but only on the
    # rows where it applies, so columns of other analyses' interims stay away
    for key in Object.keys(columns)
      continue if key in known
      detail_keys.push key if @isVisible(key, columns) and applies(key)

    <div className={(if many then "col-12" else "col-12 col-md-6 col-xl-4") + " mb-3"} key={uid}>
      <div className={"card containerized-card" + (if selected then " border-primary" else "")}>

        <div className="card-header bg-white border-0 pb-0 d-flex align-items-center">
          {if @props.show_select_column
            <input
              type="checkbox"
              className="mr-2"
              name={@props.select_checkbox_name}
              value={uid}
              checked={selected}
              disabled={!!(item.disabled or item.readonly)}
              onChange={@props.on_select_checkbox_checked} />
          }
          {lead.map (key) =>
            <div className="mr-2" key={key}>{@renderCell(item, key, columns)}</div>
          }
          {titles.map (key) =>
            <div className="mr-2 font-weight-bold" key={key}>
              {@renderCell(item, key, columns)}
            </div>
          }
          <div className="ml-auto d-flex align-items-center">
            {if has_state
              <span className="badge badge-light border font-weight-normal px-2 py-1">
                {@renderCell(item, STATE_COLUMN, columns)}
              </span>
            }
            {if has_remarks
              <button
                type="button"
                className="btn btn-link btn-sm p-0 ml-2"
                title="Remarks"
                onClick={() => @props.on_remarks_expand_click(uid)}>
                <i className="fas fa-comment"></i>
              </button>
            }
          </div>
        </div>

        <div className="card-body pt-2 pb-2">
          {if interims.length > 0
            <div className="mb-2 interim-section">
              <button
                type="button"
                className="btn btn-link btn-sm p-0 text-dark font-weight-bold mb-1"
                aria-expanded={interims_open}
                onClick={() => @toggleInterims(uid, interims_open)}>
                <i className={"fas mr-1 " + (if interims_open then "fa-chevron-down" else "fa-chevron-right")}></i>
                {"Interim Values (#{interims.length})"}
              </button>
              {if interims_open and many
                <div className="row interim-grid" style={{maxHeight: "22rem", overflowY: "auto"}}>
                  {interims.map (key) => @renderInterimCompact(item, key, columns, interim_meta[key])}
                </div>
              }
              {if interims_open and not many
                interims.map (key) => @renderInterim(item, key, columns, interim_meta[key])
              }
            </div>
          }

          {if result_keys.length > 0
            <div className="bg-light rounded px-3 py-2 mb-2">
              <div className="d-flex align-items-center">
                <span className="small text-uppercase text-muted font-weight-bold">Result</span>
                {if calculated
                  <span className="ml-auto small text-muted">Calculated automatically</span>
                }
              </div>
              <div className="d-flex align-items-center flex-wrap">
                {result_keys.map (key) =>
                  # a read-only uncertainty (e.g. calculated result) is drawn as
                  # plain text by the cell, so add the "±" the input version has
                  plain_uncertainty = key is "Uncertainty" and hasValue(item, key) and
                    not ("Uncertainty" in (item.allow_edit or []))
                  <div
                    className="mr-3 d-flex align-items-center"
                    title={columns[key]?.title}
                    key={key}>
                    {if plain_uncertainty then <span className="mr-1">±</span>}
                    {@renderCell(item, key, columns)}
                  </div>
                }
              </div>
            </div>
          }

          {if details_open and detail_keys.length > 0
            <div className="row border-top pt-2">
              {detail_keys.map (key) => @renderField(item, key, columns)}
            </div>
          }

          {if remarks_open
            <SafePanel label="Remarks">
              <table className="table table-sm mb-0">
                <tbody>
                  <TableRemarksRow
                    {...@props}
                    item={item}
                    uid={uid}
                    column_key={remarks_key}
                    value={item[remarks_key] or ""}
                    className="remarks-row"
                    colspan={@props.columns_count or 12} />
                </tbody>
              </table>
            </SafePanel>
          }
        </div>

        {if meta.length > 0 or detail_keys.length > 0
          <div className="card-footer bg-white border-top-0 pt-1 d-flex align-items-center small">
            {meta.map (entry) =>
              <div className="d-flex align-items-center mr-4" key={entry.key}>
                <i className={entry.icon + " mr-2 text-muted"}></i>
                <div>
                  <div className="text-muted">{columns[entry.key].title}</div>
                  <div>{@renderCell(item, entry.key, columns)}</div>
                </div>
              </div>
            }
            {if detail_keys.length > 0
              <button
                type="button"
                className="btn btn-link btn-sm text-muted p-0 ml-auto"
                title="Details"
                aria-label="Details"
                aria-expanded={details_open}
                onClick={() => @toggleDetails(uid)}>
                <i className="fas fa-ellipsis-v"></i>
              </button>
            }
          </div>
        }
      </div>
    </div>

  # Category header: same handlers as <TableCategoryRow/>
  renderCategory: (category) ->
    expanded = category in (@props.expanded_categories or [])
    selected = category in (@props.selected_categories or [])

    <div
      key={"category-#{category}"}
      category={category}
      onClick={@props.on_category_click}
      className="d-flex align-items-center bg-light border rounded px-2 py-2 mb-2 category-card-header"
      style={{cursor: "pointer"}}>
      {if @props.show_select_column
        <input
          type="checkbox"
          className="mr-2"
          category={category}
          checked={selected}
          onClick={(event) -> event.stopPropagation()}
          onChange={@props.on_category_select} />
      }
      <i className={"fas mr-2 " + (if expanded then "fa-chevron-down" else "fa-chevron-right")}></i>
      <strong>{category}</strong>
    </div>

  render: ->
    {folderitems, columns, categories, show_categories} = @props
    items = folderitems or []

    # flat list without categories
    if not show_categories or not categories? or categories.length is 0
      return (
        <div className="containerized-view row">
          {items.map (item) => @renderCard(item, columns)}
        </div>
      )

    # grouped by category; items without a known category stay visible
    grouped = {}
    ungrouped = []
    for item in items
      if item.category in categories
        (grouped[item.category] ?= []).push item
      else
        ungrouped.push item

    <div className="containerized-view">
      {categories.map (category) =>
        expanded = category in (@props.expanded_categories or [])
        <div key={category} className="mb-2">
          {@renderCategory(category)}
          {if expanded
            <div className="row">
              {(grouped[category] or []).map (item) => @renderCard(item, columns)}
            </div>
          }
        </div>
      }
      {if ungrouped.length > 0
        <div className="row">
          {ungrouped.map (item) => @renderCard(item, columns)}
        </div>
      }
    </div>


export default ContainerizedView
