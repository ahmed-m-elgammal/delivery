// The menu screen's header actions, told apart by how often a vendor needs
// them: the price edit is the mid-shift job and is the one primary, while the
// two imports are setup work that belongs behind a menu.
export type MenuAction = {
  href: string;
  key: string;
};

export type MenuActions = {
  primary: MenuAction;
  imports: MenuAction[];
};

export function menuActions({ photoImport = false } = {}): MenuActions {
  const imports: MenuAction[] = [{ href: '/menu/import/', key: 'menu.importLink' }];
  // The photo import stays behind its build flag: when it is off the page it
  // leads to says it is not ready, so the menu must not offer it.
  if (photoImport) imports.push({ href: '/menu/photo/', key: 'menu.photoLink' });
  return {
    primary: { href: '/menu/edit/', key: 'menu.quickLink' },
    imports,
  };
}
