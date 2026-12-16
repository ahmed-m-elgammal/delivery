// A value that may be a Latin name or an email, dropped into a translated
// sentence. The dictionary cannot carry a <bdi> element, so the isolate marks
// do the same job: the run keeps its own direction inside an Arabic line.
const FSI = '\u2068';
const PDI = '\u2069';

export function isolate(value: string): string {
  return `${FSI}${value}${PDI}`;
}
