// Makes one wallpaper preview: `gjs -m preview-image.js <image> <png> <width> <height>`.
// The image is scaled and cropped to fill width x height. It runs as its own
// process so decoding a large wallpaper never holds up the shell.

import GdkPixbuf from 'gi://GdkPixbuf';
import System from 'system';

const [source, target, w, h] = System.programArgs;
const width = Number(w), height = Number(h);

const [, fullWidth, fullHeight] = GdkPixbuf.Pixbuf.get_file_info(source);
// An unknown size (some loaders) still works, only without the crop.
const scale = fullWidth > 0 && fullHeight > 0 ? Math.max(width / fullWidth, height / fullHeight) : 0;
const image = scale > 0
    ? GdkPixbuf.Pixbuf.new_from_file_at_scale(source, Math.max(width, Math.ceil(fullWidth * scale)), Math.max(height, Math.ceil(fullHeight * scale)), false)
    : GdkPixbuf.Pixbuf.new_from_file_at_scale(source, width, height, false);
const cropped = image!.new_subpixbuf(
    Math.floor((image!.get_width() - width) / 2), Math.floor((image!.get_height() - height) / 2), width, height);
cropped!.savev(target, 'png', ['compression'], ['1']);
