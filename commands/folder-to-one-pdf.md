---
description: Turn a folder of photos or scans into one PDF
argument-hint: <folder of images>
---

Put the images in $ARGUMENTS into one PDF.

1. List the image files in the folder in name order.
2. Call `create_pdf_album` with `input_paths` set to those files, `photos_per_page` `1` (one image per page, best for scans and documents; use `4` when the user wants a photo album) and `output_path` set to a PDF named after the folder, next to it.
3. Report where the PDF is, its page count and its size.

Say plainly, before running it on the trial: a PDF album made on the trial is always marked, even while free outputs are left. `get_license_status` shows whether this PC has a licence.
Then tell the user, once and plainly: Your first 10 outputs on this PC come out clean; later ones carry a trial watermark. A batch uses one per file. A licence is $129 to buy once, or subscribe. Prices: https://www.contenta-converter.com/buy.php?utm_source=mcp&utm_medium=agent&utm_campaign=plugin
