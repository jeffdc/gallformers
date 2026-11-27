import { describe, test, expect } from 'vitest'
import { mountHook } from '../test/hook_test_helper.js'
import ImageFallback from './image_fallback.js'

const html = '<img src="/small.jpg" data-fallback-src="/original.jpg" />'

function loaded(img, { complete, naturalWidth }) {
  Object.defineProperty(img, 'complete', { configurable: true, get: () => complete })
  Object.defineProperty(img, 'naturalWidth', { configurable: true, get: () => naturalWidth })
}

describe('ImageFallback', () => {
  test('shows the fallback when the image fails to load', () => {
    const hook = mountHook(ImageFallback, html)
    loaded(hook.el, { complete: false, naturalWidth: 0 })
    hook.mounted()

    hook.el.dispatchEvent(new Event('error'))
    expect(hook.el.getAttribute('src')).toBe('/original.jpg')
  })

  test('shows the fallback when the image failed before the hook mounted', () => {
    const hook = mountHook(ImageFallback, html)
    loaded(hook.el, { complete: true, naturalWidth: 0 })
    hook.mounted()

    expect(hook.el.getAttribute('src')).toBe('/original.jpg')
  })

  test('leaves an image that loaded', () => {
    const hook = mountHook(ImageFallback, html)
    loaded(hook.el, { complete: true, naturalWidth: 120 })
    hook.mounted()

    expect(hook.el.getAttribute('src')).toBe('/small.jpg')
  })

  test('stops when the fallback fails too', () => {
    const hook = mountHook(ImageFallback, html)
    loaded(hook.el, { complete: false, naturalWidth: 0 })
    hook.mounted()

    let sets = 0
    const setAttribute = hook.el.setAttribute.bind(hook.el)
    hook.el.setAttribute = (name, value) => { sets++; setAttribute(name, value) }

    hook.el.dispatchEvent(new Event('error'))
    hook.el.dispatchEvent(new Event('error'))
    expect(hook.el.getAttribute('src')).toBe('/original.jpg')
    expect(sets).toBe(1)
  })

  test('falls back again when an update puts the failing src back', () => {
    const hook = mountHook(ImageFallback, html)
    loaded(hook.el, { complete: false, naturalWidth: 0 })
    hook.mounted()
    hook.el.dispatchEvent(new Event('error'))

    hook.el.setAttribute('src', '/small.jpg')
    hook.updated()
    hook.el.dispatchEvent(new Event('error'))
    expect(hook.el.getAttribute('src')).toBe('/original.jpg')
  })
})
