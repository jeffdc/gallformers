// SourceReader hook: the review pages' reader panel (review_reader).
// On opening, and when the quote or the find changes, it brings the first
// marked words into view: what is looked for, or else the quote. With no
// words marked (a find with no match), the quoted block. The server marks them.
const SourceReader = {
  mounted() {
    this.find = this.el.dataset.find || ""
    this.cited = this.el.dataset.cited || ""
    this.reveal()
  },
  updated() {
    const find = this.el.dataset.find || ""
    const cited = this.el.dataset.cited || ""
    if (find === this.find && cited === this.cited) return
    this.find = find
    this.cited = cited
    this.reveal()
  },
  reveal() {
    const target = this.el.querySelector("mark") || this.el.querySelector("[data-cited]")
    if (target) target.scrollIntoView({block: "center"})
  }
}

export default SourceReader
