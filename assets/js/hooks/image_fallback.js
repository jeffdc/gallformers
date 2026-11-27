// Shows an <img>'s data-fallback-src when its src fails to load: an admin
// thumbnail whose sized variant isn't made yet shows the original. Also when
// the image failed before the hook mounted, or a LiveView update put the
// failing src back.
// Usage: <img id="..." phx-hook="ImageFallback" src={small} data-fallback-src={original} />
const ImageFallback = {
  mounted() {
    this.el.addEventListener("error", () => this.fallBack())
    this.fallBackIfBroken()
  },

  updated() {
    this.fallBackIfBroken()
  },

  fallBackIfBroken() {
    if (this.el.complete && this.el.naturalWidth === 0) this.fallBack()
  },

  fallBack() {
    const fallback = this.el.dataset.fallbackSrc
    if (fallback && this.el.getAttribute("src") !== fallback) this.el.setAttribute("src", fallback)
  }
}

export default ImageFallback
