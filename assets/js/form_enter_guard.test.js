import { describe, test, expect, beforeEach } from 'vitest'
import { handleFormEnter } from './form_enter_guard.js'

function enter(target, key = 'Enter') {
  const event = new KeyboardEvent('keydown', { key, bubbles: true, cancelable: true })
  Object.defineProperty(event, 'target', { value: target })
  handleFormEnter(event)
  return event
}

describe('handleFormEnter', () => {
  beforeEach(() => {
    document.body.innerHTML = `
      <form data-enter-guard>
        <input id="text" type="text" />
        <select id="select"></select>
        <textarea id="textarea"></textarea>
        <button id="button">Save</button>
      </form>
      <form><input id="plain" type="text" /></form>
    `
  })

  const el = id => document.getElementById(id)

  test('Enter in a text input or select of a guarded form submits nothing', () => {
    expect(enter(el('text')).defaultPrevented).toBe(true)
    expect(enter(el('select')).defaultPrevented).toBe(true)
  })

  test('Enter on a button or in a textarea works as usual', () => {
    expect(enter(el('button')).defaultPrevented).toBe(false)
    expect(enter(el('textarea')).defaultPrevented).toBe(false)
  })

  test('other keys, and forms without the guard, are left alone', () => {
    expect(enter(el('text'), 'a').defaultPrevented).toBe(false)
    expect(enter(el('plain')).defaultPrevented).toBe(false)
  })
})
