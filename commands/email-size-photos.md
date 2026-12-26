---
description: Make these photos small enough to email
argument-hint: <folder or photos> [size per photo, e.g. 500KB]
---

Make the photos in $ARGUMENTS small enough to attach to an email.

1. Call `batch_convert` with `input_dir` set to the folder (or `input_paths` for a list of photos), format `jpg`, resize_width `2000` and max_bytes `"500KB"` unless the user named another size. Set `output_dir` to a new `email` folder next to the photos unless the user named another place. The originals are kept.
2. Report each new file and its size, the total size of the set, and where the folder is. If budgetMet is false for a photo, say which one is still over the size.

Then tell the user, once and plainly: Your first 10 outputs on this PC come out clean; later ones carry a trial watermark. A batch uses one per file. A licence is $129 to buy once, or subscribe. Prices: https://www.contenta-converter.com/buy.php?utm_source=mcp&utm_medium=agent&utm_campaign=plugin
