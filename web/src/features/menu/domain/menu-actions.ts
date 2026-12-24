// The menu screen's header actions. The price list is not one of them any more:
// since 24 Dec 2026 the menu is a grid and the prices open over it, so the only
// actions that leave the screen are the two imports - setup work a vendor does
// once, behind a menu.
export type MenuAction = {
  href: string;
  key: string;
};

export type MenuActions = {
  imports: MenuAction[];
};

export function menuActions({ photoImport = false } = {}): MenuActions {
  const imports: MenuAction[] = [{ href: '/menu/import/', key: 'menu.importLink' }];
  // The photo import stays behind its build flag: when it is off the page it
  // leads to says it is not ready, so the menu must not offer it.
  if (photoImport) imports.push({ href: '/menu/photo/', key: 'menu.photoLink' });
  return { imports };
}
