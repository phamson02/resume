// Renders resume.yaml, scaling vertical gaps to fill the page count.

#let data = yaml(sys.inputs.at("data", default: "resume.yaml"))
#let settings = data.at("settings", default: (:))
#let fit-settings = settings.at("fit", default: (:))

// YAML lengths and colors arrive as strings.
#let parse(value) = if type(value) == str { eval(value) } else { value }
#let setting(key, default) = parse(settings.at(key, default: default))

#let pages = fit-settings.at("pages", default: 1)
#let min-spacing = fit-settings.at("min-spacing", default: 0.3)
#let max-spacing = fit-settings.at("max-spacing", default: 1.6)
#let min-font-size = parse(fit-settings.at("min-font-size", default: "9pt"))
#let base-font-size = setting("font-size", "10pt")
#let accent-color = setting("accent-color", "rgb(\"#1f3a5f\")")
#let link-color = setting("link-color", "none")
#let link-color = if link-color == none { accent-color } else { link-color }
#let heading-style = settings.at("heading-style", default: "smallcaps")
#let date-format = settings.at("date-format", default: "month")
#let technologies-style = settings.at("technologies-style", default: "subtle")
#let hidden-location = settings.at("hide-location", default: none)
#let contact-icons = settings.at("contact-icons", default: true)
#let margin = settings.at("margin", default: (x: "0.4in", y: "0.25in"))


// Typst markup, plus [@key] citations.
#let markup(value) = {
  let source = str(value).replace(
    regex("\\[@([^\\]\\s]+)\\]"),
    match => "#cite(label(\"" + match.captures.first() + "\"))",
  )
  eval(source, mode: "markup")
}

#let regex-escape(text) = text.replace(regex("[\\\\.+*?()|\\[\\]{}^$]"), match => "\\" + match.text)

#let month-names = ("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec")

// "6/2026 - Present" -> "Jun 2026 – Present"
#let format-date(value) = {
  let source = str(value)
  if date-format == "month" {
    source = source.replace(
      regex("\\b(\\d{1,2})/(\\d{4})\\b"),
      match => month-names.at(int(match.captures.first()) - 1) + " " + match.captures.last(),
    )
  }
  markup(source.replace(regex("\\s+-\\s+"), " – "))
}

#let icon(name) = {
  let source = read("icons/" + name + ".svg").replace("<path ", "<path fill=\"" + accent-color.to-hex() + "\" ")
  box(height: 0.72em, baseline: 0.1em, image(bytes(source), format: "svg"))
}

// Extra space on top of the line pitch; the fit scales these.
#let leading = 0.2em
#let gaps = (
  section: 0.5em,
  after-rule: 0.4em,
  entry: 0.29em,
  item: 0.1em,
)

#let right-aligned-row(left, right) = grid(
  columns: (1fr, auto),
  column-gutter: 1em,
  left, right,
)

#let render-header(gap) = {
  v(0.9em)
  align(center, text(size: 2em, weight: "bold", tracking: 0.06em, fill: accent-color, upper(data.name)))
  v(0.05em)
  let separator = if contact-icons { h(1.2em) } else { [ #text(font: "New Computer Modern Math")[⋄] ] }
  for (index, line) in data.contact.enumerate() {
    if index > 0 { v(0.2em) }
    let items = line.map(item => {
      let (body, name) = if type(item) == dictionary {
        let body = if "url" in item { link(item.url, item.text) } else { item.text }
        (body, item.at("icon", default: none))
      } else {
        (item, none)
      }
      if contact-icons and name != none { [#icon(name)#h(0.35em)#body] } else { body }
    })
    align(center, items.join(separator))
  }
}

#let render-heading(title, gap) = {
  v(gaps.section * gap)
  block(
    width: 100%,
    inset: (bottom: 0.01em),
    stroke: (bottom: 0.6pt + accent-color),
    if heading-style == "smallcaps" {
      text(size: 1.05em, weight: "bold", tracking: 0.04em, fill: accent-color, smallcaps(title))
    } else {
      text(weight: "bold", upper(title))
    },
  )
  v(gaps.after-rule * gap)
}

#let render-bullet(body) = grid(
  columns: (2.19em, 1fr),
  align(right)[#text(font: "New Computer Modern Math")[•]#h(0.5em)], markup(body),
)

#let render-entry(item, gap) = {
  let title = text(weight: "bold", markup(item.title))
  if "url" in item { title = link(item.url, text(fill: black, title)) }
  if "subtitle" in item { title += [, #markup(item.subtitle)] }
  let has-role = "role" in item
  let location = item.at("location", default: none)
  if location == hidden-location { location = none }
  let date = if "date" in item { format-date(item.date) }

  right-aligned-row(title, date)
  if has-role or location != none {
    let role = if has-role { markup(item.role) }
    if has-role and item.at("role-style", default: "italic") == "italic" { role = emph(role) }
    right-aligned-row(role, if location != none { emph(markup(location)) })
  }

  let bullets = item.at("bullets", default: ())
  if bullets.len() > 0 {
    v(gaps.item * gap)
    for (index, bullet) in bullets.enumerate() {
      if index > 0 { v(gaps.item * gap) }
      render-bullet(bullet)
    }
  }
  if "technologies" in item {
    v(gaps.item * gap)
    let line = if technologies-style == "subtle" {
      text(fill: luma(30%))[_Technologies:_ #markup(item.technologies)]
    } else {
      [*Technologies*: #markup(item.technologies)]
    }
    pad(left: 1.23em, line)
  }
}

#let render-bibliography(section, gap) = {
  let highlight = section.at("highlight", default: ())
  show bibliography: set par(spacing: leading + gaps.item * gap)
  show bibliography: it => {
    if highlight.len() == 0 { return it }
    show regex(highlight.map(regex-escape).join("|")): strong
    it
  }
  bibliography(
    section.file,
    title: none,
    style: section.at("style", default: "ieee"),
    full: section.at("full", default: true),
  )
}

#let render-section(section, gap) = {
  render-heading(section.title, gap)
  let items = section.at("items", default: ())
  if section.type == "entries" {
    for (index, item) in items.enumerate() {
      if index > 0 { v(gaps.entry * gap) }
      render-entry(item, gap)
    }
  } else if section.type == "bibliography" {
    render-bibliography(section, gap)
  } else if section.type == "skills" {
    grid(
      columns: (15.02em, 1fr),
      row-gutter: leading + gaps.item * gap,
      ..items.map(item => (text(weight: "bold", markup(item.label)), markup(item.value))).flatten(),
    )
  } else if section.type == "awards" {
    for (index, item) in items.enumerate() {
      if index > 0 { v(gaps.item * gap) }
      let title = text(weight: "bold", markup(item.title))
      if "detail" in item { title += [, #markup(item.detail)] }
      right-aligned-row(title, format-date(item.date))
    }
  } else {
    panic("unknown section type: " + section.type)
  }
}

#let render(gap, font-size) = {
  set text(size: font-size)
  render-header(gap)
  for section in data.sections { render-section(section, gap) }
}

#set document(title: data.name + " - Resume", author: data.name)
#set page(paper: settings.at("paper", default: "a4"), margin: (x: parse(margin.x), y: parse(margin.y)))
#set text(
  font: settings.at("font", default: "New Computer Modern"),
  size: base-font-size,
  top-edge: 0.7em,
  bottom-edge: -0.3em,
  hyphenate: true,
)
#set par(
  justify: true,
  leading: leading,
  spacing: leading,
  justification-limits: (spacing: (min: 60%, max: 150%)),
)
#set block(spacing: leading)
#show link: set text(fill: link-color)
#set grid(row-gutter: leading)

#layout(region => {
  let available = region.height * pages - 0.5pt
  let height(gap, font-size) = measure(block(width: region.width, render(gap, font-size))).height
  let fits(gap, font-size) = height(gap, font-size) <= available

  // Largest gap scale that fits, then font size if needed.
  let pinned = sys.inputs.at("spacing", default: none)
  let gap = if pinned != none { float(pinned) } else { max-spacing }
  let font-size = base-font-size
  if pinned == none and not fits(gap, font-size) {
    if fits(min-spacing, font-size) {
      let (low, high) = (min-spacing, max-spacing)
      for _ in range(12) {
        let middle = (low + high) / 2
        if fits(middle, font-size) { low = middle } else { high = middle }
      }
      gap = low
    } else {
      gap = min-spacing
      let (low, high) = (min-font-size.pt(), base-font-size.pt())
      for _ in range(8) {
        let middle = (low + high) / 2
        if fits(gap, middle * 1pt) { low = middle } else { high = middle }
      }
      font-size = low * 1pt
    }
  }
  let fitted = fits(gap, font-size)
  [#metadata((spacing: gap, font-size: font-size, fits: fitted)) <fit>]
  render(gap, font-size)
})
