// A phone picture of a dish is several megabytes and the gateway takes 2 MB at
// most. Two sizes come out of one decode: the full picture with its long side at
// 1200 px, which is what a full-screen dish view will want, and a 256 px
// thumbnail for every slot that shows the dish today.
//
// The thumbnail is not a nicety. Every slot in the app and the dashboard is 84
// logical pixels or less, so a 1200 px picture sent to fill one is about thirteen
// times the bytes the screen uses: on a slow connection that is the difference
// between a menu that fills in half a second and one that takes eleven.
const LONG_SIDE = 1200;
const THUMB_SIDE = 256;
const QUALITY = 0.82;
const THUMB_QUALITY = 0.8;

export interface ShrunkPicture {
  /** The stored picture: the item's key points at this one. */
  full: Blob;
  /** 256 px on its long side, stored beside it as <uuid>.thumb.jpg. */
  thumb: Blob;
}

const draw = (bitmap: ImageBitmap, side: number): HTMLCanvasElement => {
  const longest = Math.max(bitmap.width, bitmap.height);
  const scale = longest > side ? side / longest : 1;
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(bitmap.width * scale));
  canvas.height = Math.max(1, Math.round(bitmap.height * scale));
  canvas.getContext('2d')?.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  return canvas;
};

const encode = (canvas: HTMLCanvasElement, quality: number): Promise<Blob> =>
  new Promise((resolve, reject) =>
    canvas.toBlob(
      (blob) => (blob ? resolve(blob) : reject(new Error('shrink failed'))),
      'image/jpeg',
      quality,
    ),
  );

export async function shrinkItemPhoto(file: File): Promise<ShrunkPicture> {
  const bitmap = await createImageBitmap(file);
  try {
    const full = await encode(draw(bitmap, LONG_SIDE), QUALITY);
    const thumb = await encode(draw(bitmap, THUMB_SIDE), THUMB_QUALITY);
    return { full, thumb };
  } finally {
    bitmap.close();
  }
}
