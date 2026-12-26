---
description: Open a file nothing else opens
argument-hint: <image file>
---

Find out what $ARGUMENTS is and turn it into a picture the user can open anywhere.

1. Call `detect_format` with `input_path` set to the file, for its real format (whatever its extension says).
2. Call `get_file_info` with `input_path` set to the file, for its size in pixels, colour depth and camera or page details.
3. Tell the user in a few lines what the file is, and offer a JPG copy (photos) or a PNG copy (graphics, screenshots, anything with transparency).
4. Convert only when the user says yes: call `convert_image` with `input_path` set to the file and format `jpg` or format `png`. Write next to the source unless the user named another place, and say where the copy is.

Then tell the user, once and plainly: Your first 10 outputs on this PC come out clean; later ones carry a trial watermark. A batch uses one per file. A licence is $129 to buy once, or subscribe. Prices: https://www.contenta-converter.com/buy.php?utm_source=mcp&utm_medium=agent&utm_campaign=plugin
