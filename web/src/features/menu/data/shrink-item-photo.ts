// A phone picture of a dish is several megabytes and the gateway takes 2 MB at
// most. The customer app draws it in a card slot and a row thumbnail, so the
// long side is kept at 1200 px: enough for the full-screen look, small enough
// for the free tier's storage and for a menu of forty dishes.
const LONG_SIDE = 1200;
const QUALITY = 0.82;

export async function shrinkItemPhoto(file: File): Promise<Blob> {
  const bitmap = await createImageBitmap(file);
  const longest = Math.max(bitmap.width, bitmap.height);
  const scale = longest > LONG_SIDE ? LONG_SIDE / longest : 1;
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
