// The price list used to live on its own screen. Since 24 Dec 2026 the menu is
// one grid and the prices open over it, so this address only forwards: a
// bookmark, a QR code or an old link lands on the grid instead of a second
// board that would show the same menu a different way.
import { redirect } from 'next/navigation';

export default function MenuBoardPage() {
  redirect('/menu/');
}
