import { describe, test, expect } from 'vitest'
import { mountHook } from '../test/hook_test_helper.js'
import IsolateChanges from './isolate_changes.js'

describe('IsolateChanges', () => {
  for (const type of ['change', 'input']) {
    test(`a ${type} event inside doesn't reach the enclosing form`, () => {
      const form = document.createElement('form')
      document.body.appendChild(form)
      const hook = mountHook(IsolateChanges, '<div><input type="checkbox" /></div>')
      form.appendChild(hook.el)
      hook.mounted()

      let reached = false
      form.addEventListener(type, () => { reached = true })
      hook.el.querySelector('input').dispatchEvent(new Event(type, { bubbles: true }))

      expect(reached).toBe(false)
    })
  }
})
