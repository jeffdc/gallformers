// Keeps the change and input events inside this element from reaching an
// enclosing form's phx-change, whose form recovery would reset the inputs of
// a LiveComponent with its own state (CODING_STANDARDS.md, "LiveComponents
// with Interactive State Must Not Be Inside Forms").
// Usage: <div id="..." phx-hook="IsolateChanges"><.live_component ... /></div>
const IsolateChanges = {
  mounted() {
    for (const type of ["change", "input"]) {
      this.el.addEventListener(type, (e) => e.stopPropagation())
    }
  }
}

export default IsolateChanges
