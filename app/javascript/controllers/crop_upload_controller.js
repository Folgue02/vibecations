import { Controller } from "@hotwired/stimulus"
import Cropper from "cropperjs"

// Wraps an image file input: on selection it opens a cropper locked to the
// configured aspect ratio, downscales + re-encodes the result to WebP, swaps it
// back into the input, and shows a preview. Handles multiple files by cropping
// each in turn. The server still validates type/size (see ImageValidatable).
export default class extends Controller {
  static targets = ["input", "image", "dialog", "preview", "current"]
  static values = { ratio: Number, width: Number, height: Number, quality: { type: Number, default: 0.85 } }

  select(event) {
    this.queue = Array.from(event.target.files)
    this.results = []
    if (this.queue.length) this.next()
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
    const data = new DataTransfer()
    this.results.forEach((file) => data.items.add(file))
    this.inputTarget.files = data.files
    this.renderPreview()
  }

  renderPreview() {
    this.previewTarget.innerHTML = ""
    this.results.forEach((file) => {
      const img = document.createElement("img")
      img.src = URL.createObjectURL(file)
      img.className = "h-16 w-16 rounded-lg object-cover border"
      this.previewTarget.appendChild(img)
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
    this.destroyCropper()
  }
}
