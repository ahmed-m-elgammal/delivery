// A phone photo is several MB. The gateway takes 2 MB at most and the hosting
// plan assumes about 150 KB a photo, so the photo is shrunk here first. Menu
// text stays readable at 1600 px on the long side.
const LONG_SIDE = 1600;
const QUALITY = 0.8;

export async function shrinkPhoto(file: File): Promise<Blob> {
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, LONG_SIDE / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  canvas.getContext('2d')?.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/jpeg', QUALITY));
  if (!blob) throw new Error('shrink failed');
  return blob;
}
