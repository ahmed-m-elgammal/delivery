// A phone picture is several megabytes and the gateway takes 2 MB at most. The
// logo lands in a 72 px block and the cover in a 180 px tall band, so both are
// shrunk here before they are sent: a logo keeps a square, a cover keeps its
// wide shape, and neither is ever upscaled.
const LOGO_SIDE = 512;
const COVER_SIDE = 1600;
const QUALITY = 0.82;

export type PictureSlot = 'logo' | 'cover';

/**
 * The same picture at a size the gateway takes and the app can draw. The
 * shorter side is kept for a logo (a square block) and the longer side for a
 * cover (a wide band), so neither slot gets a stretched picture.
 */
export async function shrinkPicture(file: File, slot: PictureSlot): Promise<Blob> {
  const bitmap = await createImageBitmap(file);
  const side = slot === 'logo' ? LOGO_SIDE : COVER_SIDE;
  const longest = Math.max(bitmap.width, bitmap.height);
  const scale = longest > side ? side / longest : 1;
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(bitmap.width * scale));
  canvas.height = Math.max(1, Math.round(bitmap.height * scale));
  canvas.getContext('2d')?.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  const blob = await new Promise<Blob | null>((resolve) =>
    canvas.toBlob(resolve, 'image/jpeg', QUALITY),
  );
  if (!blob) throw new Error('shrink failed');
  return blob;
}
