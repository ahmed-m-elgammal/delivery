// The tests project imports the app's components, and those import CSS modules.
// The app's own project gets these declarations from Next's types; this one has
// its own include list, so it says it here.
declare module '*.module.css' {
  const classes: Record<string, string>;
  export default classes;
}
