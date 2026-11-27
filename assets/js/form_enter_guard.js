// Enter doesn't submit a <.form> (core_components.ex renders it with
// data-enter-guard) from a text input or select: only its button does, so a
// typeahead's Enter confirms a choice without saving the form. Enter on a
// button, or in a textarea, works as usual. One listener on the document,
// because a form needs no id for it.

const ENTER_ALLOWED = ['BUTTON', 'TEXTAREA']

export function handleFormEnter(event) {
  if (event.key !== 'Enter') return
  const target = event.target
  if (!(target instanceof Element) || ENTER_ALLOWED.includes(target.tagName)) return
  if (target.closest('form[data-enter-guard]')) event.preventDefault()
}

export function installFormEnterGuard(doc = document) {
  doc.addEventListener('keydown', handleFormEnter)
}
