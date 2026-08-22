import { Controller } from "@hotwired/stimulus"
import Cropper from "cropperjs"

// Wraps an image file input: on selection it opens a cropper locked to the
// configured aspect ratio, downscales + re-encodes the result to WebP, swaps it
// back into the input, and shows a preview. Handles multiple files by cropping
// each in turn. The server still validates type/size (see ImageValidatable).
export default class extends Controller {
  static targets = ["input", "image", "dialog", "preview", "current"]
  static values = {
    ratio: Number,
    width: Number,
    height: Number,
    // 0.8, not 0.85: the banner caps went up to 2400px, and more pixels at
    // slightly lower quality reads better than fewer at higher — while giving
    // back some of the bytes that resolution costs. There's no image processor
    // here, so whatever is stored is what every device downloads.
    quality: { type: Number, default: 0.8 },
    multiple: { type: Boolean, default: false }
  }

  connect() {
    this.results = []
    // Esc must go through our own cancel path. The browser's default `cancel`
    // just closes the dialog, leaving the Cropper instance alive on a hidden
    // image — and this dialog nests inside the form's dialog when the form is an
    // overlay, so the stray keydown is stopped before an ancestor dialog sees it.
    this.dialogTarget.addEventListener("cancel", this.onCancel)
    this.dialogTarget.addEventListener("keydown", this.onKeydown)
  }

  onCancel = (event) => {
    event.preventDefault()
    this.cancel()
  }

  onKeydown = (event) => {
    if (event.key === "Escape") event.stopPropagation()
  }

  // On each pick: single-file inputs replace, but multi-file inputs ACCUMULATE —
  // so you can add photos one at a time across several browses instead of having
  // to multiselect them all at once (and losing the previous pick each time).
  select(event) {
    if (!this.multipleValue) this.results = []
    const known = new Set(this.results.map((f) => f.name + f.size + f.lastModified))
    this.queue = Array.from(event.target.files).filter(
      (f) => !known.has(f.name + f.size + f.lastModified)
    )
    if (this.queue.length) this.next()
    else this.finish()
  }

  next() {
    if (!this.queue.length) return this.finish()

    const file = this.queue.shift()
    this.currentName = file.name.replace(/\.[^.]+$/, "")
    const reader = new FileReader()
    reader.onload = () => {
      this.imageTarget.src = reader.result
      this.dialogTarget.showModal()
      this.destroyCropper()
      this.cropper = new Cropper(this.imageTarget, {
        // A falsy ratio (0 / unset) means free-form: the user crops any shape.
        aspectRatio: this.ratioValue || NaN,
        viewMode: 1,
        autoCropArea: 1,
        background: false,
        checkOrientation: true // honour EXIF rotation from phone photos
      })
    }
    reader.readAsDataURL(file)
  }

  confirm() {
    const canvas = this.cropper.getCroppedCanvas({
      maxWidth: this.widthValue,
      maxHeight: this.heightValue, // caps size without upscaling; ratio already locked
      imageSmoothingQuality: "high"
    })
    canvas.toBlob(
      (blob) => {
        this.results.push(new File([blob], `${this.currentName}.webp`, { type: "image/webp" }))
        this.closeDialog()
        this.next()
      },
      "image/webp",
      this.qualityValue
    )
  }

  // Cancel skips the current image (useful when cropping several) and moves on.
  cancel() {
    this.closeDialog()
    this.next()
  }

  finish() {
    this.sync()
  }

  // Drop one pending crop (multi-file mode) before the form is submitted.
  remove(event) {
    this.results.splice(Number(event.currentTarget.dataset.index), 1)
    this.sync()
  }

  // Write the accumulated crops back into the file input and redraw the previews.
  sync() {
    const data = new DataTransfer()
    this.results.forEach((file) => data.items.add(file))
    this.inputTarget.files = data.files
    this.renderPreview()
  }

  renderPreview() {
    this.previewTarget.innerHTML = ""
    this.results.forEach((file, index) => {
      const img = document.createElement("img")
      img.src = URL.createObjectURL(file)
      img.className = "h-16 w-16 rounded-lg object-cover border"

      if (!this.multipleValue) {
        this.previewTarget.appendChild(img)
        return
      }

      // Multi-file: wrap each thumbnail with a remove (✕) badge.
      const wrap = document.createElement("div")
      wrap.className = "relative"
      const button = document.createElement("button")
      button.type = "button"
      button.dataset.index = index
      button.dataset.action = "crop-upload#remove"
      button.title = "Remove this photo"
      button.className =
        "absolute -top-2 -right-2 flex h-5 w-5 items-center justify-center rounded-full bg-red-600 text-white shadow hover:bg-red-700"
      button.innerHTML =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor" class="h-3 w-3" aria-hidden="true"><path d="M6.28 5.22a.75.75 0 00-1.06 1.06L8.94 10l-3.72 3.72a.75.75 0 101.06 1.06L10 11.06l3.72 3.72a.75.75 0 101.06-1.06L11.06 10l3.72-3.72a.75.75 0 00-1.06-1.06L10 8.94 6.28 5.22z"/></svg>'
      wrap.append(img, button)
      this.previewTarget.appendChild(wrap)
    })
    // Once a new crop replaces the existing image, hide the old one — showing
    // both the current picture and the just-chosen one side by side is confusing.
    if (this.hasCurrentTarget) this.currentTarget.hidden = this.results.length > 0
  }

  closeDialog() {
    this.destroyCropper()
    this.dialogTarget.close()
  }

  destroyCropper() {
    this.cropper?.destroy()
    this.cropper = null
  }

  disconnect() {
    this.dialogTarget.removeEventListener("cancel", this.onCancel)
    this.dialogTarget.removeEventListener("keydown", this.onKeydown)
    this.destroyCropper()
  }
}
